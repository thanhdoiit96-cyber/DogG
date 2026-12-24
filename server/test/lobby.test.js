import test from "node:test"
import assert from "node:assert/strict"
import build from "../build.json" with {type:"json"}
import {schedule,circle} from "../zone.js"
import {blocked} from "../cover.js"
import {give} from "../supplies.js"
import { Lobby } from "../lobby.js"

function setup() {
  const lobby=new Lobby()
  const join=name=>{
    const log=[]
    const p=lobby.connect(d=>log.push(d))
    p.log=log
    p.now=1000
    p.sendOp=(op,data={},now=p.now)=>lobby.receive(p,{op,...data},now)
    p.lastOp=()=>log.at(-1)
    p.sendOp("hello",{name,build})
    return p
  }
  return {join,lobby}
}

function readyTeam(leader) {
  for (const p of leader.team.members) p.sendOp("ready",{ready:true})
}

test("bot fill is isolated per lobby and fills 30 players",()=>{
  for(let lobbyIndex=0;lobbyIndex<2;lobbyIndex++){
    const lobby=new Lobby()
    const log=[]
    const p=lobby.connect(d=>log.push(d))
    p.sendOp=(op,data={},now=1000)=>lobby.receive(p,{op,...data},now)
    p.sendOp("hello",{name:"Player"+lobbyIndex,build})
    p.sendOp("queue",{},1000)
    lobby.tick(61000)
    lobby.tick(76000)
    const match=[...lobby.matches][0]
    assert.ok(match)
    assert.equal(match.players.size,30)
    assert.equal([...match.players].filter(q=>q.bot).length,29)
  }
})

test("party capacity, leadership transfer and cancel",()=>{
  const {join,lobby}=setup()
  const a=join("Nam"), b=join("Bao"), c=join("Hue"), d=join("Kim")
  for(const p of [b,c,d]) p.sendOp("join",{code:a.team.key})
  assert.equal(d.lastOp().op,"error")
  assert.equal(a.team.members.length,3)
  b.sendOp("queue")
  assert.equal(b.lastOp().op,"error")
  readyTeam(a)
  a.sendOp("queue")
  assert.equal(lobby.queue.size,1)
  lobby.disconnect(a)
  assert.equal(b.lastOp().leader,true)
  assert.equal(lobby.queue.size,0)
  readyTeam(b)
  b.sendOp("queue")
  b.sendOp("cancel")
  assert.equal(c.lastOp().queued,false)
})

test("private 3v3, host only, isolation, disconnect",()=>{
  const {join,lobby}=setup()
  const a=join("1"), b=join("2"), outsider=join("3")
  for(const p of [a,b]) for(let i=0;i<2;i++) join("mate").sendOp("join",{code:p.team.key})
  a.sendOp("create")
  b.sendOp("enter",{code:a.lastOp().room})
  outsider.sendOp("queue")
  b.sendOp("start")
  assert.equal(b.lastOp().op,"error")
  a.sendOp("start")
  assert.equal(a.lastOp().roster.length,6)
  assert.equal(a.lastOp().seed,b.lastOp().seed)
  assert.equal(outsider.lastOp().queued,true)
  for(const p of [...a.match.players]) if (p.side===1) lobby.disconnect(p)
  assert.equal(a.lastOp().winner,0)
  assert.equal(lobby.rooms.size,0)
})

