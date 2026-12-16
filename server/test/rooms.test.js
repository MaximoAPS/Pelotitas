import { test } from "node:test";
import assert from "node:assert/strict";
import { Hub, CODE_LEN, ROOM_TTL_MS } from "../rooms.js";

function fake() {
  const c = { out: [], closed: false };
  c.send = (o) => c.out.push(o);
  c.close = () => (c.closed = true);
  c.last = () => c.out[c.out.length - 1];
  return c;
}

test("crear sala, unirse y reenviar offer/answer/cand", async () => {
  const hub = new Hub(async () => [{ urls: ["stun:x"] }]);
  const a = fake(), b = fake();
  hub.open(a); hub.open(b);
  await hub.message(a, JSON.stringify({ t: "host" }));
  assert.equal(a.last().t, "room");
  assert.equal(a.last().code.length, CODE_LEN);
  assert.deepEqual(a.last().ice, [{ urls: ["stun:x"] }]);
  const code = a.last().code;
  await hub.message(b, JSON.stringify({ t: "join", code: code.toLowerCase() }));
  assert.equal(b.last().t, "joined");
  assert.equal(b.last().id, 2);
  assert.deepEqual(a.last(), { t: "peer", id: 2 });
  await hub.message(a, JSON.stringify({ t: "offer", to: 2, sdp: "S" }));
  assert.deepEqual(b.last(), { t: "offer", from: 1, sdp: "S" });
  await hub.message(b, JSON.stringify({ t: "cand", to: 1, media: "0", index: 0, name: "c", evil: 1 }));
  assert.deepEqual(a.last(), { t: "cand", from: 2, media: "0", index: 0, name: "c" });
});

test("sala llena, código inexistente y mensajes inválidos", async () => {
  const hub = new Hub();
  const a = fake(), b = fake(), c = fake();
  [a, b, c].forEach((x) => hub.open(x));
  await hub.message(a, JSON.stringify({ t: "host" }));
  const code = a.last().code;
  await hub.message(b, JSON.stringify({ t: "join", code }));
  await hub.message(c, JSON.stringify({ t: "join", code }));
  assert.deepEqual(c.last(), { t: "error", code: "full" });
  await hub.message(c, JSON.stringify({ t: "join", code: "zzzzz" }));
  assert.deepEqual(c.last(), { t: "error", code: "no_room" });
  await hub.message(c, "{no es json");
  assert.deepEqual(c.last(), { t: "error", code: "bad" });
  await hub.message(c, "x".repeat(20000));
  assert.deepEqual(c.last(), { t: "error", code: "bad" });
  await hub.message(c, JSON.stringify({ t: "offer", to: 1, sdp: "x" }));
  assert.deepEqual(c.last(), { t: "error", code: "bad" });
});

test("si se va el anfitrión se cierra la sala; si se va el invitado se avisa", async () => {
  const hub = new Hub();
  const a = fake(), b = fake();
  hub.open(a); hub.open(b);
  await hub.message(a, JSON.stringify({ t: "host" }));
  const code = a.last().code;
  await hub.message(b, JSON.stringify({ t: "join", code }));
  hub.close(b);
  assert.deepEqual(a.last(), { t: "left", id: 2 });
  const c = fake(); hub.open(c);
  await hub.message(c, JSON.stringify({ t: "join", code }));
  assert.equal(c.last().id, 3);
  hub.close(a);
  assert.deepEqual(c.last(), { t: "closed" });
  assert.equal(hub.rooms.size, 0);
});

test("las salas viejas se borran", async () => {
  let t = 0;
  const hub = new Hub(undefined, () => t);
  const a = fake(); hub.open(a);
  await hub.message(a, JSON.stringify({ t: "host" }));
  t = ROOM_TTL_MS + 1;
  await hub.message(fake(), JSON.stringify({ t: "ping" }));
  assert.equal(hub.rooms.size, 0);
  assert.ok(a.closed);
});

test("Metered: pide credenciales con la app y la clave, y cae a STUN si falla", async () => {
  const { meteredIce, DEFAULT_ICE } = await import("../rooms.js");
  let url = "";
  const ok = meteredIce("pelotitas", "k y", async (u) => {
    url = u;
    return { ok: true, json: async () => [{ urls: "turn:a:80", username: "u", credential: "c" }, { urls: ["turn:b:53", "turn:b:443"] }] };
  });
  const ice = await ok();
  assert.equal(url, "https://pelotitas.metered.live/api/v1/turn/credentials?apiKey=k%20y");
  assert.deepEqual(ice, [{ urls: ["turn:a:80"], username: "u", credential: "c" }, { urls: ["turn:b:443"] }]);
  const bad = meteredIce("x", "y", async () => ({ ok: false, status: 401 }));
  assert.deepEqual(await bad(), DEFAULT_ICE);
  assert.deepEqual(await meteredIce("", "")(), DEFAULT_ICE);
});
