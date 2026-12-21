// Build a skinned edition of Jose Manuel's security guard. Source positions are Z-up.
const fs = require('node:fs')
const input = fs.readFileSync('low_poly_security_guard.glb')
const bin = 28 + input.readUInt32LE(12)
const src = JSON.parse(input.toString('utf8', 20, bin-8))
const types = {SCALAR:1,VEC2:2,VEC3:3,VEC4:4,MAT4:16}
function read(id) {
  const a=src.accessors[id], v=src.bufferViews[a.bufferView], n=types[a.type]
  if (![5125,5126].includes(a.componentType)) throw Error('Unsupported source accessor')
  return Array.from({length:a.count},(_,i)=>Array.from({length:n},(_,j)=>{
    const k=bin+(a.byteOffset||0)+(v.byteOffset||0)+i*(v.byteStride||4*n)+j*4
    return a.componentType===5126 ? input.readFloatLE(k) : input.readUInt32LE(k)
  }))
}
const doc={
  asset:{...src.asset,generator:'Red Mesa guard rig',extras:{...src.asset.extras,changes:'Rigged, metric scale, original pistol removed'}},
  scene:0,scenes:[{nodes:[0]}],nodes:[{name:'Guard',children:[1,18]}],
  materials:src.materials,meshes:[{name:'Uniform',primitives:[]}],accessors:[],bufferViews:[],buffers:[]
}
const blocks=[]
let size=0
function put(data,type,componentType=5126,position=false){
  const bytes=Buffer.from(new ({5123:Uint16Array,5125:Uint32Array,5126:Float32Array})[componentType](data.flat()).buffer)
  const a={bufferView:doc.bufferViews.length,componentType,type,count:data.length}
  doc.bufferViews.push({buffer:0,byteOffset:size,byteLength:bytes.length})
  blocks.push(bytes)
  size+=bytes.length
  if(size%4){blocks.push(Buffer.alloc(4-size%4)); size+=4-size%4}
  if(position) for(const key of ['min','max']) a[key]=[0,1,2].map(i=>Math[key](...data.map(p=>p[i])))
  return doc.accessors.push(a)-1
}
const coords=[]
function bone(name,parent,x,y,z){
  const pos=[x,y,z], i=coords.length
  coords.push(pos)
  const translation=pos.map((d,k)=>d-(parent<0?0:coords[parent][k]))
  if(parent>=0) (doc.nodes[parent+1].children??=[]).push(i+1)
  doc.nodes.push({name,translation})
}
bone('Hips',-1,0,1.01,-.014)
bone('Spine',0,0,1.119,-.013)
bone('Chest',1,0,1.323,-.012)
bone('Neck',2,0,1.563,-.015)
bone('Head',3,0,1.67,.002)
for(const s of [1,-1]){
  const l=s>0?'_L':'_R',i=coords.length
  bone('UpperArm'+l,2,s*.204,1.488,-.024)
  bone('LowerArm'+l,i,s*.311,1.185,-.012)
  bone('Hand'+l,i+1,s*.372,.963,.086)
}
for(const s of [1,-1]){
  const l=s>0?'_L':'_R',i=coords.length
  bone('UpperLeg'+l,0,s*.105,.982,-.013)
  bone('LowerLeg'+l,i,s*.122,.554,-.002)
  bone('Foot'+l,i+1,s*.133,.102,-.039)
}
const inverse=coords.map(([x,y,z])=>[1,0,0,0,0,1,0,0,0,0,1,0,-x,-y,-z,1])
doc.skins=[{joints:coords.map((_,i)=>i+1),skeleton:1,inverseBindMatrices:put(inverse,'MAT4')}]
doc.nodes.push({name:'SecurityGuard',mesh:0,skin:0})

function bind(mesh,[x,y,z]){
  const arm=x>0?5:8,leg=x>0?11:14
  const mix=(i,j,lo,hi,v=y)=>[i,j,Math.max(0,Math.min(1,(v-lo)/(hi-lo)))]
  if(mesh===1) return [4,4,0]
  if(mesh===2){
    if(y<.4) return mix(leg+2,leg+1,.078,.153)
    if(y<.85) return [leg,leg,0]
    return [0,0,0]
  }
  if(mesh===6){
    // Three isolated uniform triangles share the trousers material.
    // Match the weights of the sleeve and vest vertices on their seams.
    if(y>1.5) return bind(3,[x,y,z])
    if(y>1.17) return bind(4,[x,y,z])
    if(y>1.06) return [0,0,0]
    if(y>.854) return mix(leg,0,.883,1.048)
    return mix(leg+1,leg,.515,.610)
  }
  if(mesh===5){
    if(Math.abs(x)<.2) return mix(3,4,1.61,1.67)
    return y<1.05?mix(arm+2,arm+1,.934,.994):mix(arm+1,arm,1.14,1.23)
  }
  if(mesh===3 && Math.abs(x)>.155 && y<1.56){
    if(y<1.31) return mix(arm+1,arm,1.14,1.23)
    return mix(2,arm,.14,.235,Math.abs(x)+Math.max(0,1.47-y)*.7)
  }
  if(mesh===3 && y>1.52) return mix(2,3,1.545,1.64)
  return y<1.17?mix(0,1,1.12,1.18):mix(1,2,1.19,1.38)
}
// Mesh 0 is a degenerate triangle. Meshes 7 and 8 form the fixed pistol.
for(let m=1;m<=6;m++){
  const p=src.meshes[m].primitives[0], a=p.attributes
  const pos=read(a.POSITION).map(([x,y,z])=>[x*.405,(z+2.394088)*.405,-y*.405])
  const normals=read(a.NORMAL).map(([x,y,z])=>[x,z,-y])
  const weights=pos.map(v=>bind(m,v))
  const attributes={
    POSITION:put(pos,'VEC3',5126,true),NORMAL:put(normals,'VEC3'),
    JOINTS_0:put(weights.map(([i,j])=>[i,j,0,0]),'VEC4',5123),
    WEIGHTS_0:put(weights.map(([i,j,t])=>[1-t,t,0,0]),'VEC4')
  }
  doc.meshes[0].primitives.push({attributes,material:p.material,indices:put(read(p.indices),'SCALAR',5125)})
}
doc.buffers.push({byteLength:size})
let json=Buffer.from(JSON.stringify(doc))
json=Buffer.concat([json,Buffer.alloc((4-json.length%4)%4,32)])
const header=Buffer.from(new Uint32Array([0x46546c67,2,28+json.length+size,json.length,0x4e4f534a]).buffer)
const chunk=Buffer.from(new Uint32Array([size,0x004e4942]).buffer)
fs.writeFileSync('Guard.glb',Buffer.concat([header,json,chunk,...blocks]))
