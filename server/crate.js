import guns from "./guns.json" with { type: "json" }

const durability = new Map(Object.entries({helm:75,heavy:115,vest:105,plate:155,titan:210}))
const supplies = new Set(["ammo0","ammo1","ammo2","ammo3","ammo4","ammo5","ammo6","kits","drink"])
const equipment = new Set(["pack1","pack2","pack3","melee","crowbar","axe","aid","rounds"])
const slots = {
  optic:["dot","2x","4x","6x"], tip:["brake","silencer","choke"],
  rail:["grip","laser"], mag:["large","fast"], stock:["stock"]
}
const mods = new Set(Object.values(slots).flat())

// Wire format is [asset, rounds or durability, fire mode, mounted attachments].
export function contents(rows) {
  if (!Array.isArray(rows) || rows.length>40) return []
  const items=[]
  for (const row of rows) {
    if (!Array.isArray(row)) continue
    const [item,n,mode,parts]=row
    if (typeof item!=="string" || !Number.isSafeInteger(n)) continue
    if (Object.hasOwn(guns,item)) {
      if (!Array.isArray(parts) || parts.length>5 || ![0,1,2].includes(mode)) continue
      const mounts={}
      for (const mod of parts) {
        for (const [slot,options] of Object.entries(slots)) {
          if (options.includes(mod)) mounts[slot]=mod
        }
      }
      const bonus=mounts.mag==="large" ? (item.startsWith("gun1") ? 2 : 10) : 0
      if (n>=0 && n<=guns[item].capacity+bonus) items.push({item,ammo:n,mode,mounts})
    } else if (supplies.has(item)) {
      if (n>0 && n<=10000) items.push({item,count:n})
    } else if (durability.has(item)) {
      if (n>0 && n<=durability.get(item)) items.push({item,hp:n})
    } else if (equipment.has(item) || mods.has(item)) {
      items.push({item,hp:-1})
    }
  }
  return items
}
