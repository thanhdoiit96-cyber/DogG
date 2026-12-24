import {height,blocked} from "./cover.js"

const EDGE=600
const OPENING=850 // Covers the 848.53 m diagonal from centre to corner.

// The same match seed keeps previews stable across warmup and takeoff.
export function schedule(count,seed=crypto.getRandomValues(new Uint32Array(1))[0]) {
  function random() {
    seed=(Math.imul(seed,1664525)+1013904223)>>>0
    return seed/4294967296
  }
  const n=Math.max(2,Math.min(30,count))
  const scale=Math.round(340+(n-2)*240/28)
  const travel=Math.round(scale*.88)
  const move=Math.ceil(OPENING/13)
  const edges=[OPENING,...[.78,.56,.37,.22,.11].map(f=>Math.round(scale*f)),18,0]
  const centers=[[0,0]]
  for(let i=1;i<edges.length-1;i++){
    const [x,z]=centers[i-1]
    const limit=EDGE-edges[i]-1
    const delta=edges[i-1]-edges[i]-1
    let next=[x,z]
    for(let attempt=0;attempt<64;attempt++){
      const angle=random()*2*Math.PI
      const offset=Math.sqrt(random())*Math.min(delta,limit*Math.SQRT2)
      const u=x+Math.round(Math.cos(angle)*offset),v=z+Math.round(Math.sin(angle)*offset)
      if(Math.max(Math.abs(u),Math.abs(v))>limit || (x===u && z===v)) continue
      const y=height(u,v)
      if(y<3.5 || blocked([u,y,v],[u,y,v],true)) continue
      next=[u,v]
      break
    }
    centers.push(next)
  }
  centers.push(centers.at(-1))
  const wait=65+Math.round((n-2)*30/28)
  return {radius:OPENING,wait,move,rest:18,edges,centers,from:-travel,to:travel,flight:12}
}

// A rest previews the following destination. Once closed the ring cannot reopen.
export function circle(rule,elapsed) {
  const cycle=rule.move+rule.rest
  const t=elapsed-rule.wait
  const last=rule.edges.length-2
  const phase=Math.max(0,Math.min(last,Math.floor((t+rule.rest)/cycle)))
  const local=t-phase*cycle
  const f=Math.max(0,Math.min(1,local/rule.move))
  const start=rule.centers[phase],next=rule.centers[phase+1]
  const nextRadius=rule.edges[phase+1]
  return {
    phase,center:start.map((v,i)=>v+(next[i]-v)*f),
    radius:rule.edges[phase]*(1-f)+nextRadius*f,
    next,nextRadius,remaining:Math.max(0,rule.move-local)
  }
}
