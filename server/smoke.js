import assert from 'node:assert/strict'
import { setTimeout as sleep } from 'node:timers/promises'
const endpoint=process.argv[2] || 'wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v2'
const clients=[]
async function connect(name) {
  const socket=new WebSocket(endpoint)
  clients.push(socket)
  const packets=[]
  let problem
  socket.onmessage=e=>packets.push(JSON.parse(e.data))
  socket.onerror=e=>{problem=e.error || Error("socket error")}
  const send=(op,data={})=>socket.send(JSON.stringify({op,...data}))
  socket.onopen=()=>send("hello",{name})
  const wait=async op=>{
    for(let i=0;i<500;i++){
      if (problem) throw problem
      if (packets.length) {
        const d=packets.shift()
        if(d.op===op) return d
        if(d.op==="error") throw Error(d.text)
      }
      await sleep(40)
    }
    throw Error("Timed out waiting for "+op)
  }
  return {send,wait,...await wait("lobby")}
}
try {
  const [a,b,c]=await Promise.all(["Mesa A","Mesa B","Mesa C"].map(connect))
  c.send("join",{code:a.team})
  assert.equal((await a.wait("lobby")).members.length,2)
  a.send("create")
  const code=(await a.wait("lobby")).room
  b.send("enter",{code})
  assert.equal((await a.wait("lobby")).rivals.length,1)
  a.send("start")
  const starts=await Promise.all([a,b,c].map(p=>p.wait("start")))
  assert.equal(new Set(starts.map(p=>p.seed)).size,1)
  console.log("Party, private room and three clients in sync")
  a.send("mark",{at:[-45,10]})
  assert.deepEqual((await c.wait("mark")).at,[-45,10])
  const t=Date.now()
  const pose={pos:[1,2,3],pose:[0,0,0,0,0,100],weapon:"gun0"}
  const updates=setInterval(()=>a.send("state",pose),150)
  try { await a.wait("flight") } finally { clearInterval(updates) }
  assert.ok(Date.now()-t>13500)
  for(const p of [a,b,c]) p.send("jump")
  for (let i=0;i<3;i++) await a.wait("jump")
  await sleep(3300)
  for(const p of [a,b]) p.send("state",{landed:true,pos:[1,2,3],pose:[0,0,0,0,0,100],weapon:"gun0"})
  await Promise.all([a.wait("state"),b.wait("state")])
  a.send("claim",{key:"loot_1"})
  assert.ok((await a.wait("claim")).ok)
  a.send("commit",{key:"loot_1",ok:true})
  assert.equal((await b.wait("taken")).key,"loot_1")
  a.send("shot",{weapon:"gun0",seq:1,to:[3,2,1]})
  a.send("hit",{target:b.id,zone:1,seq:1})
  assert.equal((await b.wait("hurt")).amount,41)
  b.send("dead",{items:[["helm",12],["ammo0",34]]})
  const crate=await a.wait("crate")
  assert.equal(crate.items[0].hp,12)
  assert.equal((await c.wait("end")).winner,0)
  console.log("Loot, hit and victory OK")
} finally {
  clients.forEach(s=>s.close())
}
