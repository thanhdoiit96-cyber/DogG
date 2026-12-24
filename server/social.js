const keyFor=name=>"account:"+name.toLowerCase()
const validName=name=>typeof name==="string" && /^[a-zA-Z0-9_]{3,16}$/.test(name)
const fail=(p,text)=>p.send({op:"error",text})
const notice=(p,text)=>p.send({op:"notice",text})
const limit=64

// Account relationships survive logout. Party invitations are tied to the
// current team and connection, and are never written to account storage.
export class Social {
  invites=new Map()
  online=new Map()

  constructor(lobby) {
    this.lobby=lobby
  }

  contacts(key) {
    return this.lobby.accounts.storage.get("social:"+key) || {friends:[],incoming:[],sent:[]}
  }

  login(p) {
    if (!p.account) return
    p.contacts=this.contacts(p.account)
    this.online.set(p.account,p)
  }

  logout(p) {
    if (this.online.get(p.account)===p) this.online.delete(p.account)
    this.sync()
  }

  friend(p,d) {
    if (!p.contacts) return fail(p,"Đăng nhập để kết bạn.")
    const accounts=this.lobby.accounts
    if (!accounts.allow("friends:"+p.account,40)) return fail(p,"Bạn thao tác quá nhanh.")
    if (!validName(d.name)) return fail(p,"Tên tài khoản không hợp lệ.")
    const key=keyFor(d.name)
    if (key===p.account) return fail(p,"Không thể kết bạn với chính mình.")
    const other=accounts.storage.get(key)?.name
    if (!other) return fail(p,"Không tìm thấy tài khoản.")
    const a=this.contacts(p.account), b=this.contacts(key)
    const remove=(list,name)=>list.filter(n=>n!==name)
    if (d.action==="request") {
      if (a.friends.includes(other)) return fail(p,"Hai bạn đã là bạn bè.")
      if (a.incoming.includes(other)) return fail(p,"Đã có lời mời từ người này. Xem mục Lời mời.")
      if (a.sent.includes(other)) return fail(p,"Bạn đã gửi lời kết bạn.")
      if (a.sent.length>=limit || b.incoming.length>=limit) return fail(p,"Danh sách lời mời đã đầy.")
      a.sent.push(other)
      b.incoming.push(p.name)
    } else if (d.action==="accept" || d.action==="decline") {
      if (!a.incoming.includes(other) || !b.sent.includes(p.name)) return fail(p,"Lời kết bạn không còn.")
      if (d.action==="accept") {
        if (a.friends.length>=limit || b.friends.length>=limit) return fail(p,"Danh sách bạn bè đã đầy.")
        a.friends.push(other)
        b.friends.push(p.name)
      }
      a.incoming=remove(a.incoming,other)
      b.sent=remove(b.sent,p.name)
    } else if (d.action==="cancel" && a.sent.includes(other)) {
      a.sent=remove(a.sent,other)
      b.incoming=remove(b.incoming,p.name)
    } else if (d.action==="remove" && a.friends.includes(other)) {
      a.friends=remove(a.friends,other)
      b.friends=remove(b.friends,p.name)
    } else return fail(p,"Yêu cầu không còn hiệu lực.")
    // Synchronous Durable Object writes in the same turn commit together.
    accounts.storage.put("social:"+p.account,a)
    accounts.storage.put("social:"+key,b)
    p.contacts=a
    const q=this.online.get(key)
    if (q) q.contacts=b
    this.sync()
    notice(p,({request:"Đã gửi lời kết bạn.",accept:"Đã kết bạn với "+other+".",
      decline:"Đã từ chối lời kết bạn.",cancel:"Đã thu hồi lời kết bạn.",remove:"Đã xóa bạn."})[d.action])
  }

  available(p) {
    return !!p?.team && !p.offline && !p.team.room && !this.lobby.queue.has(p.team) &&
      !p.team.members.some(q=>q.match || q.offline)
  }

  canInvite(p,q) {
    return p!==q && this.available(p) && p.team.members[0]===p && p.team.members.length<3 &&
      this.available(q) && q.team.members.length===1
  }

  invite(p,d,now) {
    if (!p.contacts || !validName(d.name)) return fail(p,"Cần dùng tên tài khoản để mời.")
    if (!this.lobby.accounts.allow("invite:"+p.account,20)) return fail(p,"Mời quá nhanh. Hãy chờ một chút.")
    const q=this.online.get(keyFor(d.name))
    if (!this.canInvite(p,q)) return fail(p,"Không thể mời. Hãy kiểm tra đội và trạng thái người chơi.")
    for (const i of this.invites.values()) {
      if (i.from===p && i.to===q) return fail(p,"Đã gửi lời mời vào đội.")
    }
    const id=crypto.randomUUID()
    this.invites.set(id,{from:p,to:q,team:p.team,until:now+60000})
    this.sync()
    notice(p,"Đã mời "+q.name+" vào đội.")
  }

  reply(p,d,now) {
    const i=this.invites.get(d.id)
    if (!i || i.to!==p || typeof d.accept!=="boolean") return fail(p,"Lời mời không còn hiệu lực.")
    this.invites.delete(d.id)
    if (i.until<=now || i.team!==i.from.team || !this.canInvite(i.from,p)) {
      this.sync()
      return fail(p,"Lời mời đã hết hạn hoặc đội đã thay đổi.")
    }
    if (d.accept) this.lobby.join(p,i.team,now)
    else this.sync()
    notice(i.from,p.name+(d.accept?" đã vào đội.":" đã từ chối lời mời."))
  }

  tick(now) {
    let changed=false
    for (const [id,i] of this.invites) if (now>=i.until) {
      this.invites.delete(id)
      changed=true
    }
    if (changed) this.sync()
  }

  sync() {
    for (const [id,i] of this.invites) {
      if (i.team!==i.from.team || !this.canInvite(i.from,i.to)) this.invites.delete(id)
    }
    for (const p of this.online.values()) {
      if (!p.team || p.match || p.offline) {
        p.lastSocial=null
        continue
      }
      const {friends,incoming,sent}=p.contacts
      const rows=friends.map(name=>{
        const q=this.online.get(keyFor(name))
        const status=!q || q.offline?"offline":q.match?"in_game":"online"
        return {name,status,invitable:this.canInvite(p,q)}
      })
      const invites=[],invited=[]
      for (const [id,i] of this.invites) {
        if (i.to===p) invites.push({id,name:i.from.name})
        if (i.from===p) invited.push(i.to.name)
      }
      const packet={op:"social",friends:rows,incoming,sent,invites,invited}
      const json=JSON.stringify(packet)
      if (p.lastSocial===json) continue
      p.lastSocial=json
      p.send(packet)
    }
  }
}
