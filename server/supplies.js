import guns from "./guns.json" with {type:"json"}
import layout from "./layout.json" with {type:"json"}
import { contents } from "./crate.js"

const rare=["gun0_21","gun0_17","gun0_15","gun0_20","gun0_14"]
const wear=["pack1","helm","vest","pack2","plate"]
const mods=["dot","grip","2x","4x","laser","brake","large","choke","stock","fast"]
const supplies=["kits","ammo3","ammo4"]
const melee=["melee","crowbar","axe"]
const armor={helm:["head",75,.32],heavy:["head",115,.52],vest:["body",105,.28],
  plate:["body",155,.46],titan:["body",210,.6]}
const packs=["pack1","pack2","pack3"]
const families=[0,2,1,1,0,2,2,1,0,2,0,1,0]
const stock=item=>/^ammo[0-6]$/.test(item)||["kits","drink"].includes(item)
export const gunFor=item=>Object.hasOwn(guns,item) ? guns[item] : null
const ammo=gun=>"ammo"+gun.pool
function entry(item,pos) {
  const gun=gunFor(item)
  return {item,pos,ammo:gun?.capacity,hp:armor[item]?.[1]??-1,count:stock(item)?1:undefined}
}

export function populate(m) {
  const decks=new Map()
  function draw(options) {
    if (!decks.get(options)?.length) decks.set(options,options.slice())
    const cards=decks.get(options)
    return cards.splice(Math.floor(Math.random()*cards.length),1)[0]
  }
  const groups=[0,1,2].map(i=>Object.keys(guns).filter(k=>k.startsWith("gun"+i)&&!rare.includes(k)))
  decks.set(groups[0],groups[0].slice(1))
  m.loot=new Map()
  m.plan=[]
  for (const [i,pos] of layout.points.entries()) {
    if (i<650 && i%5===0) {
      const key=i===0?"gun0":draw(groups[families[i/5%13]])
      m.plan.push(key,ammo(guns[key]),draw(wear),draw(mods),draw(supplies))
    }
    if (i>=650) m.plan.push(i%2 ? melee[(1+Math.floor((i-650)/2))%3] : "drink")
    const row=entry(m.plan[i],pos)
    if (i<650 && i%5===1) row.count=guns[m.plan[i-1]].capacity*2
    m.loot.set("loot_"+(i+1),row)
  }
  supplyDrop(m,0,m.takeoff+48000)
}

export function supplyDrop(m,site,ready) {
  const gun=rare[(m.seed+site)%rare.length]
  const keys={rifle:gun,ammo:ammo(guns[gun]),pack3:"pack3",heavy:"heavy",titan:"titan",
    "6x":"6x",silencer:"silencer",aid:"aid",rounds:"rounds"}
  m.air={site,remaining:Object.keys(keys).length}
  for (const [id,key] of Object.entries(keys)) {
    const row=entry(key,layout.drops[0])
    row.ready=ready
    if (id==="ammo") row.count=guns[gun].capacity*3
    m.loot.set("air_"+site+"_"+id,row)
  }
}

export function give(p,row) {
  const {item,ammo:loaded,count,hp,mounts}=row
  p.bag.set(item,(p.bag.get(item)||0)+(count??1))
  const gun=gunFor(item)
  if (gun) {
    const pool=ammo(gun)
    p.bag.set(pool,(p.bag.get(pool)||0)+loaded)
    for (const part of Object.values(mounts||{})) give(p,{item:part})
  }
  if (armor[item]) {
    p.armor[armor[item][0]]=item
    p.life[item]=hp
  }
  if (packs.includes(item)) p.armor.pack=item
}

export function spend(p,item,n=1) {
  const have=p.bag.get(item)||0
  if (have<n) return false
  if (have===n) p.bag.delete(item)
  else p.bag.set(item,have-n)
  return true
}

export function drop(p,item,n,pos) {
  if (!p.bag.has(item)) return
  const gun=gunFor(item)
  if (gun && (n>gun.capacity || !spend(p,ammo(gun),n))) return
  if (stock(item) && n<1) return
  if (!spend(p,item,stock(item)?n:1)) return
  const row=entry(item,pos)
  if (stock(item)) row.count=n
  if (gun) row.ammo=n
  if (armor[item]) row.hp=p.life[item]
  for (const slot of Object.keys(p.armor)) if (p.armor[slot]===item) delete p.armor[slot]
  return row
}

export function absorb(p,raw,head) {
  const slot=head?"head":"body", id=p.armor[slot]
  if (!id) return raw
  const saved=Math.min(p.life[id], Math.round(raw*armor[id][2]))
  p.life[id]=Math.max(0,p.life[id]-raw)
  if (!p.life[id]) {
    delete p.armor[slot]
    spend(p,id)
  }
  return raw-saved
}

// The client supplies magazine and attachment grouping only. All quantities are bounded by ownership.
export function crateRows(p) {
  const items=[]
  for (const row of contents(p.items)) {
    const gun=gunFor(row.item)
    if (!gun || !spend(p,row.item)) continue
    row.ammo=Math.min(row.ammo,p.bag.get(ammo(gun))||0)
    spend(p,ammo(gun),row.ammo)
    for (const [slot,part] of Object.entries(row.mounts)) if (!spend(p,part)) delete row.mounts[slot]
    items.push(row)
  }
  for (const [item,n] of p.bag) {
    if (!n) continue
    if (stock(item)) items.push({item,count:n})
    else for (let i=0;i<n && items.length<40;i++) {
      if (gunFor(item)) items.push({item,ammo:0,mode:0,mounts:{}})
      else items.push({item,hp:p.life[item]??-1})
    }
  }
  return items
}
