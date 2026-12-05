// Niveau-systeem (dubbele progressie) – zelfde regels als de iOS-app.
//
// Elke oefening heeft een herhalingsbereik (bijv. 8–12).
// - Haal je bij ALLE werksets de bovenkant van het bereik → niveau gehaald: volgende keer zwaarder,
//   en je begint weer onderaan het bereik.
// - Lukt dat niet → zelfde gewicht, probeer 1 herhaling meer.
// - 3 trainingen vast op hetzelfde gewicht zonder vooruitgang → ±10 % lichter en opnieuw opbouwen.
// Stapgrootte: +5 kg bij zware beenoefeningen, +2 kg bij dumbbells, anders +2,5 kg.
// Bij oefeningen uit een schema (bijv. 3 × 8) is het doel precies dat aantal herhalingen.

import { state, getExercise } from './store.js';
import { fmt, fmtKg } from './util.js';

const HEAVY = new Set(['squat', 'front-squat', 'deadlift', 'bench', 'incline-bench', 'ohp', 'bb-row', 'rdl', 'hip-thrust', 'leg-press']);
const ISOLATION = new Set(['lateral-raise', 'rear-delt', 'face-pull', 'db-curl', 'bb-curl', 'hammer-curl', 'pushdown', 'oh-ext', 'skullcrusher', 'leg-ext', 'leg-curl', 'calf-raise', 'db-fly', 'cable-fly']);
const LOWER_BODY = new Set(['squat', 'front-squat', 'deadlift', 'rdl', 'hip-thrust', 'leg-press']);
const DUMBBELLS = new Set(['db-bench', 'db-fly', 'db-row', 'db-shoulder', 'db-curl', 'lateral-raise', 'hammer-curl', 'goblet-squat', 'lunge', 'split-squat', 'rear-delt']);
const HIGH_REP_BODYWEIGHT = new Set(['pushup', 'crunch', 'back-ext', 'glute-bridge', 'russian-twist']);

/** Herhalingsbereik en stapgrootte voor een oefening. */
export function ruleFor(info, target) {
  if (info.mobility) return null; // warming-up/cooldown: geen niveau
  const t = target > 0 ? target : null;
  if (info.type === 'weight') {
    const step = LOWER_BODY.has(info.id) ? 5 : DUMBBELLS.has(info.id) ? 2 : 2.5;
    if (t) return { low: t, high: t, step };
    if (HEAVY.has(info.id)) return { low: 6, high: 10, step };
    if (ISOLATION.has(info.id)) return { low: 10, high: 15, step };
    return { low: 8, high: 12, step };
  }
  if (info.type === 'reps') {
    const high = t || (HIGH_REP_BODYWEIGHT.has(info.id) ? 20 : 12);
    return { low: Math.max(1, Math.round(high * 0.66)), high, step: 2.5 };
  }
  if (info.type === 'time') {
    const high = t || 60;
    return { low: high, high, step: 10 };
  }
  return null; // cardio
}

const roundTo = (v, step) => Math.round(v / step) * step;
const round1 = (v) => Math.round(v * 10) / 10;

/** Eerdere trainingen met deze oefening (alleen werksets), nieuwste eerst. */
export function sessions(exId, before = Infinity, limit = 3) {
  const out = [];
  const sorted = [...state.workouts].sort((a, b) => b.start - a.start);
  for (const w of sorted) {
    if (w.start >= before) continue;
    const sets = w.exercises.filter((e) => e.exId === exId).flatMap((e) => e.sets.filter((s) => s.done && !s.warmup));
    if (sets.length) {
      out.push(sets);
      if (out.length >= limit) break;
    }
  }
  return out;
}

/** Is het niveau gehaald met deze sets? Geeft { from, to } (kg of seconden). */
export function levelReached(sets, type, rule) {
  const working = sets.filter((s) => s.done && !s.warmup);
  if (!working.length || !rule) return null;
  if (type === 'weight' || type === 'reps') {
    const top = Math.max(...working.map((s) => s.kg || 0));
    if (type === 'weight' && top <= 0) return null;
    const atTop = working.filter((s) => (s.kg || 0) === top);
    if (!atTop.every((s) => (s.reps || 0) >= rule.high)) return null;
    return { from: top, to: round1(top + rule.step) };
  }
  if (type === 'time') {
    const secs = working.map((s) => s.seconds || 0);
    if (Math.min(...secs) < rule.high) return null;
    const longest = Math.max(...secs);
    return { from: longest, to: longest + rule.step };
  }
  return null;
}

