// Manda los avisos al móvil de los trabajadores (Web Push).
// Solo funciona con la clave de administrador: la comprueba la base de datos.
import webpush from "npm:web-push@3.6.7";

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_ANON_KEY") || "sb_publishable_vRDS7VFn_SgGcrERgLNYvQ_nz9pbkPD";
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const out = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

async function rpc(fn: string, args: unknown) {
  const h: Record<string, string> = { apikey: KEY, "Content-Type": "application/json" };
  if (KEY.startsWith("eyJ")) h.Authorization = "Bearer " + KEY;
  const r = await fetch(`${URL_}/rest/v1/rpc/${fn}`, { method: "POST", headers: h, body: JSON.stringify(args) });
  if (!r.ok) throw new Error(fn + " " + r.status);
  return r.json();
}

const TEXTOS: Record<string, { t: string; b: string }> = {
  horario: { t: "Tu horario ha cambiado", b: "Abre Mi horario para ver los cambios." },
  solicitud: { t: "Tu solicitud tiene respuesta", b: "Abre Mi horario para verla." },
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return out({ error: "método" }, 405);
  let clave = "", tokens: string[] = [], tipo = "horario";
  try {
    const j = await req.json();
    clave = String(j.clave || ""); tipo = TEXTOS[j.tipo] ? j.tipo : "horario";
    tokens = Array.isArray(j.tokens) ? j.tokens.filter((t: unknown) => typeof t === "string" && /^[0-9a-f]{64}$/.test(t)).slice(0, 500) : [];
  } catch { return out({ error: "datos" }, 400); }
  if (!clave) return out({ error: "clave" }, 403);
  let vapid: { pub: string; priv: string }, subs: { endpoint: string; sub: webpush.PushSubscription }[];
  try {
    vapid = await rpc("admin_vapid", { p_clave: clave });
    subs = tokens.length ? await rpc("admin_avisos_destinos", { p_clave: clave, p_tokens: tokens }) : [];
  } catch { return out({ error: "clave" }, 403); }
  if (!vapid?.pub || !vapid?.priv) return out({ error: "sin claves de envío" }, 500);
  webpush.setVapidDetails("mailto:ediyandier@gmail.com", vapid.pub, vapid.priv);
  const body = JSON.stringify({ ...TEXTOS[tipo], tag: "mh-" + tipo });
  let enviados = 0; const caducados: string[] = [], fallos: number[] = [];
  await Promise.all(subs.map(async (s) => {
    try { await webpush.sendNotification(s.sub, body, { TTL: 86400, urgency: "normal" }); enviados++; }
    catch (e) { const c = (e as { statusCode?: number }).statusCode || 0; if (c === 404 || c === 410) caducados.push(s.endpoint); else fallos.push(c); }
  }));
  if (caducados.length) { try { await rpc("admin_borrar_avisos", { p_clave: clave, p_endpoints: caducados }); } catch { /* sin importancia */ } }
  return out({ enviados, caducados: caducados.length, fallos });
});
