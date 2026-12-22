import assert from "node:assert/strict"
import {createHash,verify} from "node:crypto"
import {readFileSync} from "node:fs"
import build from "./build.json" with {type:"json"}

const read=path=>readFileSync(new URL("../"+path,import.meta.url),"utf8")
const version=[Math.floor(build/10000),Math.floor(build/100)%100,build%100].join(".")
assert.equal(read("release.txt").trim(),String(build),"Regenerate server/build.json with node catalog.js")
const preset=read("export_presets.cfg").split(/\r?\n/)
for (const field of ["file_version","product_version"]) {
  assert.ok(preset.includes(`application/${field}="${version}.0"`),`Windows ${field} must be ${version}.0`)
}
assert.ok(read("README.md").split(/\r?\n/)[0].endsWith(" "+version),`README title must show ${version}`)
console.log("Local release",version,"build",build)

async function get(url) {
  const response=await fetch(url,{cache:"no-store",redirect:"error",signal:AbortSignal.timeout(30000)})
  assert.equal(response.status,200,`${url} returned HTTP ${response.status}`)
  return response
}

// /health reports the edge Worker. The Arena serving WebSockets can still
// be on the previous build. Omit build to get its version without joining.
async function arenaBuild(endpoint) {
  const socket=new WebSocket(endpoint)
  let timer
  try {
    const packet=await new Promise((resolve,reject)=>{
      timer=setTimeout(()=>reject(Error("Arena version check timed out")),12000)
      socket.onopen=()=>socket.send(JSON.stringify({op:"hello",mode:"guest",name:"BuildCheck"}))
      socket.onmessage=e=>resolve(e.data)
      socket.onerror=e=>reject(e.error || Error("Arena connection failed"))
      socket.onclose=()=>reject(Error("Arena closed before reporting its build"))
    })
    const reply=JSON.parse(packet)
    assert.equal(reply.op,"upgrade","Expected the Arena to request a client update")
    return reply.build
  } finally {
    clearTimeout(timer)
    socket.close()
  }
}

if (process.argv.includes("--live")) {
  // Follow the endpoints shipped to players, even after a domain change.
  const endpoint=read("online.gd").match(/^const ENDPOINT="(wss:\/\/[^"]+)"/m)[1]
  const origin=read("updates.gd").match(/^const ORIGIN="(https:\/\/[^"]+)"/m)[1]
  const health=await (await get(new URL("/health",endpoint.replace("wss:","https:")))).json()
  assert.equal("/v"+health.protocol,new URL(endpoint).pathname,"Game protocol mismatch")
  assert.equal(health.build,build,"Game server build mismatch")
  assert.equal(await arenaBuild(endpoint),build,"WebSocket Arena build mismatch")
  const {payload,signature}=await (await get(origin+"latest.json")).json()
  assert.ok(verify("sha256",Buffer.from(payload),read("update_key.pem"),Buffer.from(signature,"base64")),
    "Invalid update signature")
  const release=JSON.parse(payload)
  assert.equal(release.channel,"windows-g47-1")
  assert.equal(release.build,build,"Published update build mismatch")
  assert.match(release.sha256,/^[a-f0-9]{64}$/)
  assert.ok(release.size>0 && release.size<=24*1024*1024)
  const pack=await (await get(origin+release.sha256+".pck")).arrayBuffer()
  assert.equal(pack.byteLength,release.size,"Incomplete update")
  assert.equal(createHash("sha256").update(new Uint8Array(pack)).digest("hex"),release.sha256,"Update hash mismatch")
  console.log("Game server, signed manifest and download verified",version)
}
