import layout from "./layout.json" with {type:"json"}

// Bucket the map's static colliders once per isolate. Bounds are [minX,minY,minZ,maxX,maxY,maxZ].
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

function intersects(a,b,box) {
  let near=0.001,far=0.999
  for (let i=0;i<3;i++) {
    const delta=b[i]-a[i]
    const lo=box[i]+.015,hi=box[i+3]-.015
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

export function blocked(a,b) {
  for (let x=cell(Math.min(a[0],b[0]));x<=cell(Math.max(a[0],b[0]));x++) {
    for (let z=cell(Math.min(a[2],b[2]));z<=cell(Math.max(a[2],b[2]));z++) {
      const list=cells.get(x*128+z)
      if (list?.some(box=>intersects(a,b,box))) return true
    }
  }
  return false
}

export function eye(p) {
  return [p.pos[0],p.pos[1]+1.68-.433*p.crouch-1.238*p.prone,p.pos[2]]
}
