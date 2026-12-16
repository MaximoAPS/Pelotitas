// Lógica de salas del servidor de señalización de Pelotitas.
// No depende del transporte: la usan server.js (Node) y worker.js (Cloudflare).
//
// El servidor solo presenta a los dos jugadores: reparte un código de sala y
// pasa los mensajes de WebRTC (offer, answer, candidatos) de uno al otro.
// La partida viaja directo entre los jugadores; el servidor no la ve.
//
// Mensajes (JSON):
//   cliente -> servidor  {t:"host"}                       crea sala
//                        {t:"join", code:"12345"}         se une
//                        {t:"offer"|"answer"|"cand", to:id, ...}  se reenvía con from
//                        {t:"ping"}
//   servidor -> cliente  {t:"room", code, id:1, ice}      sala creada (anfitrión)
//                        {t:"joined", code, id, ice}      unido (invitado)
//                        {t:"peer", id}                   llegó alguien
//                        {t:"left", id} / {t:"closed"}    se fue el invitado / el anfitrión
//                        {t:"error", code:"no_room"|"full"|"bad"|"busy"}
//                        {t:"pong"}

export const CODE_CHARS = "0123456789";
export const CODE_LEN = 5;
export const MAX_PLAYERS = 2;
export const MAX_ROOMS = 2000;
export const MAX_MESSAGE = 16 * 1024;
export const ROOM_TTL_MS = 30 * 60 * 1000;
const RELAY = new Set(["offer", "answer", "cand"]);

export const DEFAULT_ICE = [
  { urls: ["stun:stun.cloudflare.com:3478", "stun:stun.l.google.com:19302"] },
];

export class Hub {
  /**
   * @param {() => Promise<object[]>} getIce servidores ICE para los clientes.
   * @param {() => number} now reloj en ms (se puede cambiar en pruebas).
   */
  constructor(getIce = async () => DEFAULT_ICE, now = () => Date.now()) {
    this.rooms = new Map();
    this.getIce = getIce;
    this.now = now;
  }

  /** conn: objeto con send(obj) y close(). Guardamos room e id en él. */
  open(conn) {
    conn.room = null;
    conn.id = 0;
  }

  async message(conn, raw) {
    if (typeof raw !== "string" || raw.length > MAX_MESSAGE) return conn.send({ t: "error", code: "bad" });
    let msg;
    try {
      msg = JSON.parse(raw);
    } catch {
      return conn.send({ t: "error", code: "bad" });
    }
    if (!msg || typeof msg.t !== "string") return conn.send({ t: "error", code: "bad" });
    this.sweep();
    switch (msg.t) {
      case "ping":
        return conn.send({ t: "pong" });
      case "host":
        return this.host(conn);
      case "join":
        return this.join(conn, msg.code);
      default:
        if (RELAY.has(msg.t)) return this.relay(conn, msg);
        return conn.send({ t: "error", code: "bad" });
    }
  }

  async host(conn) {
    if (conn.room) return conn.send({ t: "error", code: "bad" });
    if (this.rooms.size >= MAX_ROOMS) return conn.send({ t: "error", code: "busy" });
    let code;
    do code = randomCode(); while (this.rooms.has(code));
    const room = { code, peers: new Map([[1, conn]]), next: 2, created: this.now() };
    this.rooms.set(code, room);
    conn.room = room;
    conn.id = 1;
    conn.send({ t: "room", code, id: 1, ice: await this.getIce() });
  }

  async join(conn, rawCode) {
    if (conn.room) return conn.send({ t: "error", code: "bad" });
    const code = String(rawCode || "").trim().toUpperCase();
    const room = this.rooms.get(code);
    if (!room) return conn.send({ t: "error", code: "no_room" });
    if (room.peers.size >= MAX_PLAYERS) return conn.send({ t: "error", code: "full" });
    const id = room.next++;
    room.peers.set(id, conn);
    conn.room = room;
    conn.id = id;
    conn.send({ t: "joined", code, id, ice: await this.getIce() });
    for (const [pid, other] of room.peers) {
      if (pid !== id) other.send({ t: "peer", id });
    }
  }

