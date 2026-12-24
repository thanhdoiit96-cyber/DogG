import guns from "./guns.json" with { type: "json" }

import {blocked,eye} from "./cover.js"
import {schedule,circle} from "./zone.js"
import build from "./build.json" with {type:"json"}
import {Social} from "./social.js"
import {populate,supplyDrop,give,spend,drop,absorb,crateRows,gunFor} from "./supplies.js"
import {BotServer} from "./bots.js"

const BLEED_MS=45000
const RESCUE_MS=6000
const WAIT=15000
const FLIGHT=12000
const held = new Set([...Object.keys(guns), "melee","crowbar","axe","ammo3","ammo4"])
const validPos = v => Array.isArray(v) && v.length === 3 && v.every(x => Number.isFinite(x) && Math.abs(x) <= 650)
const distance = (a,b) => Math.hypot(...a.map((x,i) => x-b[i]))
const code = () => crypto.randomUUID().slice(0,6).toUpperCase()
const error = (p, text) => p.send({op:"error",text})
const teamView = t => t.members.map(p => ({id:p.id,name:p.name,ready:!!p.ready,offline:!!p.offline}))
const broadcast = (m, msg, skip) => {
  for (const q of m.players) if (q !== skip) q.send(msg)
}

export class Lobby {
  matches = new Set()
  players = new Set()
  teams = new Map()
  rooms = new Map()
  queue = new Set()
  social = new Social(this)

  connect(send) {
    const p = { id:crypto.randomUUID().slice(0,12), send, name:"" }
    this.players.add(p)
    return p
  }

  makeTeam(p) {
    let key = code()
    while (this.teams.has(key)) key = code()
    p.team = {key, members:[p]}
    p.ready=false
    p.browsing=false
    this.teams.set(key,p.team)
  }

  constructor(accounts=null) {
    this.accounts=accounts
    this.bots=new BotServer(this)
  }

  resetReady(t) {
    this.queue.delete(t)
    delete t.queueAt
    for (const q of t.members) q.ready=false
  }

  connection(p,connected) {
    p.offline=!connected
    if (p.team && !p.match) {
      if (!connected) this.resetReady(p.team)
      this.update(p.team)
    } else this.social.sync()
  }

  update(t,syncSocial=true) {
    if (!t) return
    const room=t.room
    const slots=room?.slots.map(q=>q?{id:q.id,name:q.name,leader:q.team.members[0]===q}:null)
    for (const p of t.members) if (!p.match) p.send({
      busy:t.members.some(q=>q.match),profile:p.account?this.accounts.profile(p.account):null,
      op:"lobby",id:p.id,team:t.key,members:teamView(t),leader:t.members[0]===p,
      queued:this.queue.has(t),room:room?.key||"",host:room?.teams[0]?.members[0]===p,
      allReady:t.members.every(q=>!q.offline && (q.ready || t.members.length===1)),
      slots,locked:!!room?.gate
    })
    if (syncSocial) this.social.sync()
  }

  list(p) {
    const rooms=Array.from(this.rooms.values(),r=>({
      code:r.key,host:r.teams[0].members[0].name,locked:!!r.gate,count:r.slots.filter(Boolean).length,max:30
    }))
    p.send({op:"rooms",rooms})
  }

  refreshRoom(r) {
    for (const t of r.teams) this.update(t,false)
    this.social.sync()
    for (const p of this.players) if (p.browsing && !p.match && !p.team?.room) this.list(p)
  }

  enter(r,t) {
    // Keep an incoming party together. Prefer a new side until every side is occupied.
    let seats=[]
    for (let i=0;i<30;i+=3) {
      const free=[i,i+1,i+2].filter(j=>!r.slots[j])
      if (free.length>seats.length) seats=free
    }
    if (seats.length<t.members.length) return error(t.members[0],"Không đủ chỗ cùng đội cho tổ đội của bạn.")
    for (const [i,q] of t.members.entries()) {
      r.slots[seats[i]]=q
      q.browsing=false
    }
    this.resetReady(t)
    t.room=r
    r.teams.push(t)
    this.refreshRoom(r)
  }