test("matchmaking, single loot owner, friendly fire, hit limits and end",()=>{
  const {join,lobby}=setup()
  const a=join("a"), b=join("b"), c=join("c")
  c.sendOp("join",{code:a.team.key})
  readyTeam(a)
  a.sendOp("queue")
  b.sendOp("queue")
  assert.equal(c.lastOp().op,"start")
  for (const p of [a,b,c]) land(p)
  const key="loot_1"
  assert.equal(a.match.loot.size,719)
  a.sendOp("claim",{key})
  b.sendOp("claim",{key})
  assert.equal(b.lastOp().ok,false)
  a.sendOp("commit",{key,ok:false})
  b.sendOp("claim",{key})
  assert.ok(b.lastOp().ok)
  b.sendOp("commit",{key,ok:true})
  assert.equal(c.lastOp().op,"taken")
  a.sendOp("claim",{key})
  assert.equal(a.lastOp().ok,false)
  give(a,{item:"gun0",ammo:30})
  for (const p of [a,b,c]) p.sendOp("state",{...pose,armor:{head:"helm",body:"invalid"}})
  assert.deepEqual(a.lastOp().armor,{})
  a.sendOp("shot",{seq:1,weapon:"gun0",to:[0,1,10]})
  a.sendOp("hit",{seq:1,target:c.id,zone:0})
  assert.equal(c.lastOp().op,"shot")
  a.sendOp("hit",{seq:1,target:b.id,zone:1,amount:999})
  assert.equal(b.lastOp().amount,41)
  a.sendOp("hit",{seq:1,target:b.id,zone:0})
  assert.equal(b.lastOp().amount,41)
  b.sendOp("dead")
  assert.equal(b.alive,true)
  a.sendOp("shot",{seq:2,weapon:"gun0",to:pose.pos},27200)
  a.sendOp("hit",{seq:2,target:b.id,zone:0},27201)
  assert.equal(a.lastOp().winner,0)
  assert.equal(a.score.kills,1)
  assert.equal(a.score.damage,100)
})

const pose={pos:[-62.56,14,19.86],pose:[0,0,0,0,0,100],weapon:"gun0"}
function land(p) {
  p.sendOp("jump",{},21000)
  p.sendOp("state",{...pose, landed:true},26000)
  p.now=27000
}

test("15-second gate, automatic jump, airborne protection and team-only pins",()=>{
  const {join}=setup()
  const a=join("A"), b=join("B"), c=join("C")
  c.sendOp("join",{code:a.team.key})
  readyTeam(a)
  a.sendOp("queue")
  b.sendOp("queue")
  a.sendOp("jump",{},15999)
  a.sendOp("claim",{key:"loot_1"},15999)
  assert.equal(a.lastOp().op,"start")
  a.sendOp("mark",{at:[-78,25]})
  assert.deepEqual(c.lastOp().at,[-78,25])
  a.sendOp("mark",{at:[300,0]})
  a.sendOp("mark",{at:[601,0]})
  assert.deepEqual(c.lastOp().at,[300,0])
  a.sendOp("mark",{at:null})
  assert.equal(c.lastOp().at,null)
  assert.equal(b.log.some(d=>d.op==="mark"),false)
  a.sendOp("jump",{},16000)
  assert.equal(a.phase,"chute")
  assert.equal(b.phase,"plane")
  assert.equal(c.log.filter(d=>d.op==="flight").length,1)
  a.sendOp("dead",{},16100)
  assert.equal(a.alive,true)
  b.sendOp("state",pose,28000)
  assert.equal(c.phase,"chute")
  assert.equal(b.phase,"chute")
  assert.equal(c.log.filter(d=>d.op==="jump").length,3)
})

