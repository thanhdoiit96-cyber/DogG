import guns from "./guns.json" with { type: "json" }

import { contents } from "./crate.js"

const WAIT=15000
const FLIGHT=12000
const held = new Set([...Object.keys(guns), "melee","crowbar","axe","ammo3","ammo4"])
const armorSlots = { head:["helm","heavy"], body:["vest","plate","titan"], pack:["pack1","pack2","pack3"] }
const validPos = v => Array.isArray(v) && v.length === 3 && v.every(x => Number.isFinite(x) && Math.abs(x) <= 650)
const distance = (a,b) => Math.hypot(...a.map((x,i) => x-b[i]))
const code = () => crypto.randomUUID().slice(0,6).toUpperCase()
const error = (p, text) => p.send({op:"error",text})
const teamView = t => t.members.map(p => ({id:p.id,name:p.name}))
const broadcast = (m, msg, skip) => {
  for (const q of m.players) if (q !== skip) q.send(msg)
}

export class Lobby {
  players = new Set()
  teams = new Map()
  rooms = new Map()
  queue = new Set()

  connect(send) {
    const created = Date.now()
    const p = { id:crypto.randomUUID().slice(0,12), send, name:"", created, last:created, window:created, count:0 }
    this.players.add(p)
    return p
  }

  makeTeam(p) {
    let key = code()
    while (this.teams.has(key)) key = code()
    p.team = {key, members:[p]}
    this.teams.set(key,p.team)
  }

  update(t) {
    if (!t) return
    const room = t.room
    const other = room?.teams.find(q => q !== t)
    for (const p of t.members) p.send({
      op:"lobby", id:p.id, team:t.key, members:teamView(t), leader:t.members[0]===p,
      queued:this.queue.has(t), room:room?.key || "", host:room?.teams[0]===t,
      rivals:other ? teamView(other) : []
    })
  }

  cancel(t) {
    this.queue.delete(t)
    if (!t.room) return this.update(t)
    const room = t.room
    if (room.teams[0] === t) {
      this.rooms.delete(room.key)
      for (const side of room.teams) { side.room=null; this.update(side) }
    } else {
      room.teams.pop()
      t.room=null
      this.update(t)
      this.update(room.teams[0])
    }
  }

  leave(p) {
    const t = p.team
    if (!t) return
    this.queue.delete(t)
    t.members.splice(t.members.indexOf(p),1)
    p.team=null
    if (!t.members.length) {
      this.teams.delete(t.key)
      this.cancel(t)
    } else {
      this.update(t)
      this.update(t.room?.teams.find(side => side!==t))
    }
  }

  disconnect(p) {
    if (!this.players.delete(p)) return
    if (p.match) {
      p.match.players.delete(p)
      this.out(p)
    } else this.leave(p)
  }

  receive(p, d, now=Date.now()) {
    if (!this.players.has(p)) return
    if (d.op==="ping") return p.send({op:"pong"})
    if (p.match) return this.play(p,d,now)
    if (!p.team) {
      if (d.op!=="hello" || typeof d.name!=="string") return
      p.name=d.name.replace(/[^\p{L}\p{M}\d _-]/gu,"").trim().slice(0,16) || "Guard"
      this.makeTeam(p)
      return this.update(p.team)
    }
    const t=p.team
    if (d.op==="leave") {
      this.leave(p)
      this.makeTeam(p)
      return this.update(p.team)
    }
    if (t.members[0]!==p) return error(p,"Chỉ đội trưởng được chọn trận.")
    if (d.op==="cancel") return this.cancel(t)
    if (d.op==="start" && t.room?.teams[0]===t && t.room.teams.length===2)
      return this.start(t.room.teams,now)
    if (t.room || this.queue.has(t)) return error(p,"Hãy rời phòng hoặc hủy tìm trước.")
    switch (d.op) {
      case "join": {
        const dest=this.teams.get(d.code)
        if (!dest || dest===t || this.queue.has(dest)) return error(p,"Mã đội không hợp lệ hoặc đội đang tìm trận.")
        if (dest.members.length>=3) return error(p,"Đội đã đủ 3 người.")
        if (t.members.length!==1) return error(p,"Rời đội hiện tại trước khi gia nhập.")
        this.leave(p)
        p.team=dest
        dest.members.push(p)
        this.update(dest)
        this.update(dest.room?.teams.find(side=>side!==dest))
        return
      }
      case "queue": {
        const [other]=this.queue
        if (other) return this.start([other,t],now)
        this.queue.add(t)
        return this.update(t)
      }
      case "create": {
        let key=code()
        while (this.rooms.has(key)) key=code()
        t.room={key,teams:[t]}
        this.rooms.set(key,t.room)
        return this.update(t)
      }
      case "enter": {
        const r=this.rooms.get(d.code)
        if (!r || r.teams.length!==1) return error(p,"Phòng không tồn tại hoặc đã đủ hai đội.")
        t.room=r
        r.teams.push(t)
        for (const side of r.teams) this.update(side)
      }
    }
  }