  cancel(t) {
    this.resetReady(t)
    const r=t.room
    if (!r) return this.update(t)
    if (r.teams[0]===t) {
      this.rooms.delete(r.key)
      for (const side of r.teams) { side.room=null; this.update(side,false) }
      r.teams=[]
    } else {
      r.teams.splice(r.teams.indexOf(t),1)
      r.slots=r.slots.map(q=>q?.team===t?null:q)
      t.room=null
      this.update(t)
    }
    this.refreshRoom(r)
  }

  leave(p) {
    const t=p.team
    if (!t) return
    this.resetReady(t)
    if (t.room) t.room.slots=t.room.slots.map(q=>q===p?null:q)
    t.members.splice(t.members.indexOf(p),1)
    p.team=null
    if (!t.members.length) {
      this.teams.delete(t.key)
      this.cancel(t)
    } else if (t.room) this.refreshRoom(t.room)
    else this.update(t)
  }

  disconnect(p) {
    if (!this.players.delete(p)) return
    p.offline=true
    this.social.logout(p)
    if (p.match) this.back(p,Date.now())
    this.leave(p)
  }

  join(p,dest,now) {
    if (!dest || dest===p.team || this.queue.has(dest) || dest.members.some(q=>q.offline))
      return error(p,"Mã đội không hợp lệ hoặc đội đang bận.")
    if (dest.room) return error(p,"Đội đang ở phòng custom. Hãy vào từ danh sách phòng.")
    if (dest.members.length>=3) return error(p,"Đội đã đủ 3 người.")
    if (p.team.members.length!==1) return error(p,"Rời đội hiện tại trước khi gia nhập.")
    const active=dest.members.find(q=>q.match)?.match
    const side=active?.teams.indexOf(dest)
    if (active && (active.custom || active.over || now>=active.takeoff || active.roster.filter(r=>r.side===side).length>=3))
      return error(p,"Đội đang thi đấu. Hãy chờ trận sau.")
    this.leave(p)
    p.team=dest
    p.browsing=false
    dest.members.push(p)
    this.resetReady(dest)
    if (active) this.admit(active,[p],side,now)
    this.update(dest)
  }