test("enemy crate survives final kill, preserves gear, and has exclusive claims",()=>{
  const {join,lobby}=setup()
  const a=join("a"), b=join("b"), c=join("c")
  c.sendOp("join",{code:a.team.key})
  readyTeam(a)
  a.sendOp("queue")
  b.sendOp("queue")
  for (const p of [a,b,c]) land(p)
  const items=[["heavy",7],["titan",36],["ammo5",31],["gun0",38,1,["dot","large"]],["vest",0],["bad",5]]
  give(b,{item:"heavy",hp:7})
  give(b,{item:"titan",hp:36})
  give(b,{item:"ammo5",count:31})
  give(b,{item:"gun0",ammo:38,mounts:{optic:"dot",mag:"large"}})
  b.sendOp("state",{...pose,items})
  lobby.hurt(b,null,200,false,"zone",27100)
  const crate=c.log.find(d=>d.op==="crate")
  assert.equal(crate.items.length,5)
  const byKey=Object.fromEntries(crate.items.map(row=>[row.item,row]))
  assert.equal(byKey.heavy.hp,7)
  assert.equal(byKey.titan.hp,36)
  assert.equal(byKey.ammo5.count,31)
  assert.equal(byKey.gun0.ammo,38)
  assert.deepEqual(byKey.gun0.mounts,{optic:"dot",mag:"large"})
  assert.equal(b.log.some(d=>d.op==="crate"),false)
  const key=crate.items[0].key
  a.pos=[0,0,0]
  a.sendOp("claim",{key})
  assert.equal(a.lastOp().ok,false)
  c.sendOp("claim",{key})
  assert.equal(c.lastOp().ok,true)
  a.sendOp("state",pose,27100)
  assert.equal(a.lastOp().op,"correct")
  a.pos=pose.pos
  a.sendOp("claim",{key},27101)
  assert.equal(a.lastOp().ok,false)
  c.sendOp("commit",{key,ok:true},27200)
  assert.equal(a.lastOp().op,"taken")
  a.sendOp("claim",{key},27300)
  assert.equal(a.lastOp().ok,false)
})


test("solid cabin wall blocks both blast and bullet checks while an open door is clear",()=>{
  assert.equal(blocked([-68,15.6,9],[-67,15.6,9]),true)
  assert.equal(blocked([-63,15.6,7],[-63,15.6,9]),false)
})

test("exact release required, including absent build",()=>{
  const lobby=new Lobby()
  const messages=[]
  const p=lobby.connect(d=>messages.push(d))
  for (const version of [undefined,build-1,build+1]) {
    lobby.receive(p,{op:"hello",name:"A",build:version})
    assert.equal(messages.at(-1).op,"upgrade")
    assert.equal(lobby.teams.size,0)
  }
})

test("join in warmup only, team and leader retained for rematch, reset score",()=>{
  const {join,lobby}=setup()
  const a=join("a"),b=join("b"),c=join("c"),d=join("d")
  const code=a.team.key
  a.sendOp("queue")
  b.sendOp("queue")
  c.sendOp("join",{code},15999)
  assert.equal(c.lastOp().wait,.001)
  assert.equal(a.lastOp().op,"joined")
  d.sendOp("join",{code},16000)
  assert.equal(d.lastOp().op,"error")
  assert.equal(d.match,undefined)
  lobby.tick(16000)
  for (const p of [a,b,c]) land(p)
  lobby.hurt(b,c,35,false,"gun0",27100)
  lobby.hurt(b,a,96,true,"gun0",30000)
  assert.equal(a.score.kills,1)
  assert.equal(c.score.assists,1)
  a.sendOp("back")
  assert.ok(a.lastOp().busy)
  a.sendOp("queue")
  assert.equal(lobby.queue.size,0)
  c.sendOp("back")
  b.sendOp("back")
  assert.equal(a.lastOp().team,code)
  assert.ok(a.lastOp().leader)
  assert.equal(c.team,a.team)
  assert.equal(lobby.matches.size,0)
  readyTeam(a)
  a.sendOp("queue")
  b.sendOp("queue")
  assert.equal(a.lastOp().roster.length,3)
  assert.equal(a.score.kills+c.score.assists,0)
})

