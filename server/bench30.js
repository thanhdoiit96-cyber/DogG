// Run npm test first to refresh catalogs. Requires BENCH_ENGINE=path/to/Godot.
// Default: local Wrangler on port 8787. --live explicitly selects the game Worker.
// One locked room, normal client rates, no accounts or matchmaking.
import {spawn} from "node:child_process"
import {mkdirSync,readFileSync,writeFileSync} from "node:fs"
import {resolve} from "node:path"
import {setTimeout as sleep} from "node:timers/promises"
import build from "./build.json" with {type:"json"}
import layout from "./layout.json" with {type:"json"}
import guns from "./guns.json" with {type:"json"}

const live=process.argv.includes("--live")
const root=resolve(import.meta.dirname,"..")
const folder=resolve(root,"build/bench30",live?"live":"local")
const addr=live?readFileSync(resolve(root,"online.gd"),"utf8").match(/const ENDPOINT="(wss:[^"]+)"/)[1]:"ws://127.0.0.1:8787/v4"
const password=crypto.randomUUID().slice(0,14)
const clients=[],now=()=>performance.now()
const rounded=x=>Math.round(x*1000)/1000
const metrics={build,live,date:new Date().toISOString(),disconnects:0,corrections:0,shots:0,swings:0,claims:0}
let start=0,stop=0,closing=false,failure,viewer,exitCode
const rtts=[],intervals=[],viewerIntervals=[],active=new Set()
let rx=0,tx=0,received=0,sent=0
async function waitFor(label,test,seconds=20) {
  const deadline=now()+seconds*1000
  while(!test()){
    if(failure) throw failure
    if(now()>deadline) throw Error("Timeout: "+label)
    await sleep(40)
  }
  console.log(label)
}

class Client {
  constructor(i) {
    clients.push(this)
    this.i=i
    this.ws=new WebSocket(addr)
    this.weapon="melee"
    this.pings=[]
    this.seq=0
    this.last=new Map()
    this.ground=new Set()
    this.ws.onopen=()=>this.send({op:"hello",name:i?"Mesa "+String(i+1).padStart(2,"0"):"Mesa Test",mode:"guest",build})
    this.ws.onmessage=({data})=>{
      if(start&&!stop) rx+=Buffer.byteLength(data)
      this.receive(JSON.parse(data))
    }
    this.ws.onerror=()=>{if(!closing) failure=Error("WebSocket error #"+i)}
    this.ws.onclose=()=>{
      if(!closing){metrics.disconnects++;failure=Error("Disconnect #"+i)}
    }
    this.ping=setInterval(()=>{
      if(this.lobby){this.pings.push(now());this.send({op:"ping"})}
    },3000)
  }
  send(d){
    if(this.ws.readyState!==1) return
    const json=JSON.stringify(d)
    if(start&&!stop) tx+=Buffer.byteLength(json)
    this.ws.send(json)
  }
  receive(d){
    const t=now()
    if(["error","denied","upgrade"].includes(d.op)) failure=Error(d.op+" "+(d.text||d.build))
    if(d.op==="lobby") this.lobby=d
    if(d.op==="pong"){
      const at=this.pings.shift()
      if(start&&!stop&&at>=start) rtts.push(t-at)
    }
    if(d.op==="start"){
      if(!d.custom||d.alive!==30||new Set(d.roster.map(q=>q.side)).size!==10) failure=Error("Unexpected roster")
      this.game=d
      this.spawn=d.roster.find(q=>q.id===d.id).spawn
      this.timer=setInterval(()=>this.move(),105)
    }
    if(d.op==="flight") this.flight=t-1000*d.elapsed
    if(d.op==="jump"&&d.id===this.game.id){
      this.jumped=t
      const {from,to}=this.game.rule
      this.exit=from+(to-from)*d.progress-3
    }
    if(d.op==="correct") metrics.corrections++
    if(d.op==="state"){
      if(d.phase==="ground") this.ground.add(d.id)
      if(start&&!stop){
        received++
        active.add(d.id)
        const last=this.last.get(d.id)
        if(last>=start) (d.id===viewer?viewerIntervals:intervals).push(t-last)
        this.last.set(d.id,t)
      }
    }
    if(d.op==="claim"&&d.ok){
      this.send({op:"commit",key:d.key,ok:true})
      this.weapon=this.game.plan[this.i*5]
      metrics.claims++
    }
    if(d.op==="shot"&&this.i===(d.id===clients[0].lobby.id?1:0)){
      if(d.weapon==="melee") metrics.swings++
      else metrics.shots++
    }
    if(d.op==="out"&&!closing) failure=Error("Unexpected elimination "+d.weapon)
  }
  move(){
    const t=now(),i=this.i,s=this.spawn
    let pos=[-48+(s%3-1)*2,14,62+Math.floor(s/3)*3],landed=false
    const a=t/1000+i
    if(this.flight){
      const sec=(t-this.flight)/1000
      const {from,to}=this.game.rule
      pos=[from+(to-from)*sec/12,205,0]
      if(!this.requested&&sec>=5.1+i%9*.075){
        this.requested=true
        this.send({op:"jump"})
      }
    }
    if(this.jumped){
      const dt=(t-this.jumped)/1000
      const [x,y,z]=i<13?layout.points[i*5]:[-66+(i-13)%8*5,14,-5-Math.floor((i-13)/8)*10]
      const k=Math.min(1,dt/25)
      landed=k===1
      const r=Math.min(2.5,Math.max(0,dt-26)*2)
      pos=[this.exit+(x-this.exit)*k+r*Math.cos(a*1.5),202+(y-202)*k,z*k+r*Math.sin(a*1.5)]
    }
    this.send({op:"state",pos:pos.map(rounded),pose:[rounded(2*Math.sin(a)),0,0,0,0,100],landed,weapon:this.weapon})
    if(start&&!stop) sent++
    if(landed&&i<13&&!this.claimed){
      this.claimed=true
      this.send({op:"claim",key:"loot_"+(i*5+1)})
    }
    if(landed&&start&&!stop&&t-start>i*74&&t>(this.next||0)){
      const gun=guns[this.weapon]
      if(gun&&this.seq>=gun.capacity) return
      this.next=t+(gun?1450:2400)
      this.send({op:"shot",seq:++this.seq,weapon:this.weapon,to:[-48,20,-45],quiet:false})
    }
  }
  close(){
    clearInterval(this.timer)
    clearInterval(this.ping)
    this.send({op:"quit"})
    this.ws.close()
  }
}