  receive(p,d,now=Date.now(),proof=null) {
    if (!this.players.has(p)) return
    if (d.op==="ping") {
      const m=p.match
      return p.send(m?.airborne && !m.over ? {op:"pong",elapsed:(now-m.takeoff)/1000} : {op:"pong"})
    }
    if (p.match) {
      if (d.op==="back") return this.back(p,now)
      return this.play(p,d,now)
    }
    if (!p.team) {
      if (d.op!=="hello" || typeof d.name!=="string") return
      if (d.build!==build) return p.send({op:"upgrade",build})
      p.name=d.name.replace(/[^\p{L}\p{M}\d _-]/gu,"").trim().slice(0,16) || "Guard"
      if (!p.account) p.name="·"+p.name
      this.makeTeam(p)
      this.social.login(p)
      return this.update(p.team)
    }
    const t=p.team
    if (d.op==="friend") return this.social.friend(p,d)
    if (d.op==="invite") return this.social.invite(p,d,now)
    if (d.op==="inviteReply") return this.social.reply(p,d,now)
    if (d.op==="leave") {
      this.leave(p)
      this.makeTeam(p)
      return this.update(p.team)
    }
    if (t.members.some(q=>q.match)) return error(p,"Chờ đồng đội trở về sảnh.")
    if (d.op==="ready" && !t.room && !this.queue.has(t) && t.members.length>1 && typeof d.ready==="boolean") {
      if (p.ready===d.ready) return
      p.ready=d.ready
      return this.update(t)
    }
    if (d.op==="chat") {
      const room=t.room
      if (!room || !room.slots.includes(p) || typeof d.text!=="string") return
      const text=d.text.replace(/[\p{Cc}\p{Cf}\p{Zl}\p{Zp}]/gu," ").trim()
      if (!text || [...text].length>160) return
      if (now<(p.nextChat||0)) return error(p,"Vui lòng chờ một chút trước khi gửi tiếp.")
      p.nextChat=now+700
      for (const q of room.slots) q?.send({op:"chat",room:room.key,id:p.id,name:p.name,text})
      return
    }
    if (d.op==="seat" && t.room) {
      const slots=t.room.slots
      if (!Number.isInteger(d.index) || d.index<0 || d.index>=30 || slots[d.index])
        return error(p,"Chỗ này không còn trống.")
      const old=slots.indexOf(p)
      if (old<0) return
      slots[old]=null
      slots[d.index]=p
      return this.refreshRoom(t.room)
    }
    if (t.members[0]!==p) return error(p,"Chỉ đội trưởng được chọn trận.")
    if (d.op==="transfer" && t.room && t.room.teams[0]===t) {
      const room=t.room
      const target=room.slots.find(q=>q && q.id===d.id)
      if (!target || target===p || target.offline || (target.team!==t && target.team.members[0]!==target))
        return error(p,"Hãy chọn đồng đội hoặc đội trưởng khác trong phòng.")
      if (target.team===t) t.members.unshift(...t.members.splice(t.members.indexOf(target),1))
      room.teams.splice(room.teams.indexOf(target.team),1)
      room.teams.unshift(target.team)
      return this.refreshRoom(room)
    }
    if (d.op==="cancel") return this.cancel(t)
    if (d.op==="start") {
      const r=t.room
      if (!r || r.teams[0]!==t) return error(p,"Chỉ chủ phòng được bắt đầu.")
      const sides=new Set(r.slots.map((q,i)=>q?Math.floor(i/3):-1))
      sides.delete(-1)
      if (sides.size<2) return error(p,"Cần ít nhất hai đội để bắt đầu.")
      this.rooms.delete(r.key)
      this.start(r.teams,now,r.slots)
      r.teams=[]
      this.refreshRoom(r)
      return
    }
    if (t.room || this.queue.has(t)) return error(p,"Hãy rời phòng hoặc hủy tìm trước.")
    switch (d.op) {
      case "rooms":
        p.browsing=d.watch!==false
        if (p.browsing) this.list(p)
        return
      case "join": return this.join(p,this.teams.get(d.code),now)
      case "createTeam": {
        if (t.members.length!==1) return error(p,"Bạn đã có đội.")
        this.leave(p)
        this.makeTeam(p)
        return this.update(p.team)
      }
      case "promote": {
        const i=t.members.findIndex(q=>q.id===d.id && !q.offline)
        if (i<1) return error(p,"Thành viên không hợp lệ.")
        t.members.unshift(...t.members.splice(i,1))
        this.resetReady(t)
        return this.update(t)
      }
      case "queue": {
        if (t.members.some(q=>q.offline || (t.members.length>1 && !q.ready)))
          return error(p,"Tất cả thành viên phải sẵn sàng.")
        p.browsing=false
        const warm=[...this.matches].find(m=>!m.custom && !m.over && now<m.takeoff && m.teams.length<10)
        if (warm) {
          warm.teams.push(t)
          this.admit(warm,t.members,warm.teams.length-1,now)
          return
        }
        const [other]=this.queue
        if (other) {
          return this.start([other,t],now)
        }
        t.queueAt=now
        this.queue.add(t)
        return this.update(t)
      }
      case "create": {
        let key=code()
        while (this.rooms.has(key)) key=code()
        const r={key,teams:[],slots:Array(30).fill(null),gate:proof}
        this.rooms.set(key,r)
        return this.enter(r,t)
      }
      case "enter": {
        const r=this.rooms.get(d.code)
        if (!r) return error(p,"Phòng không tồn tại hoặc đã bắt đầu.")
        if (r.gate && proof!==r.gate) return error(p,"Mật khẩu phòng chưa đúng.")
        return this.enter(r,t)
      }
    }
  }

