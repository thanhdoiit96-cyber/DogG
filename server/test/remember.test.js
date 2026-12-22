import test from "node:test"
import assert from "node:assert/strict"
import {Accounts} from "../accounts.js"

test("saved login is account-bound, revocable, expires, and stays out of profiles", async()=>{
  const storage=new Map()
  const accounts=new Accounts({get:key=>structuredClone(storage.get(key)),put:(key,row)=>storage.set(key,structuredClone(row))})
  const key="account:pilot"
  const profile={name:"Pilot",xp:32,wins:0,matches:1}
  storage.set(key,{...profile})
  storage.set("account:other",{...profile,name:"Other"})
  const ticket=await accounts.newTicket()
  accounts.remember(key,ticket)
  assert.deepEqual(accounts.profile(key),profile)
  assert.ok(!JSON.stringify(storage.get(key)).includes(ticket.token))
  const restore=(token,name="Pilot")=>accounts.restore(name,token,"test")
  assert.equal((await restore(ticket.token,"pILOT")).key,key)
  assert.ok((await restore(ticket.token,"Other")).expired)
  assert.ok((await restore("")).expired)
  const replacement=await accounts.newTicket()
  accounts.remember(key,replacement)
  assert.ok((await restore(ticket.token)).expired)
  accounts.award(key,{kills:1,assists:0},false)
  assert.equal((await restore(replacement.token)).key,key)
  storage.get(key).login.until=Date.now()-1
  assert.ok((await restore(replacement.token)).expired)
  accounts.remember(key,null)
  assert.ok(!storage.get(key).login)
  assert.ok((await restore(replacement.token)).expired)
  assert.equal(accounts.profile(key).xp,42)
})