test("server controls movement, ownership, damage, armor, healing and last circle",()=>{
  const {join,lobby}=setup()
  const a=join("a"),b=join("b")
  a.sendOp("queue")
  b.sendOp("queue")
  for (const p of [a,b]) land(p)
  a.sendOp("state",{...pose,pos:[150,14,0]})
  assert.equal(a.lastOp().op,"correct")
  for (const key of ["loot_550","loot_999","air_0_rifle","pile_200"]) {
    a.sendOp("claim",{key})
    assert.equal(a.lastOp().ok,false)
  }
  a.sendOp("shot",{weapon:"gun0",seq:1,to:pose.pos})
  assert.equal(a.shots.size,0)
  a.sendOp("drop",{pos:pose.pos,item:"gun0",amount:30})
  assert.equal(a.match.drops,0)
  a.sendOp("claim",{key:"loot_1"})
  a.sendOp("commit",{key:"loot_1",ok:true})
  assert.equal(a.bag.get("ammo0"),30)
  give(b,{item:"vest",hp:105})
  a.sendOp("shot",{weapon:"gun0",seq:2,to:pose.pos})
  a.sendOp("hit",{seq:2,target:b.id,zone:1})
  assert.equal(b.hp,70)
  assert.equal(b.life.vest,64)
  b.sendOp("state",pose,27200)
  assert.equal(a.lastOp().pose[5],70)
  give(b,{item:"kits",count:1})
  b.sendOp("healing",{},27300)
  b.sendOp("heal",{},27400)
  assert.equal(b.hp,70)
  b.sendOp("heal",{},29700)
  assert.equal(b.hp,100)
  assert.equal(b.bag.has("kits"),false)
  lobby.tick(1500000)
  lobby.tick(1501000)
  assert.ok(b.hp<=100)
})


test("regular warmup fills 10 teams of 3, keeps team 11 in queue and ends on last side",()=>{
  const {lobby,join}=setup()
  const leaders=[]
  for (let i=0;i<11;i++) {
    const p=join("Leader"+i)
    leaders.push(p)
    for (let j=0;j<2;j++) join("Mate"+j).sendOp("join",{code:p.team.key})
    readyTeam(p)
    p.sendOp("queue")
  }
  const m=leaders[0].match
  assert.equal(m.alive,30)
  assert.equal(m.teams.length,10)
  assert.equal(new Set(m.roster.map(q=>q.spawn)).size,30)
  assert.equal(leaders[10].lastOp().queued,true)
  lobby.tick(16000)
  assert.equal(m.rule.radius,850)
  for (const leader of leaders.slice(0,9)) {
    assert.equal(m.over,false)
    for (const q of leader.team.members) q.sendOp("back",{},17000)
  }
  assert.equal(m.over,true)
  assert.equal(leaders[9].lastOp().winner,9)
  assert.equal(leaders[9].lastOp().alive,3)
})

test("room discovery, password gate, seat claims, host and capacity",()=>{
  const {lobby,join}=setup()
  const a=join("A"), b=join("B"), c=join("C")
  const proof={private:true}
  lobby.receive(a,{op:"create"},1000,proof)
  const code=a.lastOp().room
  b.sendOp("rooms")
  assert.deepEqual(b.lastOp().rooms,[{code,host:a.name,count:1,max:30,locked:true}])
  b.sendOp("enter",{code})
  assert.equal(b.lastOp().op,"error")
  b.sendOp("join",{code:a.team.key})
  assert.equal(b.lastOp().op,"error")
  lobby.receive(b,{op:"enter",code},1000,proof)
  b.sendOp("seat",{index:1})
  a.sendOp("start")
  assert.equal(a.lastOp().op,"error")
  b.sendOp("seat",{index:29})
  a.sendOp("seat",{index:29})
  assert.equal(a.lastOp().op,"error")
  for (let i=0;i<28;i++) lobby.receive(join("Solo"+i),{op:"enter",code},1000,proof)
  assert.equal(a.lastOp().slots.filter(Boolean).length,30)
  lobby.receive(c,{op:"enter",code},1000,proof)
  assert.equal(c.lastOp().op,"error")
  a.sendOp("start")
  assert.equal(a.match.alive,30)
  assert.equal(b.side,9)
  assert.equal(lobby.rooms.size,0)
  assert.equal(a.match.custom,true)
  assert.equal(b.team.members.length,1)
})

test("account XP and wins granted only for normal matches",()=>{
  for (const custom of [false,true]) {
    const {lobby,join}=setup()
    let calls=0
    lobby.accounts={profile:()=>({}),award:(_id,_score,won)=>{calls++;return won?30:0}}
    const a=join("a"),b=join("b")
    a.account="A"
    if (custom) {
      a.sendOp("create")
      b.sendOp("enter",{code:a.lastOp().room})
      a.sendOp("start")
    } else {
      a.sendOp("queue")
      b.sendOp("queue")
    }
    lobby.tick(16000)
    b.sendOp("back",{},18000)
    assert.equal(calls,custom?0:1)
    assert.equal(a.lastOp().xp,custom?0:30)
  }
})