  admit(m,players,side,now) {
    const existing=[...m.players]
    const offset=m.roster.filter(q=>q.side===side).length
    for (const [i,p] of players.entries()) this.seat(m,p,side,offset+i)
    m.rule=schedule(m.alive,m.seed)
    for (const member of m.roster.slice(-players.length))
      for (const q of existing) q.send({op:"joined",member,rule:m.rule,alive:m.alive})
    for (const p of players) this.begin(p,now)
    this.social.sync()
  }

  seat(m,p,side,i) {
    p.ready=false
    Object.assign(p,{match:m,side,alive:true,leftMatch:false,phase:"waiting",crouch:0,prone:0,shots:new Map(),hp:100,
      seq:0,nextShot:0,blast:0,lastState:0,pos:null,armor:{},life:{},bag:new Map([["melee",1]]),
      items:[],healAt:0,attackers:new Map(),outsideSince:0,motion:3,down:null,rescue:null,rescuer:null,
      score:{id:p.id,name:p.name,side,kills:0,assists:0,damage:0}})
    p.browsing=false
    m.alive++
    m.players.add(p)
    m.scores.push(p.score)
    m.roster.push({side,id:p.id,name:p.name,spawn:side*3+i})
  }

  begin(p,now) {
    const m=p.match
    p.send({op:"start",id:p.id,team:p.team.key,seed:m.seed,custom:m.custom,rule:m.rule,alive:m.alive,
      roster:m.roster.filter(r=>[...m.players].some(q=>q.id===r.id && q.alive)),
      wait:(m.takeoff-now)/1000,flight:FLIGHT/1000,plan:m.plan})
  }

  start(teams,now,slots=null,forceBots=false) {
    const botDeadline=slots ? Infinity : Math.min(...teams.map(t=>t.queueAt??now))+60000
    const m={teams,custom:!!slots,alive:0,seed:crypto.getRandomValues(new Uint32Array(1))[0],roster:[],scores:[],
      players:new Set(),over:false,pending:new Map(),drops:0,takeoff:now+WAIT,airborne:false,
      botEligible:forceBots || now+WAIT>=botDeadline}
    this.matches.add(m)
    populate(m)
    for (const [side,t] of teams.entries()) {
      this.queue.delete(t)
      delete t.queueAt
      if (t.room) this.rooms.delete(t.room.key)
      t.room=null
      for (const [i,p] of t.members.entries()) {
        const seat=slots?slots.indexOf(p):side*3+i
        this.seat(m,p,Math.floor(seat/3),seat%3)
      }
    }
    m.rule=schedule(m.alive,m.seed)
    for (const p of m.players) this.begin(p,now)
    this.social.sync()
  }

  back(p,now) {
    const m=p.match
    if (!m.over && p.alive) {
      p.leftMatch=true
      if (p.down) this.eliminate(p,now)
      else this.out(p,now,null,"leave")
    }
    m.players.delete(p)
    if (![...m.players].some(q=>!q.bot)) {
      this.matches.delete(m)
      this.bots.remove(m)
    }
    p.match=null
    this.update(p.team)
  }

