import test from "node:test"
import assert from "node:assert/strict"
import {Lobby} from "../lobby.js"
import {blocked,height} from "../cover.js"
import {gap} from "../navigation.js"
import build from "../build.json" with {type:"json"}

// Advance a whole match at the Worker's 250 ms interval. Replay additional
// seeds with DOGG_SIM_RUNS=10 without waiting for the real queue timer.
test("bot squads play to a single result without crossing static cover",t=>{
  let value
  t.mock.method(Math,"random",()=>{
    value=(Math.imul(value,1664525)+1013904223)>>>0
    return value/2**32
  })
  const runs=Math.min(100,Math.max(1,Number(process.env.DOGG_SIM_RUNS)||1))
  for(let seed=1;seed<=runs;seed++){
    value=seed
    const lobby=new Lobby()
    let ends=0,shots=0
    const p=lobby.connect(d=>{
      if(d.op==="end") ends++
      if(d.op==="shot") shots++
    })
    lobby.receive(p,{op:"hello",name:"Observer",build},0)
    lobby.receive(p,{op:"queue"},0)
    lobby.tick(60000)
    const m=p.match
    m.seed=seed*15947
    lobby.tick(m.takeoff)
    const bots=[...m.players].filter(q=>q.bot)
    p.pos=[0,height(0,0),0]
    p.phase="ground"
    const rule=m.rule
    const limit=rule.wait+7*(rule.move+rule.rest)+60
    for(let ms=250;ms<=limit*1000 && !m.over;ms+=250){
      const prev=bots.map(b=>b.alive && b.phase==="ground" ? b.pos : null)
      lobby.tick(m.takeoff+ms)
      bots.forEach((b,j)=>{
        if(!prev[j]) return
        if(gap(prev[j],b.pos)>1.751 || blocked(prev[j],b.pos,true))
          assert.fail(`Invalid movement for ${b.name}, seed ${seed}, t=${ms} ms`)
      })
    }
    assert.ok(shots>0)
    assert.equal(ends,1)
    assert.equal(new Set([...m.players].filter(q=>q.alive).map(q=>q.side)).size,1)
  }
})