test("full-map opening and continuous nested contractions at every player count",()=>{
  const centers=new Set()
  for(let n=2;n<=30;n++) {
    const rule=schedule(n,n*2193)
    assert.deepEqual(rule,schedule(n,n*2193))
    assert.ok(rule.radius>=Math.hypot(600,600))
    assert.ok(rule.wait>=65 && rule.wait<=95)
    centers.add(rule.centers[1].join(","))
    const cycle=rule.move+rule.rest
    assert.equal(circle(rule,rule.wait-1).radius,850)
    for(let i=0;i<rule.edges.length-1;i++){
      const t=rule.wait+i*cycle
      const a=circle(rule,t),mid=circle(rule,t+rule.move/2),b=circle(rule,t+rule.move)
      assert.equal(a.phase,i)
      assert.deepEqual(a.center,rule.centers[i])
      assert.deepEqual(b.center,a.next)
      assert.equal(b.radius,a.nextRadius)
      assert.equal(mid.radius,(a.radius+b.radius)/2)
      assert.deepEqual(mid.center,a.center.map((v,j)=>(v+b.center[j])/2))
      assert.ok(Math.max(...b.center.map(Math.abs))+b.radius<=600)
      assert.ok(Math.hypot(...a.center.map((v,j)=>v-b.center[j]))+b.radius<=a.radius)
      assert.ok(b.radius<a.radius)
    }
    assert.equal(circle(rule,10000).radius,0)
  }
  assert.ok(centers.size>20)
})

test("chat is limited to current room members and does not enter room snapshots",()=>{
  const {join}=setup()
  const host=join("Host"),mate=join("Mate"),other=join("Guest"),outside=join("Other")
  mate.sendOp("join",{code:host.team.key})
  host.sendOp("create")
  const code=host.team.room.key
  outside.sendOp("create")
  mate.sendOp("chat",{name:"Fake",text:"  Chào\nđội!  "})
  assert.deepEqual(host.lastOp(),{op:"chat",room:code,id:mate.id,name:mate.name,text:"Chào đội!"})
  assert.equal(outside.lastOp().op,"lobby")
  mate.sendOp("chat",{text:"again"})
  assert.equal(mate.lastOp().op,"error")
  other.sendOp("enter",{code})
  assert.ok(!JSON.stringify(other.log).includes("Chào"))
  other.sendOp("chat",{text:"x".repeat(161)})
  assert.equal(host.lastOp().op,"lobby")
  other.sendOp("cancel")
  other.sendOp("chat",{text:"outside"})
  assert.equal(host.lastOp().op,"lobby")
})

function squads() {
  const {lobby,join}=setup()
  const [a,b,c,d]=["a","b","c","d"].map(join)
  a.sendOp("create")
  for (const [index,q] of [b,c,d].entries()) {
    q.sendOp("enter",{code:a.team.room.key})
    if (q!==d) q.sendOp("seat",{index:index+1})
  }
  a.sendOp("start")
  for (const p of [a,b,c,d]) land(p)
  lobby.hurt(b,d,100,false,"melee",27000)
  return {a,b,c,d,lobby,m:a.match}
}

test("custom seats determine rescue, no loot, attack or early revive while down",()=>{
  const {a,b,c,d,m}=squads()
  assert.equal(m.alive,4)
  assert.equal(b.lastOp().op,"down")
  assert.equal(d.score.kills,0)
  b.sendOp("shot",{weapon:"melee",to:pose.pos,seq:1})
  b.sendOp("claim",{key:"loot_1"})
  assert.equal(b.shots.size+m.pending.size,0)
  d.sendOp("rescue",{target:b.id})
  assert.ok(!d.rescue)
  a.sendOp("rescue",{target:b.id})
  c.sendOp("rescue",{target:b.id})
  assert.equal(b.rescuer,a)
  for(let t=27500;t<33000;t+=500) a.sendOp("holdRescue",{target:b.id},t)
  assert.ok(b.down)
  a.sendOp("holdRescue",{target:b.id},33000)
  assert.equal(b.hp,30)
  assert.ok(!b.down && !a.rescue && !b.rescuer && !b.attackers.size)
  assert.equal(b.lastOp().op,"revived")
  assert.equal(m.alive,4)
})