  tick(now) {
    this.social.tick(now)
    const queued=[...this.queue]
    if (queued.length===1 && now-(queued[0].queueAt??now)>=60000) {
      this.queue.delete(queued[0])
      this.start([queued[0]],now,null,true)
    }
    for (const m of this.matches) {
      if (m.over) continue
      this.advance(m,now)
      if (!m.airborne) continue
      const elapsed=(now-m.takeoff)/1000
      const zone=circle(m.rule,elapsed)
      this.bots.tick(m,now,zone)
      const {phase,radius,center}=zone
      for (const p of m.players) {
        if (!p.alive || m.over) continue
        if (p.down && now>=p.down.until) {
          this.eliminate(p,now)
          continue
        }
        if (p.rescue && !this.canRescue(p,p.rescue.target,now)) this.stopRescue(p)
        if (p.phase==="chute" && now-p.jumpAt>45000) this.out(p,now,null,"timeout")
        if (p.phase!=="ground") continue
        if (radius>0 && Math.hypot(p.pos[0]-center[0],p.pos[2]-center[1])<=radius) p.outsideSince=0
        else {
          p.outsideSince ||= now
          while (now-p.outsideSince>=1000 && p.alive && !m.over) {
            p.outsideSince+=1000
            this.hurt(p,null,[1,2,3,4,5,7,10][phase],false,"zone",now)
          }
        }
      }
    }
  }

  jump(p,now) {
    if (p.phase!=="plane" || !p.alive) return
    p.phase="chute"
    p.jumpAt=now
    p.exitX=p.match.rule.from-3+(p.match.rule.to-p.match.rule.from)*Math.min(1,(now-p.match.takeoff)/FLIGHT)
    broadcast(p.match,{op:"jump",id:p.id,progress:Math.min(1,(now-p.match.takeoff)/FLIGHT)})
  }

  // Use a single server clock even when all clients are reconnecting.
  advance(m,now) {
    if (now<m.takeoff || m.over) return
    if (!m.airborne) {
      if (m.botEligible && !m.custom) this.bots.ensure(m)
      m.airborne=true
      if (!m.botFilled) m.rule=schedule(m.alive,m.seed)
      for (const q of m.players) q.phase="plane"
      broadcast(m,{op:"flight",rule:m.rule,alive:m.alive,elapsed:(now-m.takeoff)/1000})
    }
    if (now>=m.takeoff+FLIGHT) for (const q of m.players) this.jump(q,now)
  }

  crate(p) {
    const items=crateRows(p)
    if (!items.length || !p.pos) return
    for (const [i,item] of items.entries()) {
      item.key="box_"+p.id+"_"+i
      p.match.loot.set(item.key,{...item,pos:p.pos,side:p.side})
    }
    for (const q of p.match.players) if (q.side!==p.side)
      q.send({op:"crate",id:p.id,name:p.name,pos:p.pos,items})
  }

  standingMate(p) {
    return [...p.match.players].some(q=>q!==p && q.side===p.side && q.alive && !q.down)
  }

  stopRescue(p) {
    const helper=p.rescuer||p
    if (!helper.rescue) return
    const target=helper.rescue.target
    helper.rescue=null
    target.rescuer=null
    for (const q of [helper,target]) q.send({op:"rescue",target:target.id,by:helper.id,ms:0})
  }

  canRescue(p,q,now) {
    if (!q?.down || !p.alive || p.down || !q.alive || q.side!==p.side ||
        p.phase!=="ground" || !p.pos || !q.pos || now>=q.down.until ||
        (q.rescuer && q.rescuer!==p) || distance(p.pos,q.pos)>2.8) return false
    const r=p.rescue
    if (r && (r.target!==q || now-r.last>950 || distance(p.pos,r.origin)>.45)) return false
    return !blocked(eye(p),[q.pos[0],q.pos[1]+.5,q.pos[2]])
  }

