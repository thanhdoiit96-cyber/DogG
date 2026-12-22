import { DurableObject } from "cloudflare:workers"
import { Lobby } from "./lobby.js"

export default {
  fetch(request, env) {
    const path = new URL(request.url).pathname
    if (path === "/health") return Response.json({ game: "Red Mesa", protocol: 2 })
    if (path !== "/v2") return new Response("Red Mesa", { status: 404 })
    if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket")
      return new Response("WebSocket required", { status: 426 })
    return env.ARENA.getByName("khe-gio-v2").fetch(request)
  }
}

// Matches are transient. No account, IP or player data is saved to storage.
export class Arena extends DurableObject {
  lobby = new Lobby()
  async fetch() {
    if (this.lobby.players.size >= 96) return new Response("Busy", { status: 503 })
    const [client, socket] = Object.values(new WebSocketPair())
    socket.accept()
    const p = this.lobby.connect(message => {
      if (socket.readyState === 1) socket.send(JSON.stringify(message))
    })
    const close = () => {
      clearInterval(timer)
      this.lobby.disconnect(p)
      try { socket.close(1000, "Session ended") } catch {}
    }
    const timer = setInterval(() => {
      if (Date.now() - p.last > 35000 || Date.now() - p.created > 1800000) close()
    }, 15000)
    socket.addEventListener("close", close)
    socket.addEventListener("error", close)
    socket.addEventListener("message", ({ data }) => {
      if (typeof data !== "string" || data.length > 4096) return close()
      const now = Date.now()
      if (now - p.window >= 1000) { p.window = now; p.count = 0 }
      if (++p.count > 90) return close()
      p.last = now
      let packet
      try { packet = JSON.parse(data) } catch { return close() }
      if (typeof packet?.op === "string") this.lobby.receive(p, packet, now)
    })
    return new Response(null, { status: 101, webSocket: client })
  }
}
