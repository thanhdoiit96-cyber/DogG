import layout from "./layout.json" with {type:"json"}
import terrain from "./terrain.json" with {type:"json"}

// Match valley.gd's two triangles per grid cell, including the three bridge decks.
const {edge,step,cm}=terrain
const size=2*edge/step
const decks=layout.cover.filter(b=>b[3]-b[0]===60 && b[5]-b[2]===9 && b[4]===3.41)
export function height(x,z) {
  for(const b of decks) if(x>=b[0] && x<=b[3] && z>=b[2] && z<=b[5]) return b[4]
  const px=Math.max(0,Math.min(size-.001,(x+edge)/step))
  const pz=Math.max(0,Math.min(size-.001,(z+edge)/step))
  const i=Math.floor(px),j=Math.floor(pz),n=i+j*(size+1)
  const u=px-i,v=pz-j
  const a=cm[n],b=cm[n+1],c=cm[n+size+1],d=cm[n+size+2]
  return (u+v<=1 ? a+(b-a)*u+(c-a)*v : d+(c-d)*(1-u)+(b-d)*(1-v))/100
}

// Bucket static colliders once per isolate. Bounds are [minX,minY,minZ,maxX,maxY,maxZ].
const cells=new Map()
const cell=v=>Math.floor(v/24)
for (const box of layout.cover) {
  for (let x=cell(box[0]);x<=cell(box[3]);x++) {
    for (let z=cell(box[2]);z<=cell(box[5]);z++) {
      const index=x*128+z
      if (!cells.has(index)) cells.set(index,[])
      cells.get(index).push(box)
    }
  }
}

function intersects(a,b,box,body) {
  // Rays tolerate contact at their endpoints. A walking body must clear both.
  let near=body?0:.001,far=body?1:.999
  for (let i=0;i<3;i++) {
    const delta=b[i]-a[i]
    const lo=box[i]-(body ? (i===1?1.78:.28) : -.015)
    const hi=box[i+3]+(body ? (i===1?-.24:.28) : -.015)
    if (Math.abs(delta)<1e-6) {
      if (a[i]<lo || a[i]>hi) return false
    } else {
      const t0=(lo-a[i])/delta,t1=(hi-a[i])/delta
      near=Math.max(near,Math.min(t0,t1))
      far=Math.min(far,Math.max(t0,t1))
      if (near>far) return false
    }
  }
  return true
}

export function blocked(a,b,body=false) {
  const margin=body ? .28 : 0
  for (let x=cell(Math.min(a[0],b[0])-margin);x<=cell(Math.max(a[0],b[0])+margin);x++) {
    for (let z=cell(Math.min(a[2],b[2])-margin);z<=cell(Math.max(a[2],b[2])+margin);z++) {
      const list=cells.get(x*128+z)
      if (list?.some(box=>intersects(a,b,box,body))) return true
    }
  }
  return false
}

export function eye(p) {
  return [p.pos[0],p.pos[1]+1.68-.433*p.crouch-1.238*p.prone,p.pos[2]]
}

export function visible(a,b) {
  if(blocked(a,b)) return false
  const dx=b[0]-a[0], dz=b[2]-a[2]
  const steps=Math.ceil(Math.hypot(dx,dz)/2)
  for(let i=1;i<steps;i++){
    const t=i/steps
    if(height(a[0]+dx*t,a[2]+dz*t)>=a[1]+(b[1]-a[1])*t) return false
  }
  return true
}

// Smoke obscures a sight line for the lifetime used by combat.gd.
export function obscured(a,b,clouds) {
  for(const {pos} of clouds){
    let dot=0,length=0
    for(let i=0;i<3;i++){
      dot+=(pos[i]-a[i])*(b[i]-a[i])
      length+=(b[i]-a[i])**2
    }
    const t=Math.max(0,Math.min(1,dot/(length||1)))
    if(Math.hypot(...a.map((v,i)=>v+(b[i]-v)*t-pos[i]))<3.2) return true
  }
  return false
}