  rescue(p,d,now) {
    if (d.op==="cancelRescue") {
      if (p.rescue) this.stopRescue(p)
      return
    }
    const q=[...p.match.players].find(q=>q.id===d.target)
    if (!this.canRescue(p,q,now)) {
      if (p.rescue) this.stopRescue(p)
      else if (d.op==="rescue") p.send({op:"rescue",ms:0,by:p.id,target:q?.id||""})
      return
    }
    if (d.op==="rescue") {
      if (p.rescue) return
      q.rescuer=p
      p.rescue={target:q,origin:p.pos,start:now,last:now}
      p.healAt=0
      for (const member of [p,q]) member.send({op:"rescue",by:p.id,target:q.id,ms:RESCUE_MS})
      return
    }
    // Only a continuous hold can finish. A late pulse never starts another rescue.
    if (!p.rescue) return
    p.rescue.last=now
    if (now-p.rescue.start>=RESCUE_MS) this.revive(q)
  }

  revive(q) {
    this.stopRescue(q)
    q.down=null
    q.hp=30
    q.prone=0
    q.attackers.clear()
    q.motion=2
    broadcast(q.match,{op:"revived",id:q.id,hp:q.hp})
  }

  hurt(p,source,raw,head,weapon,now,from=source?.pos||p.pos) {
    if (!p.alive || p.phase!=="ground" || p.match.over) return
    const amount=weapon==="zone"?raw:absorb(p,raw,head)
    if (amount>0) this.stopRescue(p)
    if (source && p!==source && amount>0) {
      source.score.damage+=Math.min(p.hp,amount)
      p.attackers.set(source,now)
    }
    p.hp=Math.max(0,p.hp-amount)
    p.healAt=0
    const killer=p===source?null:source
    const knocked=!p.hp && !p.down && this.standingMate(p)
    if (knocked) {
      p.down={until:now+BLEED_MS,killer,weapon}
      p.hp=100
      p.motion=1
      p.shots.clear()
      p.crouch=0
      p.prone=1
      for (const [key,lock] of p.match.pending) if (lock.p===p) p.match.pending.delete(key)
    }
    p.send({op:"hurt",pos:from,amount,head,hp:p.hp,life:{...p.life},armor:{...p.armor}})
    if (knocked) broadcast(p.match,{op:"down",id:p.id,ms:BLEED_MS})
    else if (!p.hp) this.eliminate(p,now,killer,weapon)
  }

  eliminate(p,now,killer=null,weapon="bleed") {
    if (p.down?.killer?.match===p.match) {
      killer=p.down.killer
      weapon=p.down.weapon
    } else if (p.down && !killer) weapon=p.down.weapon
    this.crate(p)
    this.out(p,now,killer,weapon)
  }

  out(p,now,killer=null,weapon="leave") {
    const m=p.match
    if (!p.alive || m.over) return
    this.stopRescue(p)
    p.down=null
    p.hp=0
    p.alive=false
    m.alive--
    for (const [key,lock] of m.pending) if (lock.p===p) m.pending.delete(key)
    if (killer) {
      killer.score.kills++
      for (const [a,t] of p.attackers)
        if (a!==killer && a.side===killer.side && now-t<=15000 && a.match===m) a.score.assists++
    }
    broadcast(m,{op:"out",alive:m.alive,id:p.id,name:p.name,by:killer?.name||"",killer:killer?.id||"",
      weapon:gunFor(weapon)?.name||weapon,scores:m.scores})
    if (!this.standingMate(p)) {
      const fallen=[...m.players].find(q=>q.side===p.side && q.alive && q.down)
      if (fallen) return this.eliminate(fallen,now)
    }
    const sides=new Set([...m.players].filter(q=>q.alive).map(q=>q.side))
    if (sides.size>1) return
    const [winner]=sides
    for (const q of m.players) if (q.alive && q.down) this.revive(q)
    m.over=true
    m.closeAt=now+45000
    for (const q of m.players) {
      const xp=(!m.custom && m.airborne && q.account && !q.leftMatch)
        ? this.accounts.award(q.account,q.score,q.side===winner) : 0
      q.send({op:"end",winner,xp,alive:m.alive,scores:m.scores,seconds:Math.floor((now-m.takeoff+WAIT)/1000)})
    }
  }

