// Freeze the final schedule at takeoff, after the last warmup admissions.
export function schedule(count) {
  const n=Math.max(2,Math.min(30,count))
  const radius=Math.round(340+(n-2)*240/28)
  const wait=600
  const travel=Math.round(radius*.88)
  const move=Math.ceil(radius/13)
  const rest=Math.max(0,300-move)
  return {
    radius,wait,move,rest,
    edges:[radius,Math.round(radius*.78),Math.round(radius*.56),Math.round(radius*.37),
      Math.round(radius*.22),Math.round(radius*.11),18,0],
    from:-travel,to:travel,flight:12
  }
}

export function circle(rule,elapsed) {
  if(elapsed<rule.wait) return {phase:0,radius:rule.edges[0]}
  let t=elapsed-rule.wait
  const cycle=rule.move+rule.rest
  for(let phase=0;phase<6;phase++){
    if(t<rule.move){
      const f=t/rule.move
      return {phase,radius:rule.edges[phase]*(1-f)+rule.edges[phase+1]*f}
    }
    t-=rule.move
    if(t<rule.rest) return {phase,radius:rule.edges[phase+1]}
    t-=rule.rest
  }
  return {phase:6,radius:rule.edges[6]}
}
