import { readFileSync, writeFileSync } from 'node:fs'
const gd = readFileSync(new URL('../weapons.gd', import.meta.url), 'utf8')
const data = JSON.parse(gd.split('const PROFILE=')[1].split('\n}')[0].replace(/^#.*$/gm,'') + '\n}')
const guns = {}
for (const [key, [name, pool, rpm, damage, , , capacity, speed]] of Object.entries(data)) {
  guns[key] = { name, pool, rpm, damage, capacity, speed, pellets: key.startsWith("gun1") ? 9 : 1 }
}
const build=Number(readFileSync(new URL('../release.txt', import.meta.url), 'utf8'))
if (!Number.isSafeInteger(build) || build<10000) throw Error("Invalid release")
writeFileSync(new URL('./build.json', import.meta.url), JSON.stringify(build))
writeFileSync(new URL('./guns.json', import.meta.url), JSON.stringify(guns, null, 2))
