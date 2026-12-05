// Kleine hulpfuncties: datums, opmaak, escaping.

/** Escape tekst voor veilig gebruik in HTML (namen uit Open Food Facts, eigen invoer, ...). */
export function esc(value) {
  return String(value ?? '')
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&#39;');
}

export function uid() {
  return Date.now().toString(36) + Math.random().toString(36).slice(2, 8);
}

// ---------- datums (lokale tijd, formaat JJJJ-MM-DD) ----------
const pad = (n) => String(n).padStart(2, '0');

export function dateKey(d = new Date()) {
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`;
}
export function todayKey() {
  return dateKey(new Date());
}
export function parseKey(key) {
  const [y, m, d] = key.split('-').map(Number);
  return new Date(y, m - 1, d);
}
export function addDays(key, n) {
  const d = parseKey(key);
  d.setDate(d.getDate() + n);
  return dateKey(d);
}
export function daysBetween(a, b) {
  return Math.round((parseKey(b) - parseKey(a)) / 86400000);
}
/** Maandag van de week waarin `key` valt. */
export function weekStart(key) {
  const d = parseKey(key);
  const day = (d.getDay() + 6) % 7; // ma = 0
  d.setDate(d.getDate() - day);
  return dateKey(d);
}

const DAYS = ['zondag', 'maandag', 'dinsdag', 'woensdag', 'donderdag', 'vrijdag', 'zaterdag'];
const MONTHS = ['januari', 'februari', 'maart', 'april', 'mei', 'juni', 'juli', 'augustus', 'september', 'oktober', 'november', 'december'];
const MONTHS_SHORT = ['jan', 'feb', 'mrt', 'apr', 'mei', 'jun', 'jul', 'aug', 'sep', 'okt', 'nov', 'dec'];

export function fmtDateLong(key) {
  const d = parseKey(key);
  return `${DAYS[d.getDay()]} ${d.getDate()} ${MONTHS[d.getMonth()]}`;
}
export function fmtDateShort(key) {
  const d = parseKey(key);
  return `${d.getDate()} ${MONTHS_SHORT[d.getMonth()]}`;
}
export function fmtDateRelative(key) {
  const diff = daysBetween(key, todayKey());
  if (diff === 0) return 'Vandaag';
  if (diff === 1) return 'Gisteren';
  if (diff === -1) return 'Morgen';
  if (diff > 1 && diff < 7) return cap(DAYS[parseKey(key).getDay()]);
  const d = parseKey(key);
  const sameYear = d.getFullYear() === new Date().getFullYear();
  return `${d.getDate()} ${MONTHS_SHORT[d.getMonth()]}${sameYear ? '' : ' ' + d.getFullYear()}`;
}
export function cap(s) {
  return s.charAt(0).toUpperCase() + s.slice(1);
}

export function fmtDuration(ms) {
  const totalMin = Math.max(0, Math.round(ms / 60000));
  const h = Math.floor(totalMin / 60);
  const m = totalMin % 60;
  return h ? `${h} u ${m} min` : `${m} min`;
}
export function fmtClock(sec) {
  sec = Math.max(0, Math.round(sec));
  const h = Math.floor(sec / 3600);
  const m = Math.floor((sec % 3600) / 60);
  const s = sec % 60;
  return h ? `${h}:${pad(m)}:${pad(s)}` : `${m}:${pad(s)}`;
}

// ---------- getallen ----------
const nf0 = new Intl.NumberFormat('nl-NL', { maximumFractionDigits: 0 });
const nf1 = new Intl.NumberFormat('nl-NL', { maximumFractionDigits: 1 });

export function fmt(n, digits = 0) {
  if (n == null || Number.isNaN(n)) return '–';
  return digits ? nf1.format(n) : nf0.format(n);
}
/** Kilogrammen: 1 decimaal als nodig (80 / 80,5). */
export function fmtKg(n) {
  if (n == null || Number.isNaN(n)) return '–';
  return nf1.format(Math.round(n * 10) / 10);
}
/** Grote getallen compact: 12.400 → 12,4K */
export function fmtCompact(n) {
  if (Math.abs(n) >= 10000) return nf1.format(n / 1000) + 'K';
  return nf0.format(n);
}
/** Leest een getal uit een invoerveld en accepteert zowel komma als punt. */
export function num(value) {
  if (typeof value === 'number') return value;
  if (value == null) return NaN;
  const s = String(value).trim().replace(',', '.');
  if (s === '') return NaN;
  return Number(s);
}
export function clamp(n, min, max) {
  return Math.min(max, Math.max(min, n));
}
export function round1(n) {
  return Math.round(n * 10) / 10;
}
export function sum(arr, fn = (x) => x) {
  return arr.reduce((acc, x) => acc + (Number(fn(x)) || 0), 0);
}

export function debounce(fn, ms = 300) {
  let t;
  return (...args) => {
    clearTimeout(t);
    t = setTimeout(() => fn(...args), ms);
  };
}

export const isIOS = () =>
  /iphone|ipad|ipod/i.test(navigator.userAgent) ||
  (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

export const isStandalone = () =>
  window.matchMedia('(display-mode: standalone)').matches || window.navigator.standalone === true;
