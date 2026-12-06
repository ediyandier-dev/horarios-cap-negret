// Manda los avisos al móvil de los trabajadores (Web Push).
// Solo funciona con la clave de administrador: la comprueba la base de datos.
import webpush from "npm:web-push@3.6.7";

const URL_ = Deno.env.get("SUPABASE_URL")!;
const KEY = Deno.env.get("SUPABASE_ANON_KEY") || "sb_publishable_vRDS7VFn_SgGcrERgLNYvQ_nz9pbkPD";
const SRV = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
const CORS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const out = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { ...CORS, "Content-Type": "application/json" } });

async function rpc(fn: string, args: unknown, key = KEY) {
  const h: Record<string, string> = { apikey: key, "Content-Type": "application/json" };
  if (key.startsWith("eyJ")) h.Authorization = "Bearer " + key;
  const r = await fetch(`${URL_}/rest/v1/rpc/${fn}`, { method: "POST", headers: h, body: JSON.stringify(args) });
  if (!r.ok) throw new Error(fn + " " + r.status);
  return r.json();
}

const TIPOS: Record<string, string> = { libre: "Día libre", cambio: "Cambio de horario", vac: "Vacaciones" };
type Sub = { endpoint: string; sub: webpush.PushSubscription };

async function mandar(subs: Sub[], vapid: { pub: string; priv: string }, payload: unknown) {
  webpush.setVapidDetails("mailto:ediyandier@gmail.com", vapid.pub, vapid.priv);
  const body = JSON.stringify(payload);
  let enviados = 0; const caducados: string[] = [], fallos: number[] = [];
  await Promise.all(subs.map(async (s) => {
    try { await webpush.sendNotification(s.sub, body, { TTL: 86400, urgency: "normal" }); enviados++; }
    catch (e) { const c = (e as { statusCode?: number }).statusCode || 0; if (c === 404 || c === 410) caducados.push(s.endpoint); else fallos.push(c); }
  }));
  return { enviados, caducados, fallos };
}

// Un trabajador acaba de mandar una solicitud: avisar al administrador (solo si de verdad hay una solicitud nueva sin avisar)
async function nueva(token: string) {
  if (!/^[0-9a-f]{64}$/.test(token)) return out({ enviados: 0 });
  if (!SRV) { console.error("falta SUPABASE_SERVICE_ROLE_KEY"); return out({ enviados: 0, motivo: "sin_clave_interna" }); }
  let r: { sols: { nombre: string; tipo: string }[]; subs: Sub[]; vapid?: { pub: string; priv: string } };
  try { r = await rpc("sistema_aviso_nueva", { p_token: token }, SRV); } catch (e) { console.error(String(e)); return out({ enviados: 0, motivo: "rpc" }); }
  if (!r.sols.length || !r.subs.length || !r.vapid?.priv) return out({ enviados: 0 });
  const s = r.sols[0];
  const b = r.sols.length === 1 ? `${s.nombre} · ${TIPOS[s.tipo] || s.tipo}` : `${s.nombre} · ${r.sols.length} solicitudes`;
  const res = await mandar(r.subs, r.vapid, { t: "Nueva solicitud", b, tag: "hcn-sol", url: "./#sol" });
  if (res.caducados.length) { try { await rpc("sistema_borrar_avisos", { p_endpoints: res.caducados }, SRV); } catch { /* */ } }
  return out({ enviados: res.enviados });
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
    if (j.tipo === "nueva") return await nueva(String(j.token || ""));
    clave = String(j.clave || ""); tipo = TEXTOS[j.tipo] ? j.tipo : "horario";
    tokens = Array.isArray(j.tokens) ? j.tokens.filter((t: unknown) => typeof t === "string" && /^[0-9a-f]{64}$/.test(t)).slice(0, 500) : [];
  } catch { return out({ error: "datos" }, 400); }
  if (!clave) return out({ error: "clave" }, 403);
  let vapid: { pub: string; priv: string }, subs: Sub[];
  try {
    vapid = await rpc("admin_vapid", { p_clave: clave });
    subs = tokens.length ? await rpc("admin_avisos_destinos", { p_clave: clave, p_tokens: tokens }) : [];
  } catch { return out({ error: "clave" }, 403); }
  if (!vapid?.pub || !vapid?.priv) return out({ error: "sin claves de envío" }, 500);
  const { enviados, caducados, fallos } = await mandar(subs, vapid, { ...TEXTOS[tipo], tag: "mh-" + tipo });
  if (caducados.length) { try { await rpc("admin_borrar_avisos", { p_clave: clave, p_endpoints: caducados }); } catch { /* sin importancia */ } }
  return out({ enviados, caducados: caducados.length, fallos });
});