  state(p,d,now,relay) {
    const a=d.pose
    if (!validPos(d.pos) || !Array.isArray(a) || a.length!==6 ||
        !a.every(v=>Number.isFinite(v) && Math.abs(v)<=100) || !held.has(d.weapon)) return
    const landed=p.phase==="chute" && d.landed===true
    const [x,y,z]=d.pos
    if (landed) {
      const time=(now-p.jumpAt)/1000
      if (time<4 || y>60 || y< -5 || Math.hypot(x-p.exitX,z)>time*16+18) return
      p.phase="ground"
    } else {
      if (now-p.lastState<(p.match.alive>=12?85:32)) return
      if (p.phase==="ground") {
        const dt=Math.min(2,(now-p.lastState)/1000)
        const budget=p.down?Math.min(1.2,p.motion+dt*1.35):Math.min(4,p.motion+dt*9.3)
        const move=Math.hypot(x-p.pos[0],z-p.pos[2])
        if (move>budget || Math.abs(y-p.pos[1])>3+dt*34 || y< -8 || y>65) {
          p.lastState=now
          return p.send({op:"correct",pos:p.pos})
        }
        p.motion=budget-move
      }
    }
    p.lastState=now
    p.pos=d.pos
    const helper=p.rescuer||p
    if (helper.rescue && !this.canRescue(helper,helper.rescue.target,now)) this.stopRescue(helper)
    if (!p.down && Array.isArray(d.items) && d.items.length<=40) p.items=d.items
    p.crouch=Math.max(0,Math.min(1,a[2]))
    p.prone=Math.max(0,Math.min(1-p.crouch,a[3]))
    p.weapon=d.weapon
    const pose=a.slice()
    if (p.down) {
      p.crouch=pose[2]=0
      p.prone=pose[3]=1
      pose[4]=0
    }
    pose[5]=p.hp
    relay({op:"state",pos:p.pos,pose,weapon:p.weapon,armor:{...p.armor},phase:p.phase})
  }

