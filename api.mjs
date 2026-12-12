import { createHash, timingSafeEqual } from "node:crypto";
import { store, readCurrent } from "../lib/store.mjs";

const MAX_BYTES = 2 * 1024 * 1024; // batas ukuran script 2 MB
const KEEP_HISTORY = 30;           // jumlah versi lama yang disimpan

const json = (data, status = 200) =>
  new Response(JSON.stringify(data), {
    status,
    headers: { "content-type": "application/json; charset=utf-8", "cache-control": "no-store" },
  });

const sha = (s) => createHash("sha256").update(String(s)).digest();

function authed(req) {
  const real = process.env.ADMIN_PASSWORD;
  if (!real) return "no-password";
  const given = req.headers.get("x-admin-password") || "";
  return timingSafeEqual(sha(given), sha(real)) ? "ok" : "bad";
}

async function readMeta(s) {
  try { return JSON.parse((await s.get("meta")) || "null") || { version: 0, updatedAt: null }; }
  catch { return { version: 0, updatedAt: null }; }
}

async function pushHistory(s, code) {
  if (code == null) return;
  await s.set(`history/${String(Date.now()).padStart(15, "0")}`, code);
  const { blobs } = await s.list({ prefix: "history/" });
  const keys = blobs.map((b) => b.key).sort();
  for (const k of keys.slice(0, Math.max(0, keys.length - KEEP_HISTORY))) await s.delete(k);
}

async function saveCode(s, code) {
  const { DEFAULT_LUA } = await import("../lib/default.mjs");
  const prev = (await s.get("current")) ?? DEFAULT_LUA; // simpan versi bawaan juga di riwayat
  if (prev !== code) await pushHistory(s, prev);
  await s.set("current", code);
  const meta = await readMeta(s);
  const next = { version: meta.version + 1, updatedAt: new Date().toISOString() };
  await s.set("meta", JSON.stringify(next));
  return next;
}

const info = (code, meta) => ({
  version: meta.version,
  updatedAt: meta.updatedAt,
  bytes: Buffer.byteLength(code),
  lines: code.split("\n").length,
});

export default async (req) => {
  const path = new URL(req.url).pathname.replace(/^\/api/, "").replace(/\/+$/, "") || "/";
  const s = store();

  // ---- publik ----
  if (req.method === "GET" && path === "/info") {
    return json(info(await readCurrent(s), await readMeta(s)));
  }

  // ---- khusus admin ----
  const a = authed(req);
  if (a === "no-password")
    return json({ error: "ADMIN_PASSWORD belum diatur di Netlify (Site configuration > Environment variables)." }, 500);
  if (a === "bad") {
    await new Promise((r) => setTimeout(r, 600)); // pelan-pelan supaya sulit ditebak
    return json({ error: "Password salah." }, 401);
  }

  if (req.method === "POST" && path === "/login") return json({ ok: true });

  if (req.method === "GET" && path === "/script") {
    const code = await readCurrent(s);
    return json({ code, ...info(code, await readMeta(s)) });
  }

  if (req.method === "PUT" && path === "/script") {
    let body;
    try { body = await req.json(); } catch { return json({ error: "Body bukan JSON." }, 400); }
    if (typeof body.code !== "string") return json({ error: "Field 'code' wajib berupa teks." }, 400);
    if (!body.code.trim()) return json({ error: "Script kosong tidak disimpan." }, 400);
    if (Buffer.byteLength(body.code) > MAX_BYTES) return json({ error: "Script terlalu besar (maks 2 MB)." }, 413);
    const meta = await saveCode(s, body.code);
    return json({ ok: true, ...info(body.code, meta) });
  }

  if (req.method === "POST" && path === "/reset") {
    const { DEFAULT_LUA } = await import("../lib/default.mjs");
    const meta = await saveCode(s, DEFAULT_LUA);
    return json({ ok: true, code: DEFAULT_LUA, ...info(DEFAULT_LUA, meta) });
  }

  if (req.method === "GET" && path === "/history") {
    const { blobs } = await s.list({ prefix: "history/" });
    const items = blobs
      .map((b) => b.key.slice(8))
      .sort()
      .reverse()
      .map((id) => ({ id, savedAt: new Date(Number(id)).toISOString() }));
    return json({ items });
  }

  const m = path.match(/^\/history\/(\d{15})$/);
  if (req.method === "GET" && m) {
    const code = await s.get(`history/${m[1]}`);
    if (code === null) return json({ error: "Versi tidak ditemukan." }, 404);
    return json({ code });
  }

  return json({ error: "Tidak ditemukan." }, 404);
};

export const config = { path: "/api/*" };
