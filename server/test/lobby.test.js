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

test("party capacity, leadership transfer and cancel",()=>{
  const {join,lobby}=setup()
  const a=join("Nam"), b=join("Bao"), c=join("Hue"), d=join("Kim")
  for(const p of [b,c,d]) p.sendOp("join",{code:a.team.key})
  assert.equal(d.lastOp().op,"error")
  assert.equal(a.team.members.length,3)
  b.sendOp("queue")
  assert.equal(b.lastOp().op,"error")
  a.sendOp("queue")
  lobby.disconnect(a)
  assert.equal(b.lastOp().leader,true)
  assert.equal(lobby.queue.size,0)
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
  lobby.tick(600000)
  lobby.tick(601000)
  assert.equal(b.hp,90)
})


test("regular warmup fills 10 teams of 3, keeps team 11 in queue and ends on last side",()=>{
  const {lobby,join}=setup()
  const leaders=[]
  for (let i=0;i<11;i++) {
    const p=join("Leader"+i)
    leaders.push(p)
    for (let j=0;j<2;j++) join("Mate"+j).sendOp("join",{code:p.team.key})
    p.sendOp("queue")
  }
  const m=leaders[0].match
  assert.equal(m.alive,30)
  assert.equal(m.teams.length,10)
  assert.equal(new Set(m.roster.map(q=>q.spawn)).size,30)
  assert.equal(leaders[10].lastOp().queued,true)
  lobby.tick(16000)
  assert.equal(m.rule.radius,580)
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

test("opening has time to land, circle contracts without gaps at every player count",()=>{
  let prev=0
  for (let n=2;n<=30;n++) {
    const rule=schedule(n)
    assert.ok(rule.radius>prev && rule.radius<=600)
    assert.ok(rule.wait>=rule.flight+50)
    assert.equal(circle(rule,rule.wait).radius,rule.radius)
    prev=rule.radius
    let last=prev
    for (let t=0;t<=600;t++) {
      const {radius}=circle(rule,t)
      assert.ok(radius<=last && radius>=0)
      last=radius
    }
    assert.equal(last,0)
  }
})