  start(teams,now) {
    const seed=crypto.getRandomValues(new Uint32Array(1))[0]
    const roster=[]
    const match={players:new Set(),over:false,taken:new Set(),pending:new Map(),drops:0,boxes:new Map(),takeoff:now+WAIT,airborne:false}
    for (const [side,t] of teams.entries()) {
      this.teams.delete(t.key)
      this.queue.delete(t)
      if (t.room) this.rooms.delete(t.room.key)
      for (const [i,p] of t.members.entries()) {
        Object.assign(p,{match,side,alive:true,phase:"waiting",shots:new Map(),team:null})
        match.players.add(p)
        roster.push({side,id:p.id,name:p.name,spawn:side*3+i})
      }
    }
    broadcast(match,{op:"start",seed,roster,wait:WAIT/1000,flight:FLIGHT/1000})
  }

  jump(p,now) {
    if (p.phase!=="plane" || !p.alive) return
    p.phase="chute"
    p.jumpAt=now
    broadcast(p.match,{op:"jump",id:p.id,progress:Math.min(1,(now-p.match.takeoff)/FLIGHT)})
  }

  // Pose updates arrive even with the map open. Use a single server clock for all seats.
  advance(m,now) {
    if (now<m.takeoff || m.over) return
    if (!m.airborne) {
      m.airborne=true
      for (const q of m.players) q.phase="plane"
      broadcast(m,{op:"flight",elapsed:(now-m.takeoff)/1000})
    }
    if (now>=m.takeoff+FLIGHT) for (const q of m.players) this.jump(q,now)
  }

  crate(p,d) {
    const items=contents(d.items)
    if (!items.length || !p.pos) return
    const pos=validPos(d.pos) && distance(d.pos,p.pos)<6 ? d.pos : p.pos
    const box={pos,side:p.side}
    for (const [i,item] of items.entries()) {
      item.key="box_"+p.id+"_"+i
      p.match.boxes.set(item.key,box)
    }
    for (const q of p.match.players) {
      if (q.side!==p.side) q.send({op:"crate",id:p.id,name:p.name,pos,items})
    }
  }

  out(p,now=Date.now()) {
    const m=p.match
    if (!p.alive || m.over) return
    p.alive=false
    for (const [key,lock] of m.pending) if (lock.p===p) m.pending.delete(key)
    broadcast(m,{op:"out",id:p.id})
    if (![...m.players].some(q=>q.alive && q.side===p.side)) {
      m.over=true
      m.closeAt=now+45000
      broadcast(m,{op:"end",winner:1-p.side})
    }
  }

