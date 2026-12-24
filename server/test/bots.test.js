import test from "node:test"
import assert from "node:assert/strict"
import build from "../build.json" with {type:"json"}
import {Lobby} from "../lobby.js"
import {circle} from "../zone.js"
import {blocked,visible,eye} from "../cover.js"
import {ground,walk,gap} from "../navigation.js"
import {give} from "../supplies.js"

function player(lobby,name="Guest"){
  const log=[]
  const p=lobby.connect(msg=>log.push(msg))
  lobby.receive(p,{op:"hello",build,name},0)
  p.log=log
  return p
}

function solo(){
  const l=new Lobby(),p=player(l)
  l.receive(p,{op:"queue"},0)
  l.tick(59999)
  assert.ok(!p.match)
  l.tick(60000)
  const m=p.match
  m.seed=47
  l.tick(m.takeoff)
  const bots=[...m.players].filter(q=>q.bot)
  return {l,m,p,bots}
}

// Isolate a single squad member at the road through Chợ Đồi.
function scene(){
  const {l,m,p,bots}=solo()
  const bot=bots.find(b=>b.side===1)
  for(const b of bots) if(b!==bot) b.phase="waiting"
  Object.assign(bot,{phase:"ground",pos:ground(-48,0),weapon:"gun0"})
  Object.assign(p,{phase:"ground",pos:ground(-23,0)})
  bot.botState.yaw=-Math.PI/2
  bot.botState.mag=30
  give(bot,{item:"gun0",ammo:30})
  m.loot.clear()
  return {l,m,p,bot,bots}
}

test("one fill at takeoff, real jumps and loot, no schedule drift or orphan match",()=>{
  const {l,m,p,bots}=solo()
  assert.equal(bots.length,29)
  assert.equal(new Set(m.roster.map(r=>r.spawn)).size,30)
  const rule=m.rule
  p.phase="ground"
  p.pos=ground(555,555)
  for(let t=250;t<=42000;t+=250){
    const prev=bots.map(b=>b.phase==="ground"?b.pos:null)
    l.tick(m.takeoff+t)
    bots.forEach((b,i)=>{
      if(!prev[i]) return
      assert.ok(gap(prev[i],b.pos)<=1.751)
      assert.ok(!blocked(prev[i],b.pos,true))
      assert.deepEqual(b.pos,ground(b.pos[0],b.pos[2]))
    })
  }
  assert.equal(p.log.filter(d=>d.op==="jump").length,29)
  assert.ok(new Set(bots.map(b=>b.jumpAt)).size>=3)
  assert.ok(bots.every(b=>b.phase==="ground" && b.weapon!=="melee"))
  assert.equal(p.hp,100)
  l.out(bots[0],118000)
  l.tick(118250)
  l.receive(p,{op:"ping"},118250)
  assert.deepEqual(p.log.at(-1),{op:"pong",elapsed:43.25})
  assert.equal(m.rule,rule)
  assert.equal(m.alive,29)
  l.back(p,119000)
  assert.equal(l.matches.size,0)
  assert.ok(!l.bots.matches.has(m))
})

test("no bot injection into airborne quick matches or custom rooms",()=>{
  for(const custom of [false,true]){
    const l=new Lobby(),a=player(l),b=player(l,"Other")
    if(custom){
      l.receive(a,{op:"create"},0)
      l.receive(b,{op:"enter",code:a.team.room.key},0)
      l.receive(a,{op:"start"},100000)
    }else{
      l.receive(a,{op:"queue"},0)
      l.receive(b,{op:"queue"},1000)
    }
    const m=a.match
    l.tick(m.takeoff)
    l.tick(m.takeoff+61000)
    assert.equal(m.players.size,2)
    assert.ok(!m.botFilled)
  }
})

test("damage follows the shifted ring and the final closure is permanent",()=>{
  const l=new Lobby(),p=player(l),q=player(l,"Other")
  l.receive(p,{op:"queue"},0)
  l.receive(q,{op:"queue"},100)
  const m=p.match
  m.seed=47
  l.tick(m.takeoff)
  const r=m.rule
  const t=r.wait+5*(r.move+r.rest)+r.move
  const last=circle(r,t)
  assert.ok(Math.hypot(...last.center)>last.radius)
  p.phase=q.phase="ground"
  p.pos=ground(...last.center)
  q.pos=ground(0,0)
  for(let i=0;i<=1;i++) l.tick(m.takeoff+1000*(t+i))
  assert.equal(p.hp,100)
  assert.equal(q.hp,90)
  q.pos=p.pos
  l.tick(m.takeoff+1000*(t+2))
  for(let i=0;i<=1;i++) l.tick(m.takeoff+1000*(t+r.rest+r.move+i))
  assert.equal(p.hp,90)
})