test("revive blocked by distance and walls, interrupted on damage, motion or missing pulses",()=>{
  const {lobby,a,b,d}=squads()
  const saved=b.pos
  a.pos=[-68,14,9]
  b.pos=[-67,14,9]
  const start=()=>a.sendOp("rescue",{target:b.id})
  start()
  assert.ok(!a.rescue)
  b.pos=saved
  start()
  assert.ok(!a.rescue)
  a.pos=saved
  start()
  assert.ok(a.rescue)
  lobby.hurt(a,d,1,false,"gun0",27001)
  assert.ok(!a.rescue && !b.rescuer)
  start()
  a.sendOp("state",{...pose,pos:[-61.56,14,19.86]},27200)
  assert.ok(!a.rescue)
  start()
  lobby.tick(28100)
  assert.ok(!a.rescue)
  a.sendOp("holdRescue",{target:b.id},35000)
  assert.ok(b.down)
  start()
  a.sendOp("cancelRescue")
  assert.ok(!b.rescuer)
})

test("bleed out, finishing damage and team wipe count eliminations exactly once",()=>{
  for(const reason of ["bleed","finish","wipe"]){
    const {b,a,c,d,m,lobby}=squads()
    if(reason==="bleed") lobby.tick(72000)
    if(reason==="finish") lobby.hurt(b,d,120,false,"melee",29000)
    if(reason==="wipe"){
      lobby.hurt(a,d,100,false,"melee",29000)
      assert.ok(!m.over && a.down)
      lobby.hurt(c,d,100,false,"melee",30000)
      assert.ok(m.over)
      assert.equal(d.lastOp().winner,d.side)
      assert.equal(d.log.filter(q=>q.op==="end").length,1)
    }
    assert.equal(b.alive,false)
    assert.equal(d.score.kills,reason==="wipe"?3:1)
    assert.equal(m.alive,reason==="wipe"?1:3)
    assert.equal(d.log.filter(q=>q.op==="out"&&q.id===b.id).length,1)
  }
})

test("winning side recovers wounded teammates",()=>{
  const {a,b,d,m,lobby}=squads()
  lobby.hurt(d,a,100,false,"melee",29000)
  assert.ok(m.over && !b.down && b.alive)
  assert.equal(b.hp,30)
  assert.equal(b.lastOp().winner,a.side)
})

test("leaving while down cancels rescue, drops loot and preserves knock credit",()=>{
  const {a,b,d,m}=squads()
  a.sendOp("rescue",{target:b.id})
  assert.equal(b.rescuer,a)
  b.sendOp("back",{},28000)
  assert.ok(!a.rescue && !b.rescuer && !b.match)
  assert.equal(d.score.kills,1)
  assert.equal(d.log.filter(e=>e.op==="crate" && e.id===b.id).length,1)
  assert.equal(m.alive,3)
})

test("normal match wipe awards the winner once and excludes the player leaving",()=>{
  const {join,lobby}=setup()
  const awards=[]
  lobby.accounts={profile:()=>({}),award:(id,score,won)=>{awards.push([id,score.kills,won]);return 0}}
  const a=join("A"),b=join("B"),enemy=join("C")
  a.account="A"
  enemy.account="C"
  b.sendOp("join",{code:a.team.key})
  readyTeam(a)
  a.sendOp("queue")
  enemy.sendOp("queue")
  for (const p of [a,b,enemy]) land(p)
  lobby.hurt(b,enemy,100,false,"melee",27000)
  assert.ok(b.down)
  a.sendOp("back",{},28000)
  assert.deepEqual(awards,[["C",1,true]])
  assert.equal(enemy.lastOp().alive,1)
})
