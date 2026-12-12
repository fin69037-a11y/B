import { store, readCurrent } from "../lib/store.mjs";

// URL untuk loadstring:  https://NAMA-SITUS.netlify.app/raw
export default async () => {
  const code = await readCurrent(store());
  return new Response(code, {
    headers: {
      "content-type": "text/plain; charset=utf-8",
      "cache-control": "no-store, max-age=0",
      "access-control-allow-origin": "*",
      "x-content-type-options": "nosniff",
    },
  });
};

export const config = { path: ["/raw", "/script.lua"] };