  play(p,d,now) {
    const m=p.match
    if (!p.alive) return
    if (m.over && (now>m.closeAt || !["state","claim","commit","drop","mark"].includes(d.op))) return
    this.advance(m,now)
    if (d.op==="mark") {
      const at=d.at
      if (at!==null && !(Array.isArray(at) && at.length===2 && at.every(Number.isFinite) &&
        Math.abs(at[0]+48)<=130 && Math.abs(at[1])<=130)) return
      for (const q of m.players) {
        if (q.side===p.side) q.send({op:"mark",id:p.id,name:p.name,at})
      }
      return
    }
    if (d.op==="jump") return this.jump(p,now)
    if (d.op!=="state" && p.phase!=="ground") return
    const relay = payload => broadcast(m,{...payload,id:p.id},p)
    switch (d.op) {
      case "dead":
        this.crate(p,d)
        return this.out(p,now)
      case "state": {
        const a=d.pose
        if (!validPos(d.pos) || !Array.isArray(a) || a.length!==6 ||
          !a.every(v=>Number.isFinite(v) && Math.abs(v)<=100) || !held.has(d.weapon)) return
        const landed=p.phase==="chute" && d.landed===true && now-p.jumpAt>=3000 && d.pos[1]<65
        if (landed) p.phase="ground"
        if (!landed && now-p.lastState<32) return
        p.lastState=now
        p.pos=d.pos
        p.weapon=d.weapon
        const armor={}
        for (const [slot,allowed] of Object.entries(armorSlots)) {
          if (allowed.includes(d.armor?.[slot])) armor[slot]=d.armor[slot]
        }
        return relay({op:"state",pos:p.pos,pose:a,weapon:p.weapon,armor,phase:p.phase})
      }
      case "shot": {
        if (!held.has(d.weapon)) return
        const melee=["melee","axe","crowbar"].includes(d.weapon)
        const gun=melee ? {rpm:94,speed:0,pellets:1,damage:[100,100,100]} :
          (Object.hasOwn(guns,d.weapon) ? guns[d.weapon] : null)
        if (!gun || !p.pos || !Number.isSafeInteger(d.seq) ||
            !validPos(d.to) || d.seq<=p.seq || now+45<p.nextShot) return
        p.seq=d.seq
        p.nextShot=Math.max(p.nextShot||0,now)+60000/gun.rpm
        for (const [id,s] of p.shots) if (now-s.at>2400) p.shots.delete(id)
        p.shots.set(d.seq,{gun,at:now,origin:p.pos,left:gun.pellets})
        return relay({op:"shot",weapon:d.weapon,to:d.to,quiet:d.quiet===true})
      }
      case "hit": {
        const shot=p.shots.get(d.seq)
        const target=[...m.players].find(q=>q.id===d.target)
        if (!shot || !shot.left || now-shot.at>2400 || !target?.alive || target.phase!=="ground" || !target.pos ||
            target.side===p.side || ![0,1,2].includes(d.zone)) return
        const range=distance(shot.origin,target.pos)
        if (range>3.8+shot.gun.speed*Math.min(2,(now-shot.at)/1000+0.32)) return
        shot.left--
        target.send({op:"hurt",pos:shot.origin,amount:shot.gun.damage[d.zone],head:d.zone===0})
        return
      }
      case "blast":
        if (!p.pos || !validPos(d.pos) || distance(p.pos,d.pos)>100 || now-p.blast<450) return
        p.blast=now
        return relay({op:"blast",pos:d.pos,smoke:d.smoke===true})
      case "drop":
        if (!p.pos || !validPos(d.pos) || distance(p.pos,d.pos)>6 || m.drops>=2048 ||
            typeof d.item!=="string" || !/^[a-z0-9_]{1,14}$/.test(d.item) ||
            !Number.isSafeInteger(d.amount) || d.amount<0 || d.amount>10000 ||
            !Number.isSafeInteger(d.hp) || d.hp< -1 || d.hp>210) return
        return broadcast(m,{op:"drop",key:"pile_"+(++m.drops),pos:d.pos,item:d.item,amount:d.amount,hp:d.hp})
      case "claim": {
        if (typeof d.key!=="string") return
        const box=m.boxes.get(d.key)
        if (!box && !/^(loot_\d{1,3}|air_\d{1,3}_(rifle|ammo|pack3|titan|heavy|6x|silencer|aid|rounds)|pile_\d{1,4})$/.test(d.key)) return
        for (const [id,lock] of m.pending) if (now-lock.at>4000) m.pending.delete(id)
        const lock=m.pending.get(d.key)
        const allowed=!box || (p.side!==box.side && p.pos && distance(p.pos,box.pos)<3.6)
        const ok=!!allowed && !m.taken.has(d.key) && !lock && m.pending.size<48
        if (ok) m.pending.set(d.key,{p,at:now})
        return p.send({op:"claim",key:d.key,ok})
      }
      case "commit":
        if (m.pending.get(d.key)?.p!==p) return
        m.pending.delete(d.key)
        if (d.ok!==true) return
        m.taken.add(d.key)
        return relay({op:"taken",key:d.key})
    }
  }
}