function stats(values){
  if(!values.length) throw Error("Missing measurements")
  const v=values.sort((a,b)=>a-b)
  const at=q=>rounded(v[Math.ceil(v.length*q)-1])
  return {n:v.length,mean:rounded(v.reduce((a,b)=>a+b,0)/v.length),p50:at(.5),p95:at(.95),p99:at(.99),max:at(1)}
}
async function run(){
  if(!process.env.BENCH_ENGINE) throw Error("Set BENCH_ENGINE")
  mkdirSync(folder,{recursive:true})
  const host=new Client(0)
  await waitFor("Guest",()=>host.lobby)
  host.send({op:"create",password})
  await waitFor("Locked room",()=>host.lobby.locked)
  const code=host.lobby.room
  async function fill(n){
    while(clients.length<n){
      const p=new Client(clients.length)
      await waitFor("Guest "+p.i,()=>p.lobby)
      p.send({op:"enter",code,password})
      await sleep(140)
    }
    await waitFor("Seated "+n,()=>clients.every(q=>q.lobby.room===code))
  }
  await fill(7)
  const game=spawn(process.env.BENCH_ENGINE,["--position","6,6","--path",".","--script","tests/bench30.gd"],{
    cwd:root,windowsHide:true,stdio:"inherit",env:{...process.env,RED_MESA_LOCAL:live?"0":"1",
      APPDATA:resolve(root,".tools/bench-roaming"),LOCALAPPDATA:resolve(root,".tools/bench-local"),
      BENCH_ROOM:code,BENCH_PASS:password,BENCH_DIR:folder}})
  game.on("error",e=>{failure=e})
  game.on("exit",code=>{exitCode=code;if(code!==0||!closing) failure=Error("Godot exit "+code)})
  try {
    await waitFor("Godot clicked seat #30",()=>host.lobby.slots[29],35)
    viewer=host.lobby.slots[29].id
    await sleep(750)
    await fill(29)
    await waitFor("Full",()=>host.lobby.slots.every(Boolean))
    await sleep(1000)
    host.send({op:"start"})
    await waitFor("10 squads",()=>clients.every(q=>q.game))
    await waitFor("Airborne",()=>clients.every(q=>q.jumped),35)
    await waitFor("30 on ground",()=>clients.every(q=>q.ground.size===29),46)
    console.log("All clients confirmed peers")
    await sleep(2800)
    start=now()
    for(let i=1;i<=3;i++){
      await waitFor("Combat "+10*i+"s",()=>now()-start>=10000*i,12)
      if(rtts.length) console.log("Cumulative RTT (ms)",stats(rtts.slice()))
    }
    stop=now()
    const seconds=(stop-start)/1000
    Object.assign(metrics,{seconds,players:active.size,rttMs:stats(rtts),botSpacingMs:stats(intervals),
      viewerSpacingMs:stats(viewerIntervals),sent,received,sentPerSecond:sent/29/seconds,
      receivedPerSecond:received/29/seconds,rxKBps:rx/29000/seconds,txKBps:tx/29000/seconds})
    closing=true
    const ordered=clients.slice().sort((a,b)=>b.spawn-a.spawn)
    for(const q of ordered){q.close();await sleep(35)}
    await waitFor("Godot done",()=>exitCode===0,24)
    const {samples,...meta}=JSON.parse(readFileSync(folder+"/frames.json","utf8"))
    metrics.godot=meta
    metrics.render={}
    for(const [phase,rows] of Object.entries(samples)){
      const ms=stats(rows.map(row=>row[0]/1000))
      metrics.render[phase]={fps:rounded(1000/ms.mean),ms,over50:rows.filter(r=>r[0]>50000).length,
        draws:stats(rows.map(r=>r[1])).mean,inFrustum:stats(rows.map(r=>r[2])).mean,
        received:stats(rows.map(r=>r[3])).mean,queuedMax:stats(rows.map(r=>r[4])).max}
    }
    console.log(JSON.stringify(metrics))
    writeFileSync(folder+"/results.json",JSON.stringify(metrics,null,2))
  } finally {
    if(exitCode===undefined) game.kill()
  }
}
try{await run()}finally{
  if(!closing){closing=true;for(const c of clients) c.close()}
}
