import test from "node:test"
import assert from "node:assert/strict"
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
    p.sendOp("hello",{name})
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
  a.sendOp("create")
  b.sendOp("enter",{code:a.lastOp().room})
  for(const p of [a,b]) for(let i=0;i<2;i++) join("mate").sendOp("join",{code:p.team.key})
  outsider.sendOp("queue")
  b.sendOp("start")
  assert.equal(b.lastOp().op,"error")
  a.sendOp("start")
  assert.equal(a.lastOp().roster.length,6)
  assert.equal(a.lastOp().seed,b.lastOp().seed)
  assert.equal(outsider.lastOp().queued,true)
  for(const p of [...a.match.players]) if (p.side===1) lobby.disconnect(p)
  assert.deepEqual(a.lastOp(),{op:"end",winner:0})
  assert.equal(lobby.rooms.size,0)
})

test("matchmaking, single loot owner, friendly fire, hit limits and end",()=>{
  const {join}=setup()
  const a=join("a"), b=join("b"), c=join("c")
  c.sendOp("join",{code:a.team.key})
  a.sendOp("queue")
  b.sendOp("queue")
  assert.equal(c.lastOp().op,"start")
  for (const p of [a,b,c]) land(p)
  const key="loot_1"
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
  for (const p of [a,b,c]) p.sendOp("state",{pos:[0,1,0],pose:[0,0,0,0,0,100],weapon:"gun0",armor:{head:"helm",body:"invalid"}})
  assert.deepEqual(a.lastOp().armor,{head:"helm"})
  a.sendOp("shot",{seq:1,weapon:"gun0",to:[0,1,10]})
  a.sendOp("hit",{seq:1,target:c.id,zone:0})
  assert.equal(c.lastOp().op,"shot")
  a.sendOp("hit",{seq:1,target:b.id,zone:1,amount:999})
  assert.equal(b.lastOp().amount,41)
  a.sendOp("hit",{seq:1,target:b.id,zone:0})
  assert.equal(b.lastOp().amount,41)
  b.sendOp("dead")
  assert.equal(a.lastOp().winner,0)
})

const pose={pos:[-48,14,0],pose:[0,0,0,0,0,100],weapon:"gun0"}
function land(p) {
  p.sendOp("jump",{},16000)
  p.sendOp("state",{...pose, landed:true},20300)
  p.now=21000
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
  assert.deepEqual(c.lastOp().at,[-78,25])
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
  const {join}=setup()
  const a=join("a"), b=join("b"), c=join("c")
  c.sendOp("join",{code:a.team.key})
  a.sendOp("queue")
  b.sendOp("queue")
  for (const p of [a,b,c]) land(p)
  const items=[["heavy",7],["titan",36],["ammo5",31],["gun0",38,1,["dot","large"]],["vest",0],["bad",5]]
  b.sendOp("dead",{items,pos:pose.pos})
  const crate=c.log.find(d=>d.op==="crate")
  assert.equal(crate.items.length,4)
  assert.equal(crate.items[0].hp,7)
  assert.equal(crate.items[1].hp,36)
  assert.equal(crate.items[2].count,31)
  assert.equal(crate.items[3].ammo,38)
  assert.deepEqual(crate.items[3].mounts,{optic:"dot",mag:"large"})
  assert.equal(b.log.some(d=>d.op==="crate"),false)
  const key=crate.items[0].key
  a.sendOp("state",{...pose,pos:[0,0,0]})
  a.sendOp("claim",{key})
  assert.equal(a.lastOp().ok,false)
  c.sendOp("claim",{key})
  assert.equal(c.lastOp().ok,true)
  a.sendOp("state",pose,21100)
  a.sendOp("claim",{key},21101)
  assert.equal(a.lastOp().ok,false)
  c.sendOp("commit",{key,ok:true},21200)
  assert.equal(a.lastOp().op,"taken")
  a.sendOp("claim",{key},21300)
  assert.equal(a.lastOp().ok,false)
})
