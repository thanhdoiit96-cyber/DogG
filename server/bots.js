import layout from "./layout.json" with {type:"json"}
import {schedule} from "./zone.js"
import {gunFor} from "./supplies.js"
import {blocked,eye,visible,obscured} from "./cover.js"
import {gap,ground,walk} from "./navigation.js"

const distance=(a,b)=>Math.hypot(a[0]-b[0],a[1]-b[1],a[2]-b[2])
const facing=(a,b)=>Math.atan2(a[0]-b[0],a[2]-b[2])
const radial=(a,r,angle)=>ground(a[0]+r*Math.cos(angle),a[2]+r*Math.sin(angle))
const ammo=bot=>"ammo"+gunFor(bot.weapon)?.pool
const targetable=p=>p.alive && !p.down && p.phase==="ground" && p.pos
const bearing=(a,b)=>Math.atan2(b[2]-a[2],b[0]-a[0])

function perceive(bot,clouds,now) {
  const s=bot.botState,from=eye(bot)
  let target=null,best=Infinity
  for(const p of bot.match.players) {
    if(p.side===bot.side || !targetable(p)) continue
    const d=distance(bot.pos,p.pos)
    if(d>105) continue
    const attacker=now-(bot.attackers.get(p)??-Infinity)<3500
    if(!attacker && d>13 && Math.cos(s.yaw-facing(bot.pos,p.pos))<.26) continue
    const priority=d-(attacker?30:0)-(s.target===p.id?14:0)
    if(priority>=best) continue
    const to=eye(p)
    if(obscured(from,to,clouds) || !visible(from,to)) continue
    target=p
    best=priority
  }
  if(target) {
    if(s.target!==target.id) {
      s.aimAt=now+350+Math.random()*500
      s.burst=0
      s.seenAt=now
    }
    s.memory={pos:target.pos.slice(),until:now+5000}
    s.yaw=facing(bot.pos,target.pos)
  }
  s.target=target?.id
  return target
}

// Only select items we can use. Locks and commits go through the same path as human pickups.
function useful(bot,item) {
  if(gunFor(item)) return !bot.bag.has(ammo(bot))
  if(item===ammo(bot)) return (bot.bag.get(item)||0)<100
  if(item==="kits" || item==="ammo4" || item==="ammo3") return (bot.bag.get(item)||0)<2
  if(["helm","heavy"].includes(item)) return !bot.armor.head
  return ["vest","plate","titan"].includes(item) && !bot.armor.body
}

function loot(lobby,bot,now) {
  const m=bot.match,s=bot.botState
  if(now>=s.searchAt) {
    s.searchAt=now+1000
    s.loot=null
    let best=32
    for(const [key,row] of m.loot) {
      if(Math.abs(row.pos[0]-bot.pos[0])>32 || Math.abs(row.pos[2]-bot.pos[2])>32 ||
          row.ready>now || row.side===bot.side || m.pending.has(key) || !useful(bot,row.item)) continue
      const score=distance(bot.pos,row.pos)+(gunFor(row.item)?0:3)
      if(score>=best || !visible(eye(bot),[row.pos[0],row.pos[1]+.35,row.pos[2]])) continue
      best=score
      s.loot=key
    }
  }
  const key=s.loot,row=m.loot.get(key)
  if(!row || !useful(bot,row.item) || m.pending.has(key)) return
  if(distance(bot.pos,row.pos)>=3.5) return row.pos
  if(!visible(eye(bot),[row.pos[0],row.pos[1]+.35,row.pos[2]])) return
  lobby.play(bot,{op:"claim",key},now)
  if(m.pending.get(key)?.p!==bot) return
  lobby.play(bot,{op:"commit",key,ok:true},now)
  if(gunFor(row.item)) {
    bot.weapon=row.item
    s.mag=Math.min(row.ammo,gunFor(bot.weapon).capacity)
  }
  s.searchAt=now+250
}

function shoot(lobby,bot,target,now) {
  const s=bot.botState,gun=gunFor(bot.weapon)
  const d=distance(bot.pos,target.pos)
  if(now<s.aimAt || now<bot.nextShot || !gun || !bot.bag.has(ammo(bot)) ||
     d>Math.min(gun.pellets>1?17:60,3+gun.speed*.32)) return
  const seq=bot.seq+1
  if(s.mag<=0){
    s.mag=Math.min(gun.capacity,bot.bag.get(ammo(bot)))
    s.aimAt=now+2200
    return
  }
  const chance=Math.max(.1,.51-d*.009-target.prone*.08)
  const hit=Math.random()<chance
  const to=eye(target)
  to[1]-=.32
  if(!hit) to[0]+=Math.random()<.5?-1.5:1.5
  lobby.play(bot,{op:"shot",weapon:bot.weapon,seq,to},now)
  if(!bot.shots.has(seq)) return
  s.mag--
  if(hit) {
    const pellets=gun.pellets===1 ? 1 : Math.max(1,Math.floor(6-d*.25))
    for(let i=0;i<pellets && !target.down && target.alive && !bot.match.over;i++)
      lobby.play(bot,{op:"hit",seq,target:target.id,zone:Math.random()<.7?1:2},now)
  }
  if(++s.burst>=3 || gun.rpm<300) {
    s.burst=0
    s.aimAt=now+850+Math.random()*650
  }
}

