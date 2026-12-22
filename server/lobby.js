import guns from "./guns.json" with { type: "json" }

import {blocked,eye} from "./cover.js"
import {schedule,circle} from "./zone.js"
import build from "./build.json" with {type:"json"}
import {populate,supplyDrop,give,spend,drop,absorb,crateRows,gunFor} from "./supplies.js"

const WAIT=15000
const FLIGHT=12000
const held = new Set([...Object.keys(guns), "melee","crowbar","axe","ammo3","ammo4"])
const validPos = v => Array.isArray(v) && v.length === 3 && v.every(x => Number.isFinite(x) && Math.abs(x) <= 650)
const distance = (a,b) => Math.hypot(...a.map((x,i) => x-b[i]))
const code = () => crypto.randomUUID().slice(0,6).toUpperCase()
const error = (p, text) => p.send({op:"error",text})
const teamView = t => t.members.map(p => ({id:p.id,name:p.name}))
const broadcast = (m, msg, skip) => {
  for (const q of m.players) if (q !== skip) q.send(msg)
}

export class Lobby {
  matches = new Set()
  players = new Set()
  teams = new Map()
  rooms = new Map()
  queue = new Set()

  connect(send) {
    const p = { id:crypto.randomUUID().slice(0,12), send, name:"" }
    this.players.add(p)
    return p
  }

  makeTeam(p) {
    let key = code()
    while (this.teams.has(key)) key = code()
    p.team = {key, members:[p]}
    this.teams.set(key,p.team)
  }

  constructor(accounts=null) {
    this.accounts=accounts
  }

  update(t) {
    if (!t) return
    const room=t.room
    const slots=room?.slots.map(q=>q?{id:q.id,name:q.name}:null)
    for (const p of t.members) if (!p.match) p.send({
      busy:t.members.some(q=>q.match),profile:p.account?this.accounts.profile(p.account):null,
      op:"lobby",id:p.id,team:t.key,members:teamView(t),leader:t.members[0]===p,
      queued:this.queue.has(t),room:room?.key||"",host:room?.teams[0]?.members[0]===p,
      slots,locked:!!room?.gate
    })
  }

  list(p) {
    const rooms=Array.from(this.rooms.values(),r=>({
      code:r.key,host:r.teams[0].members[0].name,locked:!!r.gate,count:r.slots.filter(Boolean).length,max:30
    }))
    p.send({op:"rooms",rooms})
  }

  refreshRoom(r) {
    for (const t of r.teams) this.update(t)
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
    t.room=r
    r.teams.push(t)
    this.refreshRoom(r)
  }

