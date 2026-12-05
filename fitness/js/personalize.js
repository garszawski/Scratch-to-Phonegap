// Accentkleur en gym-herinneringen (zelfde opties en teksten als de iOS-app).

import { state } from './store.js';
import { todayKey, parseKey } from './util.js';

export const ACCENTS = [
  { key: 'red', name: 'Rood', hex: '#ff3b30' },
  { key: 'blue', name: 'Blauw', hex: '#0a84ff' },
  { key: 'green', name: 'Groen', hex: '#30d158' },
  { key: 'purple', name: 'Paars', hex: '#bf5af2' },
  { key: 'orange', name: 'Oranje', hex: '#ff9f0a' },
  { key: 'pink', name: 'Roze', hex: '#ff375f' },
  { key: 'gold', name: 'Goud', hex: '#ffcc00' },
  { key: 'teal', name: 'IJsblauw', hex: '#64d2ff' },
];

function rgba(hex, a) {
  const n = parseInt(hex.slice(1), 16);
  return `rgba(${(n >> 16) & 255}, ${(n >> 8) & 255}, ${n & 255}, ${a})`;
}

/** Zet de accentkleur in de hele interface en het tab-icoon. */
export function applyAccent(key) {
  const a = ACCENTS.find((x) => x.key === key) || ACCENTS[0];
  const root = document.documentElement.style;
  root.setProperty('--accent', a.hex);
  root.setProperty('--accent-soft', rgba(a.hex, 0.16));
  ['--series-1', '--series-2', '--series-3', '--good', '--warning', '--critical'].forEach((v) => root.setProperty(v, a.hex));
  // lichte kleuren (goud, ijsblauw) krijgen donkere tekst op knoppen
  root.setProperty('--accent-ink', ['gold', 'teal', 'green', 'orange'].includes(a.key) ? '#000000' : '#ffffff');
  const fav = document.getElementById('favicon');
  if (fav) fav.href = `icons/logo-${a.key}.png`;
}

export const GYM_DAYS = [['M', 1], ['D', 2], ['W', 3], ['D', 4], ['V', 5], ['Z', 6], ['Z', 0]]; // JS: 0 = zondag

export const GYM_MESSAGES = [
  ['Evolutie roept', '{naam}, stap 4 van 4 wacht op je. Skinny-jij heeft al afscheid genomen.'],
  ['Gymtijd', 'Je spieren hebben dit bericht zelf getypt. Ze missen je.'],
  ['Breaking news', '100 kg voelt zich eenzaam in de gym. Ga hem gezelschap houden.'],
  ['Je bank belt', 'Niet die in de woonkamer. De bench press. Hij vraagt waar je blijft.'],
  ['Plot twist', 'Excuses verbranden 0 kcal. Sets wel. Tijd voor de gym, {naam}.'],
  ['Shirt-update', 'Je T-shirts zitten nog te ruim. Dat lossen we vandaag op.'],
  ['Level up beschikbaar', 'Je volgende niveau ligt klaar. Alleen jij kunt hem ophalen.'],
  ['Je spiegel heeft feedback', 'Hij vraagt om een nieuwe versie van jou. Release vandaag om {tijd}.'],
  ['Blokweek-proof', '30 minuten trainen = scherper studeren. Wetenschap, geen excuus.'],
  ['De dumbbells: "hallo?"', 'Ze liggen klaar. Ze oordelen niet. Ze wachten gewoon.'],
  ['Missie van vandaag', '1 rep meer dan vorige keer. Dat is alles. Go.'],
  ['Gains in de wachtrij', 'Ze worden pas geleverd als jij komt opdagen, {naam}.'],
  ['{naam} vs. de bank', 'De bank wint elke keer dat je blijft zitten. Sta op.'],
  ['Proteïne: check', 'De kip is gaar, de kwark staat koud. Nu nog het ijzer.'],
  ['Tijd om breed te worden', 'Niemand werd ooit breder van scrollen. Telefoon weg, schoenen aan.'],
  ["Gym o'clock", 'Toekomstige-jij staat al in double-biceps-pose. Haal hem in.'],
  ['Leg day?', 'Je weet het antwoord al. Geen ontsnapping.'],
  ['Bericht van je 1RM', 'Ik ben nog niet verslagen. Kom het maar proberen.'],
  ['Rustdag voorbij', 'Je spieren zijn hersteld en klaar voor ronde 2. Jij ook?'],
  ['Main character energy', 'Vandaag is de montage-scène. Muziek aan, naar de gym.'],
];

/** Herinnering voor vandaag (of null): alleen op een gymdag waarop je nog niet trainde. */
export function todaysGymReminder() {
  const p = state.profile;
  if (!p.gymReminders || !Array.isArray(p.gymDays) || !p.gymDays.length) return null;
  const today = todayKey();
  if (!p.gymDays.includes(parseKey(today).getDay())) return null;
  if (state.workouts.some((w) => w.date === today)) return null;
  const seed = today.split('-').reduce((n, x) => n * 31 + Number(x), 7);
  const [title, body] = GYM_MESSAGES[seed % GYM_MESSAGES.length];
  const name = (p.name || '').trim() || 'Kampioen';
  const fill = (t) => t.replace('{naam}', name).replace('{tijd}', p.gymTime || '18:00');
  return { title: fill(title), body: fill(body), time: p.gymTime || '18:00' };
}