/** Advies voor de volgende training: { kind, kg?, reps?, seconds?, title, detail }. */
export function advice(ex, before = Infinity) {
  const info = getExercise(ex.exId);
  const rule = ruleFor(info, ex.target);
  if (!rule) return null;
  const history = sessions(ex.exId, before, 3);
  const range = rule.low === rule.high ? fmt(rule.high) : `${fmt(rule.low)}–${fmt(rule.high)}`;
  const last = history[0];

  if (!last) {
    if (info.type === 'time') {
      return { kind: 'start', seconds: rule.high, title: `Doel: ${fmt(rule.high)} sec per set`, detail: 'Hou je dat bij elke set vol, dan gaat je niveau omhoog.' };
    }
    return {
      kind: 'start',
      reps: rule.low,
      title: `Doel: ${range} herhalingen per set`,
      detail: `Kies een gewicht waarmee dat net lukt. Haal je bij elke set ${fmt(rule.high)}, dan gaat het gewicht omhoog.`,
    };
  }

  const up = levelReached(last, info.type, rule);
  if (up) {
    if (info.type === 'time') {
      return { kind: 'levelUp', seconds: up.to, title: `Niveau omhoog: ${fmt(up.to)} sec`, detail: `Vorige keer hield je elke set minstens ${fmt(rule.high)} sec vol.` };
    }
    if (info.type === 'reps') {
      return {
        kind: 'levelUp', kg: up.to, reps: rule.low,
        title: `Niveau omhoog: ${fmtKg(up.to)} kg extra`,
        detail: `Vorige keer haalde je bij elke set ${fmt(rule.high)} herhalingen. Gebruik een dipriem of gewichtsvest, of kies een zwaardere variant.`,
      };
    }
    return {
      kind: 'levelUp', kg: up.to, reps: rule.low,
      title: `Niveau omhoog: ${fmtKg(up.to)} kg (+${fmtKg(rule.step)})`,
      detail: `Vorige keer haalde je bij elke set ${fmt(rule.high)} herhalingen op ${fmtKg(up.from)} kg. ${rule.low === rule.high ? `Doe weer ${fmt(rule.high)} herhalingen per set.` : `Begin nu weer bij ${fmt(rule.low)}.`}`,
    };
  }

  // Vastgelopen: 3 trainingen hetzelfde topgewicht en niet meer herhalingen dan de eerste keer.
  if (info.type === 'weight' && history.length >= 3) {
    const tops = history.map((s) => Math.max(...s.map((x) => x.kg || 0)));
    const totals = history.map((s) => s.reduce((n, x) => n + (x.reps || 0), 0));
    if (tops[0] > 0 && tops.every((t) => t === tops[0]) && totals[0] <= totals[2]) {
      const lighter = Math.max(rule.step, roundTo(tops[0] * 0.9, rule.step));
      return {
        kind: 'deload', kg: round1(lighter), reps: rule.low,
        title: `Even terugschakelen: ${fmtKg(lighter)} kg`,
        detail: `Je zit al 3 trainingen vast op ${fmtKg(tops[0])} kg. Ga ±10 % lichter en bouw opnieuw op, dan kom je er sterker voorbij.`,
      };
    }
  }

  const top = Math.max(...last.map((s) => s.kg || 0));
  if (info.type === 'time') {
    return { kind: 'keepGoing', title: `Doel: ${fmt(rule.high)} sec per set`, detail: `Hou je dat bij elke set vol, dan gaat je niveau omhoog (+${fmt(rule.step)} sec).` };
  }
  if (info.type === 'reps') {
    return { kind: 'keepGoing', title: `Doel: ${range} herhalingen per set`, detail: `Haal je bij elke set ${fmt(rule.high)}, dan mag er gewicht bij.` };
  }
  return {
    kind: 'keepGoing',
    title: `Doel: ${range} herhalingen op ${fmtKg(top)} kg`,
    detail: `Probeer 1 herhaling meer dan vorige keer. Haal je bij elke set ${fmt(rule.high)}, dan gaat het gewicht omhoog (+${fmtKg(rule.step)} kg).`,
  };
}

/** Melding tijdens de training zodra alle werksets afgevinkt zijn en het niveau gehaald is. */
export function liveLevelMessage(ex) {
  const info = getExercise(ex.exId);
  const rule = ruleFor(info, ex.target);
  const working = ex.sets.filter((s) => !s.warmup);
  if (!rule || !working.length || !working.every((s) => s.done)) return null;
  const up = levelReached(working, info.type, rule);
  if (!up) return null;
  if (info.type === 'time') return `Niveau gehaald! Volgende keer ${fmt(up.to)} sec.`;
  if (info.type === 'reps') return `Niveau gehaald! Volgende keer ${fmtKg(up.to)} kg extra.`;
  return `Niveau gehaald! Volgende keer ${fmtKg(up.to)} kg bij ${info.name}.`;
}

/** Oefeningen waarbij je in deze training het niveau haalde. */
export function levelUps(w) {
  const out = [];
  for (const e of w.exercises) {
    const info = getExercise(e.exId);
    const up = levelReached(e.sets, info.type, ruleFor(info, e.target));
    if (!up) continue;
    const text = info.type === 'time' ? `${fmt(up.from)} → ${fmt(up.to)} sec`
      : info.type === 'reps' ? `+${fmtKg(up.to)} kg extra`
      : `${fmtKg(up.from)} → ${fmtKg(up.to)} kg`;
    out.push({ exId: e.exId, text });
  }
  return out;
}

/** HTML-blok voor het advies (rood bij "niveau omhoog"). */
export function adviceHtml(a, esc, icon) {
  if (!a) return '';
  const sym = a.kind === 'levelUp' ? 'up' : a.kind === 'deload' ? 'down' : 'target';
  return `<div class="advice ${a.kind === 'levelUp' ? 'level-up' : ''}">${icon(sym)}<div><b>${esc(a.title)}</b><span>${esc(a.detail)}</span></div></div>`;
}