function findCover(bot,target) {
  const from=eye(target),away=bearing(target.pos,bot.pos)
  for(const r of [3,6,10]) {
    for(const turn of [0,1,-1,1.6,-1.6,2.3,-2.3]){
      const pos=radial(bot.pos,r,away+turn)
      if(!blocked(pos,pos,true) && !visible(from,[pos[0],pos[1]+1.4,pos[2]])) return pos
    }
  }
  return radial(bot.pos,9,away)
}

function decide(lobby,bot,state,zone,now) {
  const s=bot.botState
  const target=perceive(bot,state.clouds,now)
  const d=target?gap(bot.pos,target.pos):Infinity
  const center=ground(...zone.next)
  const margin=zone.radius-Math.hypot(bot.pos[0]-zone.center[0],bot.pos[2]-zone.center[1])
  const safe=zone.nextRadius*.8
  const travel=gap(bot.pos,center)-safe
  const urgent=margin<3 || (travel>0 && zone.remaining<travel/4+22)
  const action=(mode,goal=null,speed=0)=>{
    s.mode=mode
    return {goal,speed}
  }
  const party=state.sides[bot.side].filter(p=>p.match===bot.match && p.alive && p.pos && p.phase==="ground")
  const mate=party.find(p=>p.down && (!p.rescuer || p.rescuer===bot) &&
    p.down.until-now>=(bot.rescue?0:6000) && gap(bot.pos,p.pos)<45)
  const armed=bot.bag.has(ammo(bot))
  // Commit to the observed spot. A moving opponent can escape during the fuse.
  if(s.frag) {
    if(urgent || party.some(p=>gap(p.pos,s.frag.pos)<8)) s.frag=null
    else if(now<s.frag.at) return action("throw")
    else {
      lobby.play(bot,{op:"blast",pos:s.frag.pos,smoke:false},now)
      s.frag=null
      s.throwAt=now+12000
      return action("throw")
    }
  }
  if(!urgent && mate && d>22 && (!target || bot.rescue)) {
    if(lobby.canRescue(bot,mate,now)) {
      lobby.play(bot,{op:bot.rescue?"holdRescue":"rescue",target:mate.id},now)
      return action("rescue")
    }
    if(!bot.rescue) return action("assist",mate.pos,6)
  }
  if(bot.rescue) lobby.stopRescue(bot)
  if(urgent) {
    bot.healAt=0
    if(target && d<18 && armed) shoot(lobby,bot,target,now)
    return action("rotate",radial(center,Math.min(10,safe*.6),s.angle),7)
  }
  if(!target && bot.hp<=60 && bot.bag.has("kits")){
    if(bot.healAt && now-bot.healAt>=5000) bot.healAt=0
    lobby.play(bot,{op:bot.healAt?"heal":"healing"},now)
    return action("heal")
  }
  bot.healAt=0
  if(target && (!armed || bot.hp<=40 && (bot.bag.has("kits") || now-s.seenAt<2500))) {
    if(now>=s.coverAt) {
      s.coverAt=now+1800
      s.cover=findCover(bot,target)
      if(bot.bag.has("ammo4") && d>8)
        lobby.play(bot,{op:"blast",pos:bot.pos.slice(),smoke:true},now)
    }
    return action("cover",s.cover,6)
  }
  if(target) {
    if(bot.bag.has("ammo3") && now>=s.throwAt && now-s.seenAt>2250 && d>=12 && d<=28 &&
       !party.some(p=>gap(p.pos,target.pos)<10)) {
      const pos=radial(target.pos,1+Math.random()*2,Math.random()*2*Math.PI)
      pos[1]+=.3
      if(visible(eye(bot),pos)) {
        s.frag={pos,at:now+2000}
        return action("throw")
      }
    }
    shoot(lobby,bot,target,now)
    const gun=gunFor(bot.weapon)
    const range=gun.pellets>1?10:Math.min(29,gun.speed*.22)
    const angle=bearing(bot.pos,target.pos)
    if(d>range+6) return action("flank",radial(target.pos,range,angle+Math.PI+s.hand*.6),5.5)
    if(d<range*.48) return action("withdraw",radial(bot.pos,5,angle+Math.PI),3.4)
    const sign=Math.floor(now/2100)%2===0?s.hand:-s.hand
    return action("strafe",radial(bot.pos,4,angle+sign*Math.PI/2),3.1)
  }
  if(!armed || travel<35 || now<s.equipUntil) {
    const item=loot(lobby,bot,now)
    if(item) return action("loot",item,4.6)
  }
  if(now<s.equipUntil) return action("equip")
  if(s.memory?.until>now && gap(bot.pos,s.memory.pos)>2) return action("search",s.memory.pos,4.4)
  if(s.sound?.until>now && gap(bot.pos,s.sound.pos)>3) return action("listen",s.sound.pos,4)
  const leader=party.find(p=>!p.down)
  if(leader && leader!==bot && gap(bot.pos,leader.pos)>12 &&
     (gap(leader.pos,center)<Math.max(safe,gap(bot.pos,center)+30) || !leader.bot && zone.remaining>75))
    return action("regroup",radial(leader.pos,5,s.angle),6.3)
  if(travel>0) return action("rotate",radial(center,safe*.68,s.angle),5.8)
  if(now>=s.patrolAt || s.phase!==zone.phase || gap(bot.pos,s.patrol)<2) {
    s.phase=zone.phase
    s.patrolAt=now+24000
    s.patrol=radial(center,safe*(.2+.75*Math.random()),Math.random()*2*Math.PI)
  }
  return action("patrol",s.patrol,3.8)
}