test("continuous line of sight, reaction delay, smoke and limited ammo",()=>{
  const {l,p,bot,m}=scene()
  l.tick(76000)
  assert.equal(bot.botState.target,p.id)
  assert.equal(bot.seq,0)
  l.tick(77000)
  assert.equal(bot.seq,1)
  assert.equal(bot.bag.get("ammo0"),29)
  l.bots.smoke(m,bot.pos,77100)
  l.tick(77250)
  assert.equal(bot.seq,1)
  assert.equal(bot.botState.target,undefined)
  assert.notEqual(bot.botState.memory.pos,p.pos)
  bot.bag.delete("ammo0")
  l.tick(109000)
  assert.equal(bot.seq,1)
})

test("a cabin blocks vision even at point blank range, sound does not grant sight",()=>{
  const {l,p,bot,m}=scene()
  bot.pos=ground(-68,9)
  p.pos=ground(-67,9)
  assert.ok(!visible(eye(bot),eye(p)))
  l.bots.hear(m,p,75900,false)
  l.tick(76000)
  assert.ok(bot.botState.sound)
  assert.equal(bot.botState.target,undefined)
  assert.equal(bot.seq,0)
  assert.ok(!blocked(ground(-68,9),bot.pos,true))
})

test("movement can navigate around a tree without entering its collider",()=>{
  const bot={pos:ground(-85,11),botState:{}}
  const goal=ground(-75,11)
  assert.ok(blocked(bot.pos,goal,true))
  for(let i=0;i<30;i++){
    const start=bot.pos
    walk(bot,goal,5,.25,i*250)
    assert.ok(!blocked(start,bot.pos,true))
  }
  assert.ok(gap(bot.pos,goal)<.2)
})

test("healing takes time and rescue uses interruptible holds",()=>{
  const {l,p,bot,bots}=scene()
  p.pos=ground(400,0)
  bot.hp=30
  give(bot,{item:"kits",count:1})
  l.tick(76000)
  l.tick(77750)
  assert.equal(bot.hp,30)
  l.tick(78250)
  assert.equal(bot.hp,100)
  assert.ok(!bot.bag.has("kits"))
  const mate=bots.find(q=>q.side===bot.side && q!==bot)
  mate.pos=ground(-41,0)
  mate.phase="ground"
  l.hurt(mate,null,120,false,"zone",78500)
  l.tick(78750)
  assert.equal(bot.botState.mode,"assist")
  for(let t=79000;t<=80000;t+=250) l.tick(t)
  assert.equal(mate.rescuer,bot)
  l.hurt(bot,null,1,false,"zone",80050)
  assert.equal(mate.rescuer,null)
  for(let t=80250;t<=86000;t+=250) l.tick(t)
  assert.ok(mate.down)
  l.tick(86250)
  assert.equal(mate.down,null)
  assert.equal(mate.hp,30)
})

test("safe rotation takes priority and ignores reserved loot",()=>{
  const {l,p,bot,m}=scene()
  p.pos=bot.pos
  m.loot.set("test",{item:"kits",pos:bot.pos,count:1})
  l.play(p,{op:"claim",key:"test"},75800)
  l.bots.smoke(m,bot.pos,75900)
  l.tick(76000)
  assert.equal(m.pending.get("test").p,p)
  assert.ok(!bot.bag.has("kits"))
  bot.pos=ground(580,580)
  const dest=ground(...m.rule.centers[1])
  const d=gap(bot.pos,dest)
  l.tick(m.takeoff+1000*m.rule.wait)
  assert.equal(bot.botState.mode,"rotate")
  assert.ok(gap(bot.pos,dest)<d)
})

test("a frag has a fuse and cannot follow its target through a retreat",()=>{
  const {l,p,bot}=scene()
  give(bot,{item:"ammo3",count:1})
  l.tick(76000)
  l.tick(78500)
  assert.equal(bot.botState.mode,"throw")
  assert.ok(bot.bag.has("ammo3"))
  const aim=bot.botState.frag.pos.slice()
  p.pos=ground(10,0)
  l.tick(79500)
  assert.equal(p.log.some(d=>d.op==="blast"),false)
  l.tick(80500)
  assert.deepEqual(p.log.find(d=>d.op==="blast").pos,aim)
  assert.ok(!bot.bag.has("ammo3"))
  assert.equal(p.hp,100)
})
