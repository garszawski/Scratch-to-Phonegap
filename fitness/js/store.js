// Centrale opslag. Alles staat lokaal op het toestel (localStorage):
// geen account, geen server. Met Profiel → Back-up kun je exporteren/importeren.

import { EXERCISES, DEFAULT_TEMPLATES } from './data/exercises.js';
import { BASE_FOODS } from './data/foods.js';
import { todayKey, addDays, uid, sum, round1 } from './util.js';
import { importSchema } from './data/myschema.js';

const KEY = 'fitlog.v1';
const SCHEMA_VERSION = 1;

function defaultState() {
  return {
    version: SCHEMA_VERSION,
    createdAt: Date.now(),
    profile: {
      name: '',
      sex: 'm', // 'm' | 'v'
      birthYear: 1995,
      heightCm: 178,
      weightKg: 78, // startwaarde; daarna telt de laatste weging
      activity: 1.55,
      goal: 'maintain', // 'lose' | 'lose-slow' | 'maintain' | 'gain'
      goalWeightKg: null,
      weeklyWorkouts: 3,
      restSec: 90,
      theme: 'auto',
      autoTargets: true,
      targets: { kcal: 2400, p: 125, c: 290, f: 72, waterMl: 2500 },
      onboarded: false,
      accent: 'red',
      gymReminders: false,
      gymDays: [], // 0 = zondag … 6 = zaterdag
      gymTime: '18:00',
    },
    weights: [], // { date, kg }
    measurements: [], // { date, waist, chest, hips, arm, thigh, bodyFat }
    foods: {}, // eigen producten + opgeslagen Open Food Facts-producten
    recentFoods: [],
    favFoods: [],
    foodLog: [], // { id, date, meal, foodId, name, emoji, grams, kcal, p, c, f, ts }
    water: {}, // { 'JJJJ-MM-DD': ml }
    workouts: [], // afgeronde trainingen
    activeWorkout: null,
    templates: structuredCloneSafe(DEFAULT_TEMPLATES),
    customExercises: [],
    shopping: [], // { id, name, amount, category, foodId, checked }
  };
}

function structuredCloneSafe(v) {
  return JSON.parse(JSON.stringify(v));
}

function load() {
  try {
    const raw = localStorage.getItem(KEY);
    if (!raw) return importSchema(defaultState());
    return importSchema(migrate(JSON.parse(raw)));
  } catch (err) {
    console.error('Kon gegevens niet laden', err);
    return defaultState();
  }
}

/** Vult ontbrekende velden aan zodat oudere back-ups blijven werken. */
function migrate(data) {
  const base = defaultState();
  const out = { ...base, ...data };
  out.profile = { ...base.profile, ...(data.profile || {}) };
  out.profile.targets = { ...base.profile.targets, ...((data.profile && data.profile.targets) || {}) };
  for (const k of ['weights', 'measurements', 'recentFoods', 'favFoods', 'foodLog', 'workouts', 'templates', 'customExercises', 'shopping']) {
    if (!Array.isArray(out[k])) out[k] = base[k];
  }
  for (const k of ['foods', 'water']) {
    if (!out[k] || typeof out[k] !== 'object' || Array.isArray(out[k])) out[k] = base[k];
  }
  out.version = SCHEMA_VERSION;
  return out;
}

export let state = load();

const listeners = new Set();
export function subscribe(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

let saveTimer = null;
export function saveNow() {
  clearTimeout(saveTimer);
  saveTimer = null;
  try {
    localStorage.setItem(KEY, JSON.stringify(state));
  } catch (err) {
    console.error(err);
    alert('Opslaan mislukt: het geheugen van de browser is vol. Maak een back-up en verwijder oude gegevens.');
  }
}
export function save() {
  clearTimeout(saveTimer);
  saveTimer = setTimeout(saveNow, 250);
}
// Zeker weten dat alles is opgeslagen als de app naar de achtergrond gaat (iOS sluit PWA's snel).
window.addEventListener('pagehide', saveNow);
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'hidden' && saveTimer) saveNow();
});

/** Wijzig de staat, sla op en laat de UI opnieuw tekenen. */
export function update(fn, { silent = false } = {}) {
  fn(state);
  save();
  if (!silent) listeners.forEach((l) => l());
}

