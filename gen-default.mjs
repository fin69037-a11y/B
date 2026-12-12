// Mengubah default.lua menjadi modul JS (dipakai sebagai isi awal / tombol reset).
// Jalankan lagi setiap kali default.lua kamu ubah:  npm run gen
import { readFileSync, writeFileSync } from "node:fs";
const lua = readFileSync(new URL("../default.lua", import.meta.url), "utf8");
writeFileSync(
  new URL("../netlify/lib/default.mjs", import.meta.url),
  "// FILE HASIL GENERATE - jangan diedit, ubah default.lua lalu jalankan: npm run gen\n" +
    "export const DEFAULT_LUA = " + JSON.stringify(lua) + ";\n"
);
console.log("OK:", lua.split("\n").length, "baris");
