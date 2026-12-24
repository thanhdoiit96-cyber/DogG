import test from "node:test"
import assert from "node:assert/strict"
import build from "../build.json" with {type:"json"}
import {Lobby} from "../lobby.js"
import {Accounts} from "../accounts.js"

function setup(db=new Map()) {
  const accounts=new Accounts({
    get:key=>structuredClone(db.get(key)),
    put:(key,data)=>db.set(key,structuredClone(data))
  })
  const lobby=new Lobby(accounts)
  function login(name,guest=false) {
    const packets=[]
    const p=lobby.connect(d=>packets.push(structuredClone(d)))
    if (!guest) {
      p.account="account:"+name.toLowerCase()
      if (!db.has(p.account)) db.set(p.account,{name,xp:0,wins:0,matches:0,hash:"private"})
    }
    p.op=(op,data={},now=10)=>lobby.receive(p,{op,...data},now)
    p.last=op=>packets.findLast(packet=>!op || packet.op===op)
    p.social=()=>p.last("social")
    p.op("hello",{name,build})
    return p
  }
  return {db,lobby,login}
}

test("requests persist offline, only recipient can accept, decline/cancel/remove affect both accounts",()=>{
  const {db,lobby,login}=setup()
  const a=login("Alice"), b=login("Bao"), guest=login("Alice",true)
  guest.op("friend",{action:"request",name:"Bao"})
  assert.equal(guest.last().op,"error")
  for (const name of ["Alice","Unknown","!"]) {
    a.op("friend",{action:"request",name})
    assert.equal(a.last().op,"error")
  }
  lobby.disconnect(b)
  a.op("friend",{action:"request",name:"bAO"})
  assert.deepEqual(a.social().sent,["Bao"])
  for (const action of ["accept","request"]) {
    a.op("friend",{action,name:"Bao"})
    assert.equal(a.last().op,"error")
  }
  const next=setup(db)
  const b2=next.login("Bao"), a2=next.login("Alice")
  assert.deepEqual(b2.social().incoming,["Alice"])
  b2.op("friend",{action:"decline",name:"Alice"})
  assert.deepEqual(a2.social().sent,[])
  b2.op("friend",{action:"request",name:"Alice"})
  b2.op("friend",{action:"cancel",name:"Alice"})
  assert.deepEqual(a2.social().incoming,[])
  a2.op("friend",{action:"request",name:"Bao"})
  b2.op("friend",{action:"accept",name:"Alice"})
  assert.equal(a2.social().friends[0].name,"Bao")
  assert.equal(b2.social().friends[0].name,"Alice")
  assert.ok(!JSON.stringify(a2.social()).includes("private"))
  assert.equal(setup(db).login("Bao").social().friends[0].status,"offline")
  a2.op("friend",{action:"remove",name:"Bao"})
  assert.deepEqual(a2.social().friends,[])
  assert.deepEqual(b2.social().friends,[])
})

test("presence tracks disconnect, resume, match and return; no visibility for unrelated players",()=>{
  const {lobby,login}=setup()
  const a=login("Alice"), b=login("Bao"), c=login("Chi")
  a.op("friend",{name:"Bao",action:"request"})
  b.op("friend",{name:"Alice",action:"accept"})
  const status=()=>a.social().friends[0].status
  assert.equal(status(),"online")
  lobby.connection(b,false)
  assert.equal(status(),"offline")
  lobby.connection(b,true)
  b.op("queue")
  assert.ok(!a.social().friends[0].invitable)
  c.op("queue")
  assert.equal(status(),"in_game")
  assert.deepEqual(c.social().friends,[])
  b.op("back")
  assert.equal(status(),"online")
  lobby.disconnect(b)
  assert.equal(status(),"offline")
})

test("team invitations are private, expiring, limited to a free seat and cannot be replayed",()=>{
  const {login,lobby}=setup()
  const a=login("Alice"), b=login("Bao"), c=login("Chi"), d=login("Dai")
  const first=a.team.key
  a.op("createTeam")
  assert.notEqual(a.team.key,first)
  a.op("invite",{name:"Bao"})
  const id=b.social().invites[0].id
  c.op("inviteReply",{id,accept:true})
  assert.notEqual(c.team,a.team)
  b.op("inviteReply",{id,accept:false})
  assert.equal(a.last().op,"notice")
  b.op("inviteReply",{id,accept:true})
  assert.notEqual(b.team,a.team)
  a.op("invite",{name:"Bao"})
  lobby.tick(60011)
  assert.equal(b.social().invites.length,0)
  a.op("invite",{name:"Bao"})
  b.op("inviteReply",{id:b.social().invites[0].id,accept:true})
  assert.equal(b.team,a.team)
  b.op("invite",{name:"Chi"})
  assert.equal(b.last().op,"error")
  a.op("invite",{name:"Chi"})
  a.op("invite",{name:"Dai"})
  const stale=d.social().invites[0].id
  c.op("inviteReply",{id:c.social().invites[0].id,accept:true})
  assert.equal(d.social().invites.length,0)
  d.op("inviteReply",{id:stale,accept:true})
  assert.equal(a.team.members.length,3)
  assert.notEqual(d.team,a.team)
})

test("only leader queues after unanimous readiness, changes reset it, custom room ownership transfers",()=>{
  const {login,lobby}=setup()
  const a=login("Alice"), b=login("Bao"), c=login("Chi")
  b.op("join",{code:a.team.key})
  a.op("ready",{ready:true})
  a.op("queue")
  assert.equal(lobby.queue.size,0)
  b.op("ready",{ready:true})
  b.op("queue")
  assert.equal(lobby.queue.size,0)
  b.op("ready",{ready:false})
  a.op("queue")
  assert.equal(lobby.queue.size,0)
  b.op("ready",{ready:true})
  a.op("queue")
  assert.equal(lobby.queue.size,1)
  lobby.connection(b,false)
  assert.equal(lobby.queue.size,0)
  lobby.connection(b,true)
  a.op("invite",{name:"Chi"})
  b.op("promote",{id:b.id})
  assert.equal(b.last().op,"error")
  a.op("promote",{id:b.id})
  assert.equal(c.social().invites.length,0)
  assert.ok(b.last("lobby").leader && !b.last("lobby").allReady)
  b.op("create")
  c.op("enter",{code:b.team.room.key})
  b.op("transfer",{id:a.id})
  assert.ok(a.last("lobby").host && !b.last("lobby").host)
  a.op("transfer",{id:b.id})
  b.op("transfer",{id:c.id})
  assert.ok(c.last("lobby").host && !b.last("lobby").host)
  b.op("start")
  assert.equal(b.last().op,"error")
  c.op("cancel")
  b.op("leave")
  assert.ok(a.last("lobby").leader && b.team!==a.team)
})