export function replaceState(data) {
  state = migrate(data);
  saveNow();
  listeners.forEach((l) => l());
}
export function resetAll() {
  state = defaultState();
  saveNow();
  listeners.forEach((l) => l());
}
export function exportJSON() {
  return JSON.stringify({ app: 'FitLog', exportedAt: new Date().toISOString(), ...state }, null, 2);
}

// Vraag de browser om de opslag niet automatisch op te ruimen.
if (navigator.storage && navigator.storage.persist) {
  navigator.storage.persisted().then((p) => p || navigator.storage.persist()).catch(() => {});
}

// ======================================================================
// Oefeningen
// ======================================================================
const exerciseIndex = new Map(EXERCISES.map((e) => [e.id, e]));

export function allExercises() {
  return [...EXERCISES, ...state.customExercises];
}
export function getExercise(id) {
  return exerciseIndex.get(id) || state.customExercises.find((e) => e.id === id) || { id, name: 'Onbekende oefening', muscle: '', type: 'weight' };
}
export function addCustomExercise({ name, muscle, type }) {
  const ex = { id: 'custom-' + uid(), name: name.trim(), muscle, type, custom: true };
  update((s) => s.customExercises.push(ex), { silent: true });
  return ex;
}

/** Geschatte 1RM (Epley). Alleen zinvol tot ~12 herhalingen. */
export function e1rm(kg, reps) {
  if (!kg || !reps) return 0;
  if (reps === 1) return kg;
  return kg * (1 + reps / 30);
}

export function setVolume(set, type) {
  if (!set.done || set.warmup) return 0;
  if (type === 'weight') return (set.kg || 0) * (set.reps || 0);
  if (type === 'reps') return (set.kg || 0) * (set.reps || 0);
  return 0;
}
export function workoutVolume(w) {
  return sum(w.exercises, (ex) => sum(ex.sets, (s) => setVolume(s, getExercise(ex.exId).type)));
}
export function workoutSetCount(w) {
  return sum(w.exercises, (ex) => ex.sets.filter((s) => s.done).length);
}

/** Sets van de vorige keer dat je deze oefening deed (voor de kolom "Vorige"). */
export function previousSets(exId, beforeTs = Infinity) {
  for (let i = state.workouts.length - 1; i >= 0; i--) {
    const w = state.workouts[i];
    if (w.start >= beforeTs) continue;
    const ex = w.exercises.find((e) => e.exId === exId);
    if (ex) {
      const done = ex.sets.filter((s) => s.done && !s.warmup);
      if (done.length) return done;
    }
  }
  return [];
}

/** Records per oefening tot (niet inclusief) een bepaald moment. */
export function bestsFor(exId, beforeTs = Infinity, excludeId = null) {
  const best = { kg: 0, e1rm: 0, reps: 0, volume: 0, seconds: 0, km: 0 };
  for (const w of state.workouts) {
    if (w.start >= beforeTs || w.id === excludeId) continue;
    for (const ex of w.exercises) {
      if (ex.exId !== exId) continue;
      for (const s of ex.sets) {
        if (!s.done || s.warmup) continue;
        best.kg = Math.max(best.kg, s.kg || 0);
        best.reps = Math.max(best.reps, s.reps || 0);
        best.e1rm = Math.max(best.e1rm, e1rm(s.kg, s.reps));
        best.volume = Math.max(best.volume, (s.kg || 0) * (s.reps || 0));
        best.seconds = Math.max(best.seconds, s.seconds || 0);
        best.km = Math.max(best.km, s.km || 0);
      }
    }
  }
  return best;
}

