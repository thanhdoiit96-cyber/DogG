import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'
import build from './build.json' with {type:"json"}
import layout from "./layout.json" with {type:"json"}
const endpoint=process.argv[2] || 'wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v4'
const clients=[]
async function connect(name,previous=null,version=build) {
  const socket=new WebSocket(endpoint)
  clients.push(socket)
  const packets=[]
  let problem
  const client={socket,after:previous?.after||0,token:previous?.token}
  socket.onmessage=e=>{
    const msg=JSON.parse(e.data)
    if (msg.event) client.after=msg.event
    if (msg.token) client.token=msg.token
    packets.push(msg)
  }
  socket.onerror=e=>{problem=e.error || Error("socket error")}
  client.send=(op,data={})=>socket.send(JSON.stringify({op,...data}))
  socket.onopen=()=>previous ? client.send("resume",{token:previous.token,after:previous.after,build}):
    client.send("hello",{name,build:version})
  client.wait=async op=>{
    for(let i=0;i<550;i++){
      if (problem) throw problem
      while (packets.length) {
        const d=packets.shift()
        if(d.op===op) return d
        if(["error","expired"].includes(d.op)) throw Error(d.text||d.op)
      }
      await sleep(40)
    }
    throw Error(name+" timed out waiting for "+op)
  }
  const response=await client.wait(previous?"resumed":version===build?"lobby":"upgrade")
  return Object.assign(client,response)
}
try {
  const old=await connect("Old",null,build-1)
  assert.equal(old.build,build)
  old.socket.close()
  const [a,b,c]=await Promise.all(["Mesa A","Mesa B","Mesa C"].map(n=>connect(n)))
  c.send("join",{code:a.team})
  assert.equal((await a.wait("lobby")).members.length,2)
  const password=crypto.randomUUID().slice(0,12)
  a.send("create",{password})
  const code=(await a.wait("lobby")).room
  b.send("rooms")
  const listing=(await b.wait("rooms")).rooms.find(r=>r.code===code)
  assert.equal(listing.count,2)
  assert.equal(listing.locked,true)
  b.send("enter",{code,password})
  assert.equal((await a.wait("lobby")).slots.filter(Boolean).length,3)
  b.send("seat",{index:7})
  assert.equal((await a.wait("lobby")).slots[7].id,b.id)
  c.send("chat",{text:"Chọn đội nào?"})
  const message=await b.wait("chat")
  assert.equal(message.text,"Chọn đội nào?")
  assert.equal(message.id,c.id)
  assert.equal(message.event,undefined)
  a.send("start")
  const starts=await Promise.all([a,b,c].map(p=>p.wait("start")))
  assert.equal(new Set(starts.map(p=>p.seed)).size,1)
  console.log("Release gate, party and custom match OK")
  a.send("mark",{at:[-45,10]})
  assert.deepEqual((await c.wait("mark")).at,[-45,10])
  const t=Date.now()
  const pose={pos:layout.points[0],pose:[0,0,0,0,0,100],weapon:"melee"}
  const ping=setInterval(()=>{for (const s of clients) if (s.readyState===1) s.send('{"op":"ping"}')},4000)
  try {
    await a.wait("flight")
    assert.ok(Date.now()-t>12500)
    c.socket.close()
    await sleep(4900)
    for(const p of [a,b]) p.send("jump")
    for (let i=0;i<2;i++) await a.wait("jump")
    const mate=await connect("Resume",c)
    assert.equal(mate.phase,"plane")
    mate.send("jump")
    await sleep(4400)
    for(const p of [a,b,mate]) p.send("state",{landed:true,...pose})
    await Promise.all([a.wait("state"),b.wait("state")])
    await mate.wait("state")
    b.send("shot",{weapon:"melee",seq:1,to:pose.pos})
    b.send("hit",{target:c.id,zone:1,seq:1})
    assert.equal((await a.wait("down")).id,c.id)
    a.send("rescue",{target:c.id})
    const rescue=await mate.wait("rescue")
    assert.equal(rescue.ms,6000)
    for(let i=0;i<21;i++){
      await sleep(300)
      a.send("holdRescue",{target:c.id})
    }
    assert.equal((await mate.wait("revived")).hp,30)
    console.log("Room-only chat, knock and rescue OK")
    a.send("claim",{key:"loot_1"})
    assert.ok((await a.wait("claim")).ok)
    a.send("commit",{key:"loot_1",ok:true})
    assert.equal((await b.wait("taken")).key,"loot_1")
    a.send("shot",{weapon:"gun0",seq:1,to:pose.pos})
    a.send("hit",{target:b.id,zone:1,seq:1})
    assert.equal((await b.wait("hurt")).amount,41)
    mate.send("shot",{weapon:"melee",seq:1,to:pose.pos})
    mate.send("hit",{target:b.id,zone:1,seq:1})
    assert.ok((await a.wait("crate")).items.length)
    const end=await a.wait("end")
    assert.equal(end.winner,0)
    assert.equal(end.alive,2)
    assert.equal(end.xp,0)
    assert.equal(end.scores.find(p=>p.id===a.id).assists,1)
    assert.equal(end.scores.find(p=>p.id===c.id).kills,1)
    a.send("back")
    assert.ok((await a.wait("lobby")).busy)
    mate.send("back")
    const lobby=await a.wait("lobby")
    assert.equal(lobby.team,a.team)
    assert.equal(lobby.members.length,2)
    assert.equal(lobby.busy,false)
    console.log("Resume, loot, damage, kill, assist and team retention OK")
  } finally { clearInterval(ping) }
} finally {
  for (const socket of clients) {
    if (socket.readyState===1) socket.send('{"op":"quit"}')
    socket.close()
  }
}
