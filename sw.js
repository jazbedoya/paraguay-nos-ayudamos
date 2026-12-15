/* Paraguay Nos Ayudamos: modo sin conexión.
   Cambiá VERSION cada vez que publiques una nueva versión de index.html. */
const VERSION = 'pna-v10-2026-12-15';
const SHELL = ['./', './index.html', './manifest.webmanifest', './icon.svg', './icon-192.png', './icon-512.png'];

self.addEventListener('install', (e) => {
  e.waitUntil(caches.open(VERSION).then((c) => c.addAll(SHELL)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', (e) => {
  e.waitUntil(caches.keys().then((ks) => Promise.all(ks.filter((k) => k !== VERSION).map((k) => caches.delete(k)))).then(() => self.clients.claim()));
});
self.addEventListener('fetch', (e) => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  // La app pide primero a la red para tener la última versión; sin señal usa la copia guardada.
  if (url.origin !== location.origin && req.mode === 'navigate') return;
  // El panel de moderación nunca se guarda ni reemplaza la copia de la app.
  if (url.origin === location.origin && url.pathname.endsWith('/admin.html')) return;
  if (req.mode === 'navigate' || (url.origin === location.origin && url.pathname.endsWith('.html'))) {
    e.respondWith(fetch(req).then((r) => { if (r.ok) { const copy = r.clone(); caches.open(VERSION).then((c) => c.put('./index.html', copy)); } return r; })
      .catch(() => caches.match('./index.html')));
    return;
  }
  // Los datos en vivo (/api/datos, Supabase) nunca se guardan aquí: la app los guarda aparte.
  if (url.pathname.startsWith('/api/')) return;
  // Archivos propios y la librería del mapa: copia guardada primero.
  if (url.origin === location.origin || url.hostname === 'cdnjs.cloudflare.com') {
    e.respondWith(caches.match(req).then((hit) => hit || fetch(req).then((r) => {
      if (r.ok) { const copy = r.clone(); caches.open(VERSION).then((c) => c.put(req, copy)); }
      return r;
    })));
  }
  // Los datos los guarda la app en el teléfono; los mosaicos del mapa no se guardan.
});
