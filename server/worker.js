// Servidor de señalización para Cloudflare Workers (plan gratis).
// Todas las salas viven en un único Durable Object llamado "lobby".
// Desplegar: npx wrangler deploy   (ver docs/WEB.md)
import { Hub, cloudflareIce, MAX_MESSAGE } from "./rooms.js";

export default {
  async fetch(request, env) {
    if (request.headers.get("Upgrade") !== "websocket") {
      return new Response("pelotitas signal ok\n");
    }
    const stub = env.LOBBY.get(env.LOBBY.idFromName("lobby"));
    return stub.fetch(request);
  },
};

export class Lobby {
  constructor(state, env) {
    this.hub = new Hub(cloudflareIce(env.TURN_KEY_ID, env.TURN_KEY_API_TOKEN));
  }

  async fetch() {
    const pair = new WebSocketPair();
    const [client, server] = Object.values(pair);
    server.accept();
    const conn = {
      send: (obj) => {
        try { server.send(JSON.stringify(obj)); } catch {}
      },
      close: () => {
        try { server.close(1000, "bye"); } catch {}
      },
    };
    this.hub.open(conn);
    server.addEventListener("message", (ev) => {
      if (typeof ev.data !== "string" || ev.data.length > MAX_MESSAGE) return conn.send({ t: "error", code: "bad" });
      this.hub.message(conn, ev.data).catch((e) => console.error(e));
    });
    const gone = () => this.hub.close(conn);
    server.addEventListener("close", gone);
    server.addEventListener("error", gone);
    return new Response(null, { status: 101, webSocket: client });
  }
}
