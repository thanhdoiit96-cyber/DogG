import assert from "node:assert/strict"
import {once} from "node:events"
import {setTimeout as sleep} from "node:timers/promises"
import build from "./build.json" with {type:"json"}

// Isolated local Worker only. No test accounts are created on production.
const endpoint="ws://127.0.0.1:8787/v4"
const clients=[]
const name="Test"+crypto.randomUUID().slice(0,8)
const password=crypto.randomUUID()
async function connect(mode,name,password) {
  const socket=new WebSocket(endpoint)
  clients.push(socket)
  await once(socket,"open",{signal:AbortSignal.timeout(4000)})
  const queue=[]
  socket.onmessage=e=>queue.push(JSON.parse(e.data))
  const send=(op,data={})=>socket.send(JSON.stringify({op,...data}))
  const wait=async op=>{
    for (let i=0;i<2500;i++) {
      while(queue.length) {
        const d=queue.shift()
        if (d.op===op) return d
        if (["denied","error"].includes(d.op)) throw Error(d.text)
      }
      await sleep(10)
    }
    throw Error("timeout waiting for "+op)
  }
  send("hello",{mode,name,password,build})
  return {send,wait}
}

try {
  const a=await connect("register",name,password)
  const first=await a.wait("lobby")
  assert.equal(first.profile.name,name)
  assert.equal(first.profile.xp,0)
  a.send("quit")
  await sleep(100)
  const duplicate=await connect("register",name.toLowerCase(),password)
  assert.ok((await duplicate.wait("denied")).text.includes("sử dụng"))
  const bad=await connect("login",name,password+"!")
  assert.ok((await bad.wait("denied")).text.includes("Sai"))
  const host=await connect("login",name.toLowerCase(),password)
  assert.deepEqual((await host.wait("lobby")).profile,first.profile)
  console.log("Account persistence, case-insensitive uniqueness, wrong password and login OK")
  const friendName="Pal"+crypto.randomUUID().slice(0,8)
  const pal=await connect("register",friendName,password)
  await pal.wait("social")
  host.send("friend",{name:friendName,action:"request"})
  assert.deepEqual((await pal.wait("social")).incoming,[name])
  pal.send("friend",{name,action:"accept"})
  async function presence(status) {
    const view=await pal.wait("social")
    assert.equal(view.friends[0].name,name)
    assert.equal(view.friends[0].status,status)
  }
  await presence("online")
  const key=crypto.randomUUID().slice(0,14)
  host.send("create",{password:key})
  const code=(await host.wait("lobby")).room
  await presence("online") // No longer available for a party invite.
  const party=await Promise.all(Array.from({length:30},(_,i)=>connect("guest","Guest"+i,"")))
  for (const p of party) await p.wait("lobby")
  party[0].send("enter",{code,password:"wrong"})
  assert.ok((await party[0].wait("error")).text.includes("Mật khẩu"))
  for (const p of party.slice(0,29)) p.send("enter",{code,password:key})
  let room
  for (let i=0;i<29;i++) room=await host.wait("lobby")
  assert.equal(room.slots.filter(Boolean).length,30)
  party[29].send("rooms")
  assert.equal((await party[29].wait("rooms")).rooms.find(r=>r.code===code).count,30)
  party[29].send("enter",{code,password:key})
  assert.ok((await party[29].wait("error")).text.includes("chỗ"))
  host.send("start")
  const packets=await Promise.all([host,...party.slice(0,29)].map(p=>p.wait("start")))
  await presence("in_game")
  for (const d of packets) {
    assert.equal(d.alive,30)
    assert.equal(d.rule.radius,850)
    assert.equal(new Set(d.roster.map(r=>r.side)).size,10)
    assert.equal(d.custom,true)
  }
  console.log("Protected room: wrong password rejected, 30/30 occupied, 31st refused, 10 teams playing")
  const timer=setInterval(()=>{for (const s of clients) if(s.readyState===1) s.send('{"op":"ping","build":'+build+'}')},4000)
  try {
    await host.wait("flight")
    for (const p of party.slice(0,29)) p.send("quit")
    assert.equal((await host.wait("end")).xp,0)
    host.send("back")
    assert.deepEqual((await host.wait("lobby")).profile,first.profile)
    await presence("online")
    const rival=party.at(-1)
    host.send("queue")
    await presence("online")
    rival.send("queue")
    assert.equal((await host.wait("start")).custom,false)
    await presence("in_game")
    await host.wait("flight")
    rival.send("back")
    assert.equal((await host.wait("end")).xp,30)
    host.send("back")
    const profile=(await host.wait("lobby")).profile
    assert.equal(profile.matches,1)
    assert.equal(profile.wins,1)
    assert.equal(profile.xp,30)
    await presence("online")
    host.send("quit")
    await presence("offline")
    await sleep(200)
    const relog=await connect("login",name,password)
    assert.deepEqual((await relog.wait("lobby")).profile,profile)
    assert.equal((await relog.wait("social")).friends[0].name,friendName)
    await presence("online")
    console.log("Friendship persisted, lobby, in-game, offline and relogin presence OK")
    console.log("No custom rewards, normal XP, win count and account persistence after relogin OK")
  } finally { clearInterval(timer) }
} finally {
  for (const s of clients) {
    if(s.readyState===1) s.send('{"op":"quit"}')
    s.close()
  }
}
