import { getStore } from "@netlify/blobs";

// Penyimpanan Lua. Di Netlify memakai Netlify Blobs.
// VPANEL_LOCAL=1 hanya untuk tes di komputer (memori sementara).
const mem = new Map();
const memStore = {
  async get(k) { return mem.has(k) ? mem.get(k) : null; },
  async set(k, v) { mem.set(k, v); },
  async delete(k) { mem.delete(k); },
  async list({ prefix = "" } = {}) {
    return { blobs: [...mem.keys()].filter((k) => k.startsWith(prefix)).map((key) => ({ key })) };
  },
};

export function store() {
  if (process.env.VPANEL_LOCAL === "1") return memStore;
  return getStore({ name: "vpanel", consistency: "strong" });
}

export async function readCurrent(s) {
  const { DEFAULT_LUA } = await import("./default.mjs");
  const code = await s.get("current");
  return code ?? DEFAULT_LUA;
}