  cancel(t) {
    this.queue.delete(t)
    const r=t.room
    if (!r) return this.update(t)
    if (r.teams[0]===t) {
      this.rooms.delete(r.key)
      for (const side of r.teams) { side.room=null; this.update(side) }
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
    this.queue.delete(t)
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
    if (p.match) this.back(p,Date.now())
    this.leave(p)
  }

  receive(p,d,now=Date.now(),proof=null) {
    if (!this.players.has(p)) return
    if (d.op==="ping") return p.send({op:"pong"})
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
      return this.update(p.team)
    }
    const t=p.team
    if (d.op==="leave") {
      this.leave(p)
      this.makeTeam(p)
      return this.update(p.team)
    }
    if (t.members.some(q=>q.match)) return error(p,"Chờ đồng đội trở về sảnh.")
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
      case "join": {
        const dest=this.teams.get(d.code)
        if (!dest || dest===t || this.queue.has(dest)) return error(p,"Mã đội không hợp lệ hoặc đội đang tìm trận.")
        if (dest.room) return error(p,"Đội đang ở phòng custom. Hãy vào từ danh sách phòng.")
        if (dest.members.length>=3) return error(p,"Đội đã đủ 3 người.")
        if (t.members.length!==1) return error(p,"Rời đội hiện tại trước khi gia nhập.")
        const active=dest.members.find(q=>q.match)?.match
        const side=active?.teams.indexOf(dest)
        if (active && (active.custom || active.over || now>=active.takeoff || active.roster.filter(r=>r.side===side).length>=3))
          return error(p,"Đội đang thi đấu. Hãy chờ trận sau.")
        this.leave(p)
        p.team=dest
        dest.members.push(p)
        if (active) this.admit(active,[p],side,now)
        this.update(dest)
        return
      }
      case "queue": {
        p.browsing=false
        const warm=[...this.matches].find(m=>!m.custom && !m.over && now<m.takeoff && m.teams.length<10)
        if (warm) {
          warm.teams.push(t)
          this.admit(warm,t.members,warm.teams.length-1,now)
          return
        }
        const [other]=this.queue
        if (other) return this.start([other,t],now)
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
    m.rule=schedule(m.alive)
    for (const member of m.roster.slice(-players.length))
      for (const q of existing) q.send({op:"joined",member,rule:m.rule,alive:m.alive})
    for (const p of players) this.begin(p,now)
  }

  seat(m,p,side,i) {
    Object.assign(p,{match:m,side,alive:true,phase:"waiting",crouch:0,prone:0,shots:new Map(),hp:100,
      seq:0,nextShot:0,blast:0,lastState:0,pos:null,armor:{},life:{},bag:new Map([["melee",1]]),
      items:[],healAt:0,attackers:new Map(),outsideSince:0,motion:3,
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

  start(teams,now,slots=null) {
    const m={teams,custom:!!slots,alive:0,seed:crypto.getRandomValues(new Uint32Array(1))[0],roster:[],scores:[],
      players:new Set(),over:false,pending:new Map(),drops:0,takeoff:now+WAIT,airborne:false}
    this.matches.add(m)
    populate(m)
    for (const [side,t] of teams.entries()) {
      this.queue.delete(t)
      if (t.room) this.rooms.delete(t.room.key)
      t.room=null
      for (const [i,p] of t.members.entries()) {
        const seat=slots?slots.indexOf(p):side*3+i
        this.seat(m,p,Math.floor(seat/3),seat%3)
      }
    }
    m.rule=schedule(m.alive)
    for (const p of m.players) this.begin(p,now)
  }

  back(p,now) {
    const m=p.match
    if (!m.over && p.alive) this.out(p,now,null,"leave")
    m.players.delete(p)
    if (!m.players.size) this.matches.delete(m)
    p.match=null
    this.update(p.team)
  }

  tick(now) {
    for (const m of this.matches) {
      if (m.over) continue
      this.advance(m,now)
      if (!m.airborne) continue
      const elapsed=(now-m.takeoff)/1000
      const {phase,radius}=circle(m.rule,elapsed)
      for (const p of m.players) {
        if (!p.alive || m.over) continue
        if (p.phase==="chute" && now-p.jumpAt>45000) this.out(p,now,null,"timeout")
        if (p.phase!=="ground") continue
        if (radius>0 && Math.hypot(p.pos[0],p.pos[2])<=radius) p.outsideSince=0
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
      m.airborne=true
      m.rule=schedule(m.alive)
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

  hurt(p,source,raw,head,weapon,now,from=source?.pos||p.pos) {
    if (!p.alive || p.match.over || p.phase!=="ground") return
    const amount=weapon==="zone"?raw:absorb(p,raw,head)
    if (source && p!==source && amount>0) {
      source.score.damage+=Math.min(p.hp,amount)
      p.attackers.set(source,now)
    }
    p.hp=Math.max(0,p.hp-amount)
    p.healAt=0
    p.send({op:"hurt",pos:from,amount,head,hp:p.hp,life:{...p.life},armor:{...p.armor}})
    if (!p.hp) {
      this.crate(p)
      this.out(p,now,p===source?null:source,weapon)
    }
  }

  out(p,now,killer,weapon) {
    const m=p.match
    if (!p.alive || m.over) return
    p.alive=false
    m.alive--
    for (const [key,lock] of m.pending) if (lock.p===p) m.pending.delete(key)
    if (killer) {
      killer.score.kills++
      for (const [a,t] of p.attackers)
        if (a!==killer && now-t<=15000 && a.match===m) a.score.assists++
    }
    broadcast(m,{op:"out",alive:m.alive,id:p.id,name:p.name,by:killer?.name||"",killer:killer?.id||"",
      weapon:gunFor(weapon)?.name||weapon,scores:m.scores})
    const sides=new Set([...m.players].filter(q=>q.alive).map(q=>q.side))
    if (sides.size>1) return
    const [winner]=sides
    m.over=true
    m.closeAt=now+45000
    for (const q of m.players) {
      const xp=(!m.custom && m.airborne && q.account && (q!==p || weapon!=="leave"))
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
        const budget=Math.min(4,p.motion+dt*9.3)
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
    if (Array.isArray(d.items) && d.items.length<=40) p.items=d.items
    p.crouch=Math.max(0,Math.min(1,a[2]))
    p.prone=Math.max(0,Math.min(1-p.crouch,a[3]))
    p.weapon=d.weapon
    const pose=a.slice()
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
