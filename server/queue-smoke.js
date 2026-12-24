import build from "./build.json" with {type:"json"}
import assert from 'node:assert/strict'
import { once } from 'node:events'
const endpoint=process.argv[2] || 'wss://red-mesa-khe-gio.thanhdoi-it96.workers.dev/v4'
const sockets=Array.from({length:6},()=>new WebSocket(endpoint))
const timeout=AbortSignal.timeout(16000)
function wait(socket,op) {
  return once(socket,"message",{signal:timeout}).then(([event])=>{
    const message=JSON.parse(event.data)
    if (message.op==="error") throw Error(message.text)
    return message.op===op ? message : wait(socket,op)
  })
}
function request(socket,data,op="lobby") {
  const reply=wait(socket,op)
  socket.send(JSON.stringify(data))
  return reply
}
try {
  await Promise.all(sockets.map(s=>once(s,"open",{signal:timeout})))
  const teams=await Promise.all(sockets.map((s,i)=>request(s,{op:"hello",build,name:"Mesa"+i})))
  for (const i of [1,2,4,5]) {
    const key=teams[i<3?0:3].team
    assert.equal((await request(sockets[i],{op:"join",code:key})).team,key)
  }
  for (const s of sockets) await request(s,{op:"ready",ready:true})
  const starts=sockets.map(s=>wait(s,"start"))
  sockets[0].send('{"op":"queue"}')
  sockets[3].send('{"op":"queue"}')
  const matches=await Promise.all(starts)
  for (const m of matches) {
    assert.equal(m.seed,matches[0].seed)
    assert.deepEqual(m.roster.map(p=>p.side),[0,0,0,1,1,1])
    assert.ok(m.roster.every(p=>teams.some(t=>t.id===p.id)))
  }
  console.log("Six players matched in two squads")
  const end=wait(sockets[0],"end")
  for (const s of sockets.slice(3)) s.send('{"op":"quit"}')
  const result=await end
  assert.equal(result.winner,matches[0].roster.find(p=>p.id===teams[0].id).side)
  console.log("Elimination on disconnect OK")
} finally {
  for (const socket of sockets) {
    if (socket.readyState===1) socket.send('{"op":"quit"}')
    socket.close()
  }
}
