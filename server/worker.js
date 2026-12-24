import { DurableObject } from "cloudflare:workers"
import { Lobby } from "./lobby.js"
import {Accounts,matches,verifier} from "./accounts.js"
import build from "./build.json" with {type:"json"}

export default {
  fetch(request, env) {
    const path = new URL(request.url).pathname
    if (path === "/health") return Response.json({game:"DogG",protocol:4,build})
    if (!["/v2","/v3","/v4"].includes(path)) return new Response("DogG", {status:404})
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket")
      return new Response("WebSocket required", {status:426})
    if (path!=="/v4") return new Response("Update required", {status:426})
    return env.ARENA.getByName("khe-gio-accounts").fetch(request)
  }
}

const transient=new Set(["state","shot","blast","pong","correct","chat","social","notice"])
export class Arena extends DurableObject {
  accounts=new Accounts(this.ctx.storage.kv)
  lobby=new Lobby(this.accounts)
  sessions=new Map()
  connections=new Set()

  tick() {
    const now=Date.now()
    this.lobby.tick(now)
    for (const c of this.connections) if (now-c.last>(c.session?24000:10000)) c.close()
    for (const s of this.sessions.values()) if (!s.socket && now>=s.expires) this.remove(s)
    if (!this.sessions.size && !this.connections.size) {
      clearInterval(this.timer)
      this.timer=null
    }
  }

  remove(s) {
    this.sessions.delete(s.token)
    s.socket?.close()
    this.lobby.disconnect(s.player)
  }

  async attach(c,d) {
    if (d.build!==build) return c.send({op:"upgrade",build})
    if (d.op==="resume") {
      const s=this.sessions.get(d.token)
      if (!s || (!s.socket && Date.now()>=s.expires) || !Number.isSafeInteger(d.after) ||
          d.after>s.seq || d.after<(s.history[0]?.event??1)-1) return c.send({op:"expired"})
      s.socket?.close()
      c.session=s
      s.socket=c
      for (const event of s.history) if (event.event>d.after) c.send(event)
      c.send({op:"resumed",hp:s.player.hp,downMs:Math.max(0,(s.player.down?.until||0)-Date.now()),phase:s.player.phase,pos:s.player.pos,
        elapsed:s.player.match ? (Date.now()-s.player.match.takeoff)/1000 : 0})
      this.lobby.connection(s.player,true)
      return
    }
    if (d.op!=="hello" || typeof d.name!=="string" || this.sessions.size>=96) return c.close()
    let account,ticket
    if (d.mode==="register" || d.mode==="login" || d.mode==="restore") {
      const restore=d.mode==="restore"
      const result=restore ? await this.accounts.restore(d.name,d.ticket,c.ip) :
        await this.accounts.authenticate(d.mode,d.name,d.password,c.ip)
      if (!result.error && !restore && d.remember===true) ticket=await this.accounts.newTicket()
      if (!this.connections.has(c)) return
      if (result.error) return c.send({op:"denied",text:result.error,expired:result.expired})
      account=result.key
      for (const previous of this.sessions.values()) {
        if (previous.player.account!==account) continue
        if (previous.socket || previous.player.match)
          return c.send({op:"denied",text:"Tài khoản đang chơi. Hãy đăng xuất hoặc chờ phiên cũ hết hạn."})
        this.remove(previous)
      }
      d.name=result.name
    }
    if (this.sessions.size>=96) return c.close()
    if (account && d.mode!=="restore") this.accounts.remember(account,ticket)
    const s={socket:c,token:crypto.randomUUID(),seq:0,history:[]}
    c.session=s
    this.sessions.set(s.token,s)
    s.player=this.lobby.connect(packet=>{
      if (!transient.has(packet.op)) {
        packet=structuredClone({...packet,event:++s.seq})
        s.history.push(packet)
        if (s.history.length>512) s.history.shift()
      }
      s.socket?.send(packet)
    })
    s.player.account=account
    c.send({op:"session",token:s.token,ticket:ticket?.token})
    this.lobby.receive(s.player,d)
  }

  async handle(c,d,now) {
    if (c.busy) return
    if (!c.session) {
      c.busy=true
      try { await this.attach(c,d) } finally { c.busy=false }
      return
    }
    const player=c.session.player
    if (d.op==="logout" && player.account) this.accounts.remember(player.account,null)
    if (d.op==="quit" || d.op==="logout") return this.remove(c.session)
    let proof=null
    if (d.op==="create" || d.op==="enter") {
      const password=d.password??""
      if (typeof password!=="string" || password.length>32)
        return c.send({op:"error",text:"Mật khẩu phòng tối đa 32 ký tự."})
      const gate=this.lobby.rooms.get(d.code)?.gate
      if ((d.op==="create" && password) || (d.op==="enter" && gate)) {
        if (!this.accounts.allow("room:"+c.ip,48) || !this.accounts.allow("try:"+player.id,10))
          return c.send({op:"error",text:"Thử lại sau một phút."})
        c.busy=true
        try {
          if (d.op==="create") proof=await verifier(password)
          else if (await matches(password,gate)) proof=gate
        } finally { c.busy=false }
        if (!this.connections.has(c)) return
      }
    }
    this.lobby.receive(player,d,now,proof)
  }

  async fetch(request) {
    if (this.connections.size>=108) return new Response("Busy",{status:503})
    const [client,socket]=Object.values(new WebSocketPair())
    socket.accept()
    const c={
      last:Date.now(),window:0,count:0,ip:request.headers.get("CF-Connecting-IP")||"local",
      send:packet=>{ if (socket.readyState===1) socket.send(JSON.stringify(packet)) },
      close:()=>{
        if (!this.connections.delete(c)) return
        const s=c.session
        if (s?.socket===c) {
          s.socket=null
          this.lobby.stopRescue(s.player)
          this.lobby.connection(s.player,false)
          s.expires=Date.now()+30000
        }
        try {socket.close(1000,"Closed")} catch {}
      }
    }
    this.connections.add(c)
    this.timer ||= setInterval(()=>this.tick(),250)
    socket.addEventListener("close",c.close)
    socket.addEventListener("error",c.close)
    socket.addEventListener("message",({data})=>{
      if (!this.connections.has(c)) return
      if (typeof data!=="string" || data.length>4096) return c.close()
      const now=Date.now()
      if (now-c.window>=1000) { c.window=now; c.count=0 }
      if (++c.count>90) return c.close()
      c.last=now
      let d
      try { d=JSON.parse(data) } catch { return c.close() }
      if (typeof d?.op!=="string") return
      this.handle(c,d,now).catch(()=>{
        c.send({op:c.session?"error":"denied",text:"Máy chủ chưa xử lý được. Hãy thử lại."})
      })
    })
    return new Response(null,{status:101,webSocket:client})
  }
}
