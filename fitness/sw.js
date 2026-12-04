// Service worker: bewaart de app op het toestel zodat hij ook offline opent.
// Strategie "stale-while-revalidate": de app start meteen uit de cache en haalt
// op de achtergrond de nieuwste versie op (zichtbaar bij de volgende keer openen).
// Pas je bestanden aan? Verhoog dan VERSION zodat oude caches worden opgeruimd.

const VERSION = 'fitlog-v6';
const PRECACHE = [
  './',
  './index.html',
  './manifest.webmanifest',
  './css/app.css',
  './js/app.js',
  './js/util.js',
  './js/store.js',
  './js/ui.js',
  './js/charts.js',
  './js/nutrition.js',
  './js/progression.js',
  './js/personalize.js',
  './js/off.js',
  './js/scanner.js',
  './js/data/exercises.js',
  './js/data/foods.js',
  './js/data/myschema.js',
  './js/views/today.js',
  './js/views/training.js',
  './js/views/food.js',
  './js/views/progress.js',
  './js/views/profile.js',
  './js/views/shopping.js',
  './icons/logo-red.png',
  './icons/icon-192.png',
  './icons/apple-touch-icon.png',
];

self.addEventListener('install', (event) => {
  event.waitUntil(caches.open(VERSION).then((cache) => cache.addAll(PRECACHE)));
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((k) => k !== VERSION).map((k) => caches.delete(k)))).then(() => self.clients.claim())
  );
});

self.addEventListener('message', (event) => {
  if (event.data === 'skipWaiting') self.skipWaiting();
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  const url = new URL(req.url);
  // Alleen eigen bestanden; Open Food Facts e.d. gaan rechtstreeks naar internet.
  if (req.method !== 'GET' || url.origin !== self.location.origin) return;

  event.respondWith(
    caches.open(VERSION).then(async (cache) => {
      const cached = await cache.match(req, { ignoreSearch: true });
      const network = fetch(req)
        .then((res) => {
          if (res && res.ok && res.type === 'basic') cache.put(req, res.clone());
          return res;
        })
        .catch(() => null);
      if (cached) {
        event.waitUntil(network);
        return cached;
      }
      const res = await network;
      if (res) return res;
      // Offline en niet in cache: geef bij navigatie de app-pagina terug.
      if (req.mode === 'navigate') return (await cache.match('./index.html')) || Response.error();
      return Response.error();
    })
  );
});
