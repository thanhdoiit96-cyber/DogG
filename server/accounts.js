const encoder=new TextEncoder()

// Use the platform PBKDF2 implementation. Persist only a per-password salt and verifier.
export async function verifier(password,salt=crypto.getRandomValues(new Uint8Array(16))) {
  const material=await crypto.subtle.importKey("raw",encoder.encode(password),"PBKDF2",false,["deriveBits"])
  const hash=await crypto.subtle.deriveBits({name:"PBKDF2",hash:"SHA-256",iterations:100000,salt},material,256)
  return {salt,hash}
}

export async function matches(password,record) {
  const {hash}=await verifier(password,record.salt)
  return crypto.subtle.timingSafeEqual(hash,record.hash)
}

export class Accounts {
  constructor(storage) {
    this.storage=storage
    this.attempts=new Map()
  }

  allow(key,max) {
    const now=Date.now()
    let entry=this.attempts.get(key)
    if (!entry || now>=entry.until) {
      entry={n:0,until:now+60000}
      this.attempts.set(key,entry)
    }
    if (this.attempts.size>512) for (const [k,v] of this.attempts) if (now>=v.until) this.attempts.delete(k)
    return ++entry.n<=max
  }

  async authenticate(mode,name,password,ip) {
    name=name.trim()
    if (!/^[a-zA-Z0-9_]{3,16}$/.test(name)) return {error:"Tên cần 3–16 ký tự A–Z, 0–9 hoặc dấu gạch dưới."}
    if (typeof password!=="string" || password.length<8 || password.length>96)
      return {error:"Mật khẩu cần từ 8 đến 96 ký tự."}
    const key="account:"+name.toLowerCase()
    if (!this.allow("ip:"+ip,24) || !this.allow(key,8)) return {error:"Thử quá nhiều lần. Vui lòng chờ một phút."}
    const row=this.storage.get(key)
    if (mode==="register") {
      if (!this.allow("new:"+ip,6)) return {error:"Vui lòng chờ một phút trước khi đăng ký tiếp."}
      const secret=await verifier(password)
      if (this.storage.get(key)) return {error:"Tên tài khoản đã được sử dụng."}
      this.storage.put(key,{name,...secret,xp:0,matches:0,wins:0})
    } else {
      const ok=row ? await matches(password,row) : await verifier(password).then(()=>false)
      if (!ok) return {error:"Sai tên đăng nhập hoặc mật khẩu."}
    }
    return {key,...this.profile(key)}
  }

  profile(key) {
    const {name,xp,wins,matches}=this.storage.get(key)
    return {name,xp,wins,matches}
  }

  award(key,score,won) {
    const row=this.storage.get(key)
    const points=10*score.kills+5*score.assists+(won?30:0)
    row.xp+=points
    row.matches++
    if (won) row.wins++
    this.storage.put(key,row)
    return points
  }
}
