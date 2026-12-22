// Freeze the final schedule at takeoff, after the last warmup admissions.
export function schedule(count) {
  const n=Math.max(2,Math.min(30,count))
  const radius=Math.round(340+(n-2)*240/28)
  const wait=65+Math.round((n-2)*30/28)
  const travel=Math.round(radius*.88)
  return {
    radius,wait,move:Math.ceil(radius/13),rest:18,
    edges:[radius,Math.round(radius*.78),Math.round(radius*.56),Math.round(radius*.37),
      Math.round(radius*.22),Math.round(radius*.11),18,0],
    from:-travel,to:travel,flight:12
  }
}

export function circle(rule,elapsed) {
  const duration=rule.move+rule.rest
  const phase=Math.min(6,Math.max(0,Math.floor((elapsed-rule.wait+rule.rest)/duration)))
  const f=Math.min(1,Math.max(0,(elapsed-rule.wait-phase*duration)/rule.move))
  return {phase,radius:rule.edges[phase]*(1-f)+rule.edges[phase+1]*f}
}
