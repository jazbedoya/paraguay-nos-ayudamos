/**
 * Cloudflare Pages Function: GET /api/datos
 * Sirve los datos públicos desde la caché de Cloudflare durante 60 segundos.
 * Aunque miles de personas abran la app a la vez, Supabase recibe cerca de una consulta
 * por minuto en cada centro de datos de Cloudflare.
 *
 * Configurar en Cloudflare Pages > Settings > Environment variables:
 *   SUPABASE_URL       https://xxxx.supabase.co
 *   SUPABASE_KEY       la clave publicable (sb_publishable_...)
 * Y en index.html: CONFIG.DATA_URL = '/api/datos'
 */
export async function onRequestGet({ request, env, waitUntil }) {
  const cache = caches.default;
  const key = new Request(new URL('/api/datos', request.url).toString(), { method: 'GET' });
  const hit = await cache.match(key);
  if (hit) return hit;

  let origen;
  try {
    const headers = { apikey: env.SUPABASE_KEY };
    if (/^eyJ/.test(env.SUPABASE_KEY)) headers.Authorization = 'Bearer ' + env.SUPABASE_KEY;  // clave antigua (JWT)
    origen = await fetch(env.SUPABASE_URL + '/rest/v1/rpc/datos_publicos', { headers });
  } catch (e) {
    return new Response('{"error":"origen"}', { status: 502, headers: { 'content-type': 'application/json' } });
  }
  if (!origen.ok) {
    return new Response('{"error":"origen"}', { status: 502, headers: { 'content-type': 'application/json' } });
  }
  const res = new Response(await origen.text(), {
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'public, max-age=60, s-maxage=60'
    }
  });
  waitUntil(cache.put(key, res.clone()));
  return res;
}