  relay(conn, msg) {
    const room = conn.room;
    if (!room) return conn.send({ t: "error", code: "bad" });
    const target = room.peers.get(Number(msg.to));
    if (!target || target === conn) return;
    const out = { t: msg.t, from: conn.id };
    if (msg.t === "cand") {
      out.media = String(msg.media ?? "");
      out.index = Number(msg.index) || 0;
      out.name = String(msg.name ?? "");
    } else {
      out.sdp = String(msg.sdp ?? "");
    }
    target.send(out);
  }

  close(conn) {
    const room = conn.room;
    if (!room) return;
    room.peers.delete(conn.id);
    conn.room = null;
    if (conn.id === 1) {
      for (const other of room.peers.values()) {
        other.send({ t: "closed" });
        other.room = null;
      }
      this.rooms.delete(room.code);
    } else {
      for (const other of room.peers.values()) other.send({ t: "left", id: conn.id });
    }
  }

  /** Borra salas viejas para que no se acumulen códigos. */
  sweep() {
    const limit = this.now() - ROOM_TTL_MS;
    for (const room of this.rooms.values()) {
      if (room.created < limit) {
        for (const c of room.peers.values()) {
          c.send({ t: "closed" });
          c.room = null;
          try { c.close(); } catch {}
        }
        this.rooms.delete(room.code);
      }
    }
  }
}

function randomCode() {
  const bytes = new Uint8Array(CODE_LEN);
  crypto.getRandomValues(bytes);
  let s = "";
  for (const b of bytes) s += CODE_CHARS[b % CODE_CHARS.length];
  return s;
}

/**
 * Pide credenciales TURN a Cloudflare si hay claves; si no, solo STUN.
 * Las guarda 12 h (duran 24 h).
 */
export function cloudflareIce(keyId, token, fetchFn = fetch) {
  let cache = null;
  let until = 0;
  return async () => {
    if (!keyId || !token) return DEFAULT_ICE;
    if (cache && Date.now() < until) return cache;
    try {
      const res = await fetchFn(
        `https://rtc.live.cloudflare.com/v1/turn/keys/${keyId}/credentials/generate-ice-servers`,
        {
          method: "POST",
          headers: { Authorization: `Bearer ${token}`, "Content-Type": "application/json" },
          body: JSON.stringify({ ttl: 86400 }),
        },
      );
      if (!res.ok) throw new Error(`TURN ${res.status}`);
      const data = await res.json();
      // Los navegadores rechazan el puerto 53; lo sacamos por las dudas.
      cache = (data.iceServers || []).map((s) => ({
        ...s,
        urls: [].concat(s.urls).filter((u) => !/:53(\?|$)/.test(u)),
      }));
      until = Date.now() + 12 * 3600 * 1000;
      return cache;
    } catch (e) {
      console.error("[signal] no pude pedir TURN:", e.message);
      return DEFAULT_ICE;
    }
  };
}

/**
 * Pide credenciales TURN a Metered (plan gratis, sin tarjeta) si hay app y
 * clave; si no, solo STUN. Las guarda 1 h.
 */
export function meteredIce(app, apiKey, fetchFn = fetch) {
  let cache = null;
  let until = 0;
  return async () => {
    if (!app || !apiKey) return DEFAULT_ICE;
    if (cache && Date.now() < until) return cache;
    try {
      const host = String(app).replace(/^https?:\/\//, "").replace(/\.metered\.live.*$/, "");
      const res = await fetchFn(
        `https://${host}.metered.live/api/v1/turn/credentials?apiKey=${encodeURIComponent(apiKey)}`,
      );
      if (!res.ok) throw new Error(`TURN ${res.status}`);
      const data = await res.json();
      const list = Array.isArray(data) ? data : data.iceServers || [];
      cache = list.map((s) => ({
        ...s,
        urls: [].concat(s.urls).filter((u) => !/:53(\?|$)/.test(u)),
      }));
      until = Date.now() + 3600 * 1000;
      return cache;
    } catch (e) {
      console.error("[signal] no pude pedir TURN a Metered:", e.message);
      return DEFAULT_ICE;
    }
  };
}

/** Elige el relevo según las variables: Metered, Cloudflare o solo STUN. */
export function iceFromEnv(env = {}) {
  if (env.METERED_APP && env.METERED_API_KEY) return meteredIce(env.METERED_APP, env.METERED_API_KEY);
  return cloudflareIce(env.TURN_KEY_ID, env.TURN_KEY_API_TOKEN);
}