/** Bepaalt welke sets in een training een persoonlijk record (PR) waren. */
export function findPRs(workout) {
  const prs = [];
  for (const ex of workout.exercises) {
    const info = getExercise(ex.exId);
    const prev = bestsFor(ex.exId, workout.start, workout.id);
    const hadHistory = state.workouts.some((w) => w.id !== workout.id && w.start < workout.start && w.exercises.some((e) => e.exId === ex.exId && e.sets.some((s) => s.done)));
    if (!hadHistory) continue; // eerste keer telt niet als record
    let best = null;
    for (const s of ex.sets) {
      if (!s.done || s.warmup) continue;
      if (info.type === 'weight') {
        if ((s.kg || 0) > prev.kg) best = { exId: ex.exId, label: `${fmtNum(s.kg)} kg × ${s.reps}`, kind: 'Zwaarste gewicht' };
        else if (e1rm(s.kg, s.reps) > prev.e1rm + 0.01 && !best) best = { exId: ex.exId, label: `${fmtNum(s.kg)} kg × ${s.reps}`, kind: 'Beste set (e1RM)' };
      } else if (info.type === 'reps') {
        if ((s.reps || 0) > prev.reps) best = { exId: ex.exId, label: `${s.reps} herhalingen`, kind: 'Meeste herhalingen' };
      } else if (info.type === 'time') {
        if ((s.seconds || 0) > prev.seconds) best = { exId: ex.exId, label: `${s.seconds} sec`, kind: 'Langste tijd' };
      } else if (info.type === 'cardio') {
        if ((s.km || 0) > prev.km) best = { exId: ex.exId, label: `${fmtNum(s.km)} km`, kind: 'Langste afstand' };
      }
    }
    if (best) prs.push(best);
  }
  return prs;
}
function fmtNum(n) {
  return String(round1(n || 0)).replace('.', ',');
}

// ======================================================================
// Voeding
// ======================================================================
const baseIndex = new Map(BASE_FOODS.map((f) => [f.id, f]));

export function getFood(id) {
  return state.foods[id] || baseIndex.get(id) || null;
}
export function saveFood(food) {
  update((s) => {
    s.foods[food.id] = food;
  }, { silent: true });
  return food;
}
export function allLocalFoods() {
  const custom = Object.values(state.foods);
  const ids = new Set(custom.map((f) => f.id));
  return [...custom, ...BASE_FOODS.filter((f) => !ids.has(f.id))];
}
export function touchRecent(foodId) {
  state.recentFoods = [foodId, ...state.recentFoods.filter((id) => id !== foodId)].slice(0, 40);
}
export function toggleFav(foodId) {
  update((s) => {
    s.favFoods = s.favFoods.includes(foodId) ? s.favFoods.filter((id) => id !== foodId) : [foodId, ...s.favFoods];
  });
}

export function nutrientsFor(food, grams) {
  const k = grams / 100;
  return {
    kcal: Math.round(food.per100.kcal * k),
    p: round1(food.per100.p * k),
    c: round1(food.per100.c * k),
    f: round1(food.per100.f * k),
  };
}

export function entriesFor(date) {
  return state.foodLog.filter((e) => e.date === date);
}
export function totalsFor(date) {
  const list = entriesFor(date);
  return {
    kcal: Math.round(sum(list, (e) => e.kcal)),
    p: sum(list, (e) => e.p),
    c: sum(list, (e) => e.c),
    f: sum(list, (e) => e.f),
    count: list.length,
  };
}
export function waterFor(date) {
  return state.water[date] || 0;
}

// ======================================================================
// Lichaam
// ======================================================================
export function sortedWeights() {
  return [...state.weights].sort((a, b) => (a.date < b.date ? -1 : 1));
}
export function currentWeight() {
  const w = sortedWeights();
  return w.length ? w[w.length - 1].kg : state.profile.weightKg;
}
export function setWeight(date, kg) {
  update((s) => {
    s.weights = s.weights.filter((w) => w.date !== date);
    if (kg) s.weights.push({ date, kg: round1(kg) });
  });
}

export const MEASURES = [
  { key: 'waist', label: 'Taille', unit: 'cm' },
  { key: 'chest', label: 'Borst', unit: 'cm' },
  { key: 'hips', label: 'Heupen', unit: 'cm' },
  { key: 'arm', label: 'Bovenarm', unit: 'cm' },
  { key: 'thigh', label: 'Bovenbeen', unit: 'cm' },
  { key: 'bodyFat', label: 'Vetpercentage', unit: '%' },
];

// ======================================================================
// Statistieken
// ======================================================================
/** Aantal dagen op rij (t/m vandaag of gisteren) waarop je iets hebt gelogd. */
export function streak() {
  const days = new Set([...state.foodLog.map((e) => e.date), ...state.workouts.map((w) => w.date), ...state.weights.map((w) => w.date)]);
  let key = todayKey();
  if (!days.has(key)) key = addDays(key, -1); // vandaag nog niets gelogd: reeks loopt nog
  let count = 0;
  while (days.has(key)) {
    count++;
    key = addDays(key, -1);
  }
  return count;
}
