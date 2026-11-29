// Open Food Facts: gratis, open voedingsdatabase (ODbL-licentie), geen API-sleutel nodig.
// https://world.openfoodfacts.org  – barcode-opzoeken en zoeken op naam.

const FIELDS = 'code,product_name,product_name_nl,generic_name_nl,brands,nutriments,serving_size,serving_quantity,image_front_small_url,image_small_url';

/** Zet een Open Food Facts-product om naar het eigen productformaat. Geeft null als voedingswaarden ontbreken. */
export function normalizeProduct(p) {
  if (!p) return null;
  const n = p.nutriments || {};
  let kcal = num(n['energy-kcal_100g']);
  if (kcal == null && n['energy-kj_100g'] != null) kcal = num(n['energy-kj_100g']) / 4.184;
  if (kcal == null && n.energy_100g != null) kcal = num(n.energy_100g) / 4.184; // energy_100g is in kJ
  if (kcal == null) return null;
  const name = (p.product_name_nl || p.product_name || p.generic_name_nl || '').trim();
  if (!name) return null;
  const brands = Array.isArray(p.brands) ? p.brands.join(', ') : (p.brands || '');
  const servingG = num(p.serving_quantity);
  return {
    id: 'off:' + p.code,
    name,
    brand: brands.split(',')[0].trim(),
    barcode: String(p.code || ''),
    emoji: '🛒',
    image: p.image_front_small_url || p.image_small_url || '',
    per100: {
      kcal: Math.round(kcal),
      p: round1(num(n.proteins_100g) ?? 0),
      c: round1(num(n.carbohydrates_100g) ?? 0),
      f: round1(num(n.fat_100g) ?? 0),
    },
    serving: servingG && servingG > 0 && servingG < 2000 ? { label: '1 portie', g: Math.round(servingG) } : null,
    source: 'off',
  };
}

function num(v) {
  if (v == null || v === '') return null;
  const n = Number(String(v).replace(',', '.'));
  return Number.isFinite(n) ? n : null;
}
function round1(n) {
  return Math.round(n * 10) / 10;
}

async function getJSON(url, { timeout = 12000 } = {}) {
  const ctrl = new AbortController();
  const t = setTimeout(() => ctrl.abort(), timeout);
  try {
    const res = await fetch(url, { signal: ctrl.signal, headers: { Accept: 'application/json' } });
    if (!res.ok) throw new Error('HTTP ' + res.status);
    return await res.json();
  } finally {
    clearTimeout(t);
  }
}

/** Product opzoeken via barcode. Geeft { product, raw } of null als niet gevonden. */
export async function lookupBarcode(code) {
  const clean = String(code).replace(/\D/g, '');
  if (!clean) return null;
  const data = await getJSON(`https://world.openfoodfacts.org/api/v2/product/${clean}.json?fields=${FIELDS}`);
  if (!data || data.status !== 1 || !data.product) return null;
  const raw = { ...data.product, code: data.product.code || clean };
  return { product: normalizeProduct(raw), raw };
}

/** Zoeken op naam. Probeert eerst de snelle zoekdienst, valt terug op de klassieke zoek-API. */
export async function searchProducts(query, { pageSize = 25 } = {}) {
  const q = encodeURIComponent(query.trim());
  if (!q) return [];
  const seen = new Set();
  const pick = (list) =>
    (list || [])
      .map(normalizeProduct)
      .filter((p) => p && !seen.has(p.id) && seen.add(p.id));

  try {
    const data = await getJSON(`https://search.openfoodfacts.org/search?q=${q}&page_size=${pageSize}&langs=nl,en&fields=${FIELDS}`, { timeout: 8000 });
    const hits = pick(data.hits || data.products);
    if (hits.length) return hits;
  } catch (err) {
    console.warn('search.openfoodfacts.org niet bereikbaar, val terug', err);
  }
  const data = await getJSON(
    `https://world.openfoodfacts.org/cgi/search.pl?search_terms=${q}&search_simple=1&action=process&json=1&page_size=${pageSize}&lc=nl&fields=${FIELDS}`
  );
  return pick(data.products);
}