  play(p,d,now) {
    const m=p.match
    if (!p.alive) return
    if (m.over && (now>m.closeAt || !["state","claim","commit","drop","mark","open"].includes(d.op))) return
    this.advance(m,now)
    if (d.op==="mark") {
      const at=d.at
      if (at!==null && !(Array.isArray(at) && at.length===2 && at.every(Number.isFinite) &&
        Math.abs(at[0])<=600 && Math.abs(at[1])<=600)) return
      for (const q of m.players) if (q.side===p.side) q.send({op:"mark",id:p.id,name:p.name,at})
      return
    }
    if (d.op==="jump") return this.jump(p,now)
    const relay = payload => broadcast(m,{...payload,id:p.id},p)
    if (d.op==="state") return this.state(p,d,now,relay)
    if (p.phase!=="ground") return
    if (p.down) return
    if (["rescue","holdRescue","cancelRescue"].includes(d.op)) return this.rescue(p,d,now)
    if (p.rescue) this.stopRescue(p)
    switch (d.op) {
      case "healing":
        if (p.hp<100 && p.bag.has("kits")) p.healAt=now
        return
      case "heal":
        if (p.healAt && now-p.healAt>=2200 && now-p.healAt<5000 && spend(p,"kits")) {
          p.healAt=0
          p.hp=Math.min(100,p.hp+75)
          p.send({op:"healed",hp:p.hp})
        }
        return
      case "open":
        if (d.item==="aid" && spend(p,"aid")) give(p,{item:"kits",count:2})
        if (d.item==="rounds" && spend(p,"rounds")) give(p,{item:"ammo0",count:60})
        if (d.item==="drink") spend(p,"drink")
        return
      case "shot": {
        const melee=["melee","axe","crowbar"].includes(d.weapon)
        const gun=melee ? {rpm:94,speed:0,pellets:1,damage:[100,100,100]} : gunFor(d.weapon)
        if (!gun || !p.bag.has(d.weapon) || !Number.isSafeInteger(d.seq) ||
            !validPos(d.to) || d.seq<=p.seq || now+65<p.nextShot) return
        if (!melee && !spend(p,"ammo"+gun.pool)) return
        p.seq=d.seq
        p.nextShot=Math.max(p.nextShot,now)+60000/gun.rpm
        for (const [id,s] of p.shots) if (now-s.at>2400) p.shots.delete(id)
        p.shots.set(d.seq,{gun,weapon:d.weapon,at:now,eye:eye(p),origin:p.pos,left:gun.pellets})
        if (!melee) this.bots.hear(m,p,now,d.quiet===true && p.bag.has("silencer"))
        return relay({op:"shot",weapon:d.weapon,to:d.to,quiet:d.quiet===true && p.bag.has("silencer")})
      }
      case "hit": {
        const shot=p.shots.get(d.seq)
        const target=[...m.players].find(q=>q.id===d.target)
        if (!shot || !shot.left || now-shot.at>2400 || !target?.alive || target.phase!=="ground" || !target.pos ||
            target.side===p.side || ![0,1,2].includes(d.zone)) return
        const range=distance(shot.origin,target.pos)
        if (range>3.8+shot.gun.speed*Math.min(2,(now-shot.at)/1000+0.32)) return
        const aim=eye(target)
        if (blocked(shot.eye,aim) && blocked(shot.eye,[aim[0],target.pos[1]+.6,aim[2]])) return
        shot.left--
        return this.hurt(target,p,shot.gun.damage[d.zone],d.zone===0,shot.weapon,now,shot.origin)
      }
      case "blast": {
        const smoke=d.smoke===true
        if (!validPos(d.pos) || distance(p.pos,d.pos)>100 || now-p.blast<450 ||
            !spend(p,smoke?"ammo4":"ammo3")) return
        p.blast=now
        if(smoke) this.bots.smoke(m,d.pos,now)
        relay({op:"blast",pos:d.pos,smoke})
        if (!smoke) for (const q of m.players) {
          if (!q.pos || (q!==p && q.side===p.side)) continue
          const [x,y,z]=q.pos
          const power=Math.floor((6-distance([x,y+.65,z],d.pos))*22)
          if (power>0 && !blocked(d.pos,[x,y+.65,z])) this.hurt(q,p,power,false,"frag",now,d.pos)
        }
        return
      }
      case "drop": {
        if (!validPos(d.pos) || distance(p.pos,d.pos)>6 || m.drops>=2048 ||
            !Number.isSafeInteger(d.amount) || d.amount<0 || d.amount>10000) return
        const row=drop(p,d.item,d.amount,d.pos)
        if (!row) return
        const key="pile_"+(++m.drops)
        m.loot.set(key,row)
        return broadcast(m,{op:"drop",key,pos:d.pos,item:d.item,amount:d.amount,hp:row.hp})
      }
      case "claim": {
        if (typeof d.key!=="string" || d.key.length>64) return
        const row=m.loot.get(d.key)
        for (const [id,lock] of m.pending) if (now-lock.at>4000) m.pending.delete(id)
        const ok=!!row && row.side!==p.side && !(row.ready>now) && distance(p.pos,row.pos)<3.6 &&
          !m.pending.has(d.key) && m.pending.size<48
        if (ok) m.pending.set(d.key,{p,at:now})
        return p.send({op:"claim",key:d.key,ok})
      }
      case "commit": {
        const lock=m.pending.get(d.key)
        if (lock?.p!==p) return
        m.pending.delete(d.key)
        if (d.ok!==true || now-lock.at>4000) return
        give(p,m.loot.get(d.key))
        m.loot.delete(d.key)
        if (d.key.startsWith("air_") && --m.air.remaining===0) supplyDrop(m,m.air.site+1,now+61000)
        return relay({op:"taken",key:d.key})
      }
    }
  }
}
