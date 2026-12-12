// Servidor de señalización para Node (Render, Fly, una PC propia...).
//   npm install && npm start          (puerto en PORT, por defecto 8787)
// Variables opcionales para TURN de Cloudflare: TURN_KEY_ID y TURN_KEY_API_TOKEN.
import http from "node:http";
import { WebSocketServer } from "ws";
import { Hub, cloudflareIce, MAX_MESSAGE } from "./rooms.js";

const port = Number(process.env.PORT || 8787);
const hub = new Hub(cloudflareIce(process.env.TURN_KEY_ID, process.env.TURN_KEY_API_TOKEN));

const server = http.createServer((req, res) => {
  res.writeHead(200, { "Content-Type": "text/plain" });
  res.end(`pelotitas signal ok, salas: ${hub.rooms.size}\n`);
});
const wss = new WebSocketServer({ server, maxPayload: MAX_MESSAGE });

wss.on("connection", (ws) => {
  const conn = {
    send: (obj) => ws.readyState === ws.OPEN && ws.send(JSON.stringify(obj)),
    close: () => ws.close(),
  };
  hub.open(conn);
  ws.isAlive = true;
  ws.on("pong", () => (ws.isAlive = true));
  ws.on("message", (data, isBinary) => {
    if (isBinary) return conn.send({ t: "error", code: "bad" });
    hub.message(conn, data.toString()).catch((e) => console.error(e));
  });
  ws.on("close", () => hub.close(conn));
  ws.on("error", () => {});
});

// Corta conexiones colgadas.
const beat = setInterval(() => {
  for (const ws of wss.clients) {
    if (!ws.isAlive) ws.terminate();
    else {
      ws.isAlive = false;
      ws.ping();
    }
  }
}, 30000);
wss.on("close", () => clearInterval(beat));

server.listen(port, () => console.log(`[signal] escuchando en ${port}`));