export class BotServer {
  constructor(lobby) {
    this.lobby=lobby
    this.matches=new WeakMap()
  }

  ensure(m) {
    if(m.botFilled || m.custom || m.airborne || !m.botEligible) return
    m.botFilled=true
    const bots=[]
    const seats=new Set(m.roster.map(r=>r.spawn))
    for(let spawn=0;spawn<30;spawn++) {
      if(seats.has(spawn)) continue
      const side=Math.floor(spawn/3),slot=spawn%3
      const bot={
        id:"bot_"+crypto.randomUUID().slice(0,10),
        name:"BOT-"+String(bots.length+1).padStart(2,"0"),
        bot:true,send(){},team:{members:[]},account:null
      }
      this.lobby.seat(m,bot,side,slot)
      // Each village has 13 caches. The first cache of each spawn is outdoors.
      const site=(side+m.seed)%10
      const landing=layout.points[site*65+slot*15]
      bot.weapon="melee"
      bot.botState={landing,yaw:0,hand:slot===1?-1:1,angle:(side/10+slot/3)*2*Math.PI,
        patrolAt:0,coverAt:0,searchAt:0,throwAt:0,aimAt:0,mode:"plane"}
      bots.push(bot)
    }
    const sides=Array.from({length:10},(_,i)=>[...m.players].filter(p=>p.side===i))
    this.matches.set(m,{bots,sides,clouds:[],updated:m.takeoff})
    m.rule=schedule(m.alive,m.seed)
    for(const member of m.roster.filter(r=>!seats.has(r.spawn)))
      for(const p of m.players) if(!p.bot) p.send({op:"joined",member,rule:m.rule,alive:m.alive})
  }

  hear(m,source,now,quiet) {
    const state=this.matches.get(m)
    if(!state) return
    for(const bot of state.bots) {
      if(bot.side===source.side || !targetable(bot) || gap(source.pos,bot.pos)>(quiet?42:145)) continue
      // Noise gives a rough search position, never a target lock.
      bot.botState.sound={pos:radial(source.pos,4+Math.random()*7,Math.random()*2*Math.PI),until:now+4500}
    }
  }

  smoke(m,pos,now) {
    this.matches.get(m)?.clouds.push({pos,until:now+30000})
  }

  tick(m,now,zone) {
    const state=this.matches.get(m)
    if(!state || !m.airborne || m.over) return
    const dt=Math.min(.4,Math.max(0,(now-state.updated)/1000))
    state.updated=now
    state.clouds=state.clouds.filter(c=>c.until>now)
    for(const bot of state.bots) {
      if(m.over) break
      if(!bot.alive) continue
      const s=bot.botState
      if(bot.phase==="plane"){
        const progress=(s.landing[0]-m.rule.from)/(m.rule.to-m.rule.from)
        if(now<m.takeoff+progress*m.rule.flight*1000) continue
        this.lobby.jump(bot,now)
      }
      if(bot.phase==="chute"){
        const start=[bot.exitX,202,0]
        const duration=Math.max((202-s.landing[1])/7.5,gap(start,s.landing)/14)
        const t=Math.min(1,(now-bot.jumpAt)/(duration*1000))
        bot.pos=start.map((v,i)=>v+(s.landing[i]-v)*t)
        if(t>=1) {
          bot.phase="ground"
          s.equipUntil=now+2500
        }
        s.mode="chute"
      }
      if(bot.down) {
        s.frag=null
        s.target=null
      }
      if(bot.phase==="ground" && !bot.down) {
        const prev=bot.pos
        const {goal,speed}=decide(this.lobby,bot,state,zone,now)
        if(goal) walk(bot,goal,speed,dt,now)
        if(!s.target && gap(prev,bot.pos)>.01) s.yaw=facing(prev,bot.pos)
      }
      const pose=[s.yaw,0,0,bot.down?1:0,s.target && !bot.down?1:0,bot.hp]
      const packet={op:"state",id:bot.id,pos:bot.pos,pose,weapon:bot.weapon,armor:{...bot.armor},phase:bot.phase}
      for(const p of m.players) if(!p.bot) p.send(packet)
    }
  }

  remove(m) {
    this.matches.delete(m)
  }
}
