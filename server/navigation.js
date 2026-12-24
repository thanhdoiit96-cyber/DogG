import {blocked,height} from "./cover.js"

export const ground=(x,z)=>[x,height(x,z),z]
export const gap=(a,b)=>Math.hypot(a[0]-b[0],a[2]-b[2])
const passes=(a,b)=>Math.abs(a[1]-b[1])<=1.3*gap(a,b)+.25 && !blocked(a,b,true)
const headings=Array.from({length:8},(_,i)=>[Math.round(Math.cos(i*Math.PI/4)),Math.round(Math.sin(i*Math.PI/4))])

// Short, bounded search around a wall or tree. Reuse the detour over several ticks.
function detour(origin,goal) {
  const frontier=[{x:0,z:0,pos:origin,cost:0,rank:0}]
  const visited=new Set([0])
  let best=frontier[0]
  for(let n=0;n<140 && frontier.length;n++){
    let index=0
    for(let i=1;i<frontier.length;i++) if(frontier[i].rank<frontier[index].rank) index=i
    const node=frontier[index]
    frontier[index]=frontier.at(-1)
    frontier.pop()
    if(gap(node.pos,goal)<gap(best.pos,goal)) best=node
    if(gap(node.pos,goal)<1 || gap(node.pos,origin)>=10 && best===node) break
    for(const [dx,dz] of headings) {
      const x=node.x+dx,z=node.z+dz,key=x*512+z
      if(visited.has(key)) continue
      const pos=ground(origin[0]+x,origin[2]+z)
      if(!passes(node.pos,pos)) continue
      visited.add(key)
      const cost=node.cost+Math.hypot(dx,dz)
      frontier.push({x,z,pos,cost,rank:cost+1.4*gap(pos,goal),parent:node})
    }
  }
  const path=[]
  while(best.parent) {
    path.push(best.pos)
    best=best.parent
  }
  return path
}

export function walk(bot,goal,speed,dt,now) {
  const s=bot.botState,a=bot.pos
  const distance=gap(a,goal)
  if(distance<.15 || !dt) return
  const stride=Math.min(distance,(a[1]<1.4 ? speed*.55 : speed)*dt)
  if(s.path?.length && gap(goal,s.goal)>6) s.path=[]
  if(!s.path?.length) {
    const t=stride/distance
    const dest=ground(a[0]+(goal[0]-a[0])*t,a[2]+(goal[2]-a[2])*t)
    if(passes(a,dest)){
      bot.pos=dest
      return
    }
    if(now<s.retry) return
    s.retry=now+750
    s.goal=goal
    s.path=detour(a,goal)
  }
  let left=stride
  while(s.path.length && left>0){
    const b=s.path.at(-1),d=gap(bot.pos,b)
    const f=Math.min(1,left/Math.max(.001,d))
    const dest=ground(bot.pos[0]+(b[0]-bot.pos[0])*f,bot.pos[2]+(b[2]-bot.pos[2])*f)
    if(left<stride && !passes(a,dest)) break
    if(!passes(bot.pos,dest)){
      s.path=[]
      return
    }
    bot.pos=dest
    left-=d
    if(f===1) s.path.pop()
  }
}
