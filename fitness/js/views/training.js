// Training: schema's, actieve training met sets/herhalingen, rusttimer, geschiedenis en records.

import {
  state, update, getExercise, allExercises, addCustomExercise, previousSets, findPRs,
  workoutVolume, workoutSetCount, saveNow,
} from '../store.js';
import { MUSCLES, muscleEmoji } from '../data/exercises.js';
import { advice, ruleFor, liveLevelMessage, levelUps, adviceHtml } from '../progression.js';
import { DAY_SHORT } from '../data/myschema.js';
import { icon, openSheet, toast } from '../ui.js';
import { esc, uid, todayKey, fmtDateRelative, fmtDuration, fmtClock, fmtKg, fmt, fmtCompact, num, round1 } from '../util.js';

// ---------------------------------------------------------------------
// Kolommen per type oefening
// ---------------------------------------------------------------------
const COLS = {
  weight: [{ f: 'kg', label: 'kg', mode: 'decimal' }, { f: 'reps', label: 'Reps', mode: 'numeric' }],
  reps: [{ f: 'kg', label: '+kg', mode: 'decimal' }, { f: 'reps', label: 'Reps', mode: 'numeric' }],
  time: [{ f: 'seconds', label: 'Sec', mode: 'numeric' }],
  cardio: [{ f: 'minutes', label: 'Min', mode: 'decimal' }, { f: 'km', label: 'Km', mode: 'decimal' }],
};
const TYPE_LABELS = { weight: 'Gewicht × herhalingen', reps: 'Herhalingen (lichaamsgewicht)', time: 'Tijd', cardio: 'Cardio (tijd + afstand)' };

export function describeSet(s, type) {
  if (!s) return '–';
  if (type === 'weight') return `${fmtKg(s.kg || 0)} × ${s.reps ?? '–'}`;
  if (type === 'reps') return s.kg ? `+${fmtKg(s.kg)} × ${s.reps}` : `${s.reps ?? '–'} reps`;
  if (type === 'time') return `${s.seconds ?? '–'} s`;
  if (type === 'cardio') return [s.minutes ? `${fmt(s.minutes, 1)} min` : '', s.km ? `${fmt(s.km, 1)} km` : ''].filter(Boolean).join(' · ') || '–';
  return '–';
}
const inputVal = (v) => (v == null || Number.isNaN(v) ? '' : String(v).replace('.', ','));

// ---------------------------------------------------------------------
// Voorbeeldwaarden in lege velden: vorige keer, aangepast aan het niveau-advies
// ---------------------------------------------------------------------
function placeholderFor(ex, i, workoutStart) {
  const info = getExercise(ex.exId);
  const prev = previousSets(ex.exId, workoutStart).filter((s) => !s.warmup);
  const p = prev[i] || prev[prev.length - 1] || {};
  const out = { kg: p.kg, reps: p.reps, seconds: p.seconds, minutes: p.minutes, km: p.km };
  const a = advice(ex, workoutStart);
  if (!a) return out;
  if (a.kind === 'levelUp' || a.kind === 'deload') {
    if (a.kg != null) out.kg = a.kg;
    if (a.reps != null) out.reps = a.reps;
    if (a.seconds != null) out.seconds = a.seconds;
  } else if (a.kind === 'start') {
    if (out.reps == null && a.reps != null) out.reps = a.reps;
    if (out.seconds == null && a.seconds != null) out.seconds = a.seconds;
  } else if (info.type === 'weight' || info.type === 'reps') {
    // Eén herhaling meer dan vorige keer, binnen het bereik.
    const rule = ruleFor(info, ex.target);
    out.reps = Math.min(rule.high, Math.max(rule.low, (p.reps ?? rule.low) + 1));
  }
  return out;
}

function newSet() {
  return { kg: null, reps: null, seconds: null, minutes: null, km: null, done: false };
}

// ---------------------------------------------------------------------
// Rusttimer + verstreken tijd
// ---------------------------------------------------------------------
let rest = null; // { endsAt, total }
let audioCtx = null;
let ticker = null;

function unlockAudio() {
  try {
    audioCtx = audioCtx || new (window.AudioContext || window.webkitAudioContext)();
    if (audioCtx.state === 'suspended') audioCtx.resume();
  } catch {
    /* geen audio */
  }
}
function beep() {
  if (!audioCtx) return;
  try {
    [0, 0.22].forEach((offset) => {
      const o = audioCtx.createOscillator();
      const g = audioCtx.createGain();
      o.frequency.value = 880;
      g.gain.setValueAtTime(0.0001, audioCtx.currentTime + offset);
      g.gain.exponentialRampToValueAtTime(0.25, audioCtx.currentTime + offset + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, audioCtx.currentTime + offset + 0.18);
      o.connect(g).connect(audioCtx.destination);
      o.start(audioCtx.currentTime + offset);
      o.stop(audioCtx.currentTime + offset + 0.2);
    });
  } catch {
    /* negeren */
  }
}
function startRest(sec) {
  rest = { endsAt: Date.now() + sec * 1000, total: sec };
  ensureTicker();
}
function ensureTicker() {
  if (ticker) return;
  ticker = setInterval(tick, 1000);
}
function tick() {
  const w = state.activeWorkout;
  if (!w && !rest) {
    clearInterval(ticker);
    ticker = null;
    return;
  }
  if (w) {
    const txt = fmtClock((Date.now() - w.start) / 1000);
    document.querySelectorAll('[data-elapsed]').forEach((el) => (el.textContent = txt));
  }
  if (rest) {
    const left = Math.ceil((rest.endsAt - Date.now()) / 1000);
    if (left <= 0) {
      rest = null;
      beep();
      if (navigator.vibrate) navigator.vibrate([200, 100, 200]);
      toast('Rust voorbij – volgende set!');
      renderWorkoutBar(isActiveRoute());
    } else {
      document.querySelectorAll('[data-rest]').forEach((el) => (el.textContent = fmtClock(left)));
    }
  }
}
const isActiveRoute = () => location.hash.startsWith('#/training/actief');

// ---------------------------------------------------------------------
// Zwevende balk: "Training bezig" of de rusttimer
// ---------------------------------------------------------------------
let floating = null;
export function renderWorkoutBar(onActiveScreen) {
  if (!floating) {
    floating = document.createElement('div');
    floating.id = 'floating';
    document.body.appendChild(floating);
    floating.addEventListener('click', (ev) => {
      const b = ev.target.closest('[data-rest-act]');
      if (!b) return;
      ev.preventDefault();
      ev.stopPropagation();
      const a = b.dataset.restAct;
      if (!rest) return;
      if (a === 'minus') rest.endsAt -= 15000;
      if (a === 'plus') rest.endsAt += 15000;
      if (a === 'skip') rest = null;
      renderWorkoutBar(isActiveRoute());
      tick();
    });
  }
  const w = state.activeWorkout;
  document.body.classList.toggle('in-workout', !!w);
  if (!w) {
    floating.innerHTML = '';
    return;
  }
  ensureTicker();
  const elapsed = fmtClock((Date.now() - w.start) / 1000);
  if (rest) {
    const left = Math.max(0, Math.ceil((rest.endsAt - Date.now()) / 1000));
    floating.innerHTML = `
      <div class="workout-bar rest-bar" role="timer">
        <span class="rest-time" data-rest>${fmtClock(left)}</span>
        <div class="main"><b>Rust</b><span>${esc(w.name)} · <span data-elapsed>${elapsed}</span></span></div>
        <button data-rest-act="minus" aria-label="15 seconden minder">−15</button>
        <button data-rest-act="plus" aria-label="15 seconden meer">+15</button>
        <button data-rest-act="skip">Klaar</button>
      </div>`;
  } else if (!onActiveScreen) {
    floating.innerHTML = `
      <a class="workout-bar" href="#/training/actief">
        ${icon('play')}
        <div class="main"><b>${esc(w.name)}</b><span>Bezig · <span data-elapsed>${elapsed}</span></span></div>
        <span>Ga verder ›</span>
      </a>`;
  } else {
    floating.innerHTML = '';
  }
}

// ---------------------------------------------------------------------
// Render
// ---------------------------------------------------------------------
export function render({ params }) {
  if (params[0] === 'actief' && state.activeWorkout) return renderActive();
  if (params[0] === 'actief') location.replace('#/training');
  return renderOverview();
}

function renderOverview() {
  const w = state.activeWorkout;
  const history = [...state.workouts].sort((a, b) => b.start - a.start);
  const templates = state.templates;

  const dayOrder = (t) => (t.day == null ? 99 : (t.day + 6) % 7);
  const tplHtml = templates.length
    ? [...templates].sort((a, b) => dayOrder(a) - dayOrder(b)).map((t) => `
      <li class="list-item">
        
        <div class="main">
          <div class="title">${t.day != null ? `<span class="badge">${DAY_SHORT[t.day]}</span> ` : ''}${esc(t.name)}</div>
          <div class="meta">${esc(t.exercises.filter((e) => !getExercise(e.exId).mobility).map((e) => getExercise(e.exId).name).join(', ') || 'Nog geen oefeningen')}</div>
        </div>
        <button class="icon-btn" data-act="editTemplate" data-id="${esc(t.id)}" aria-label="Bewerk ${esc(t.name)}">${icon('edit')}</button>
        <button class="btn primary sm" data-act="startTemplate" data-id="${esc(t.id)}" ${w ? 'disabled' : ''}>Start</button>
      </li>`).join('')
    : '<li class="empty">Nog geen schema\'s</li>';

  const histHtml = history.length
    ? history.slice(0, 30).map((h) => {
        const prs = (h.prs || []).length;
        return `
        <button class="list-item" data-act="openWorkout" data-id="${esc(h.id)}">
          <div class="main">
            <div class="title">${esc(h.name)} ${prs ? `<span class="badge pr">${icon('trophy')}${prs} PR</span>` : ''}</div>
            <div class="meta">${esc(fmtDateRelative(h.date))} · ${fmtDuration(h.end - h.start)} · ${workoutSetCount(h)} sets</div>
          </div>
          <div class="end">${fmtCompact(workoutVolume(h))} kg<small>volume</small></div>
        </button>`;
      }).join('')
    : `<div class="empty">Nog geen trainingen. Start met een schema of een lege training.</div>`;

  return {
    header: `<h1><span class="sub">Sterker worden, set voor set</span>Training</h1>`,
    html: `
      ${w
        ? `<a class="card row" href="#/training/actief" style="text-decoration:none;color:inherit;background:var(--accent-soft)">
            <div class="main" style="flex:1"><b>${esc(w.name)}</b><div class="muted small">Bezig · <span data-elapsed>${fmtClock((Date.now() - w.start) / 1000)}</span></div></div>
            <span class="btn primary sm">Ga verder</span></a>`
        : `<button class="btn primary block" data-act="startEmpty">${icon('plus')} Lege training starten</button>`}
      <div class="section-title">Mijn schema's</div>
      <div class="card"><ul class="list">${tplHtml}</ul>
        <button class="btn ghost block" data-act="newTemplate" style="margin-top:6px">${icon('plus')} Nieuw schema</button>
      </div>
      <div class="section-title">Geschiedenis</div>
      <div class="card" style="padding-top:6px;padding-bottom:6px">${histHtml}</div>
    `,
  };
}

function renderActive() {
  const w = state.activeWorkout;
  const cards = w.exercises.map((ex, ei) => exerciseCard(ex, ei, w)).join('');
  return {
    compact: true,
    header: `
      <button class="btn ghost sm" data-act="cancelWorkout" style="padding-left:0">Annuleer</button>
      <h1><span class="sub tnum" data-elapsed>${fmtClock((Date.now() - w.start) / 1000)}</span>${esc(w.name)}</h1>
      <button class="btn primary sm" data-act="finishWorkout">Klaar</button>`,
    html: `
      <label class="field" style="margin-top:6px"><span>Naam van de training</span>
        <input class="input" data-input="workoutName" value="${esc(w.name)}" maxlength="60" enterkeyhint="done">
      </label>
      ${cards || `<div class="empty">Voeg je eerste oefening toe.</div>`}
      <button class="btn block" data-act="addExercise" style="margin:6px 0 12px">${icon('plus')} Oefening toevoegen</button>
      <label class="field"><span>Notitie</span>
        <textarea class="input" rows="2" data-input="workoutNote" placeholder="Hoe ging het?">${esc(w.note || '')}</textarea>
      </label>
      <button class="btn primary block" data-act="finishWorkout">${icon('check')} Training afronden</button>
      <button class="btn danger block" data-act="cancelWorkout" style="margin-top:6px">Training annuleren</button>
    `,
  };
}

function exerciseCard(ex, ei, w) {
  const info = getExercise(ex.exId);
  const cols = COLS[info.type] || COLS.weight;
  const prev = previousSets(ex.exId, w.start).filter((s) => !s.warmup);
  const tip = advice(ex, w.start);
  let workingIndex = 0;
  const rows = ex.sets.map((s, si) => {
    const idx = s.warmup ? -1 : workingIndex++;
    const ph = placeholderFor(ex, Math.max(0, idx), w.start);
    const p = idx >= 0 ? prev[idx] : null;
    return `
      <tr class="${s.done ? 'done' : ''}">
        <td class="n"><button class="setno" data-act="setMenu" data-ex="${ei}" data-set="${si}" aria-label="Opties voor set ${si + 1}">${s.warmup ? 'W' : idx + 1}</button></td>
        <td class="prev">${p ? `<button data-act="copyPrev" data-ex="${ei}" data-set="${si}">${esc(describeSet(p, info.type))}</button>` : '–'}</td>
        ${cols.map((c) => `<td><input inputmode="${c.mode}" enterkeyhint="next" aria-label="${c.label} set ${si + 1}" data-input="set" data-ex="${ei}" data-set="${si}" data-field="${c.f}" value="${inputVal(s[c.f])}" placeholder="${inputVal(ph[c.f])}"></td>`).join('')}
        <td style="width:44px"><button class="chk" data-act="toggleSet" data-ex="${ei}" data-set="${si}" aria-label="Set ${si + 1} afvinken" aria-pressed="${s.done}">${icon('check')}</button></td>
      </tr>`;
  }).join('');

  return `
    <section class="card ex-card">
      <div class="card-head">
        <h2>${esc(info.name)}</h2>
        <button class="icon-btn" data-act="exerciseMenu" data-ex="${ei}" aria-label="Opties voor ${esc(info.name)}">${icon('dots')}</button>
      </div>
      ${adviceHtml(tip, esc, icon)}
      <table class="sets">
        <thead><tr><th>Set</th><th>Vorige</th>${cols.map((c) => `<th>${c.label}</th>`).join('')}<th>✓</th></tr></thead>
        <tbody>${rows}</tbody>
      </table>
      <div class="ex-foot">
        <button class="btn sm" data-act="addSet" data-ex="${ei}">${icon('plus')} Set</button>
      </div>
    </section>`;
}

// ---------------------------------------------------------------------
// Acties
// ---------------------------------------------------------------------
function createWorkout(name, exercises = []) {
  const w = { id: uid(), name, date: todayKey(), start: Date.now(), exercises, note: '' };
  update((s) => (s.activeWorkout = w), { silent: true });
  location.hash = '#/training/actief';
}

function exercisesFromTemplate(t) {
  return t.exercises.map((e) => ({ exId: e.exId, target: e.reps || null, sets: Array.from({ length: e.sets || 3 }, newSet) }));
}

export function startTemplateById(id) {
  const t = state.templates.find((x) => x.id === id);
  if (!t || state.activeWorkout) return;
  createWorkout(t.name, exercisesFromTemplate(t));
}

function discardWorkout() {
  rest = null;
  update((s) => (s.activeWorkout = null), { silent: true });
  location.hash = '#/training';
  renderWorkoutBar(false);
}

const getEx = (el) => state.activeWorkout.exercises[Number(el.dataset.ex)];
const getSet = (el) => getEx(el).sets[Number(el.dataset.set)];

export const actions = {
  startEmpty() {
    if (state.activeWorkout) return (location.hash = '#/training/actief');
    const h = new Date().getHours();
    createWorkout(h < 12 ? 'Ochtendtraining' : h < 18 ? 'Middagtraining' : 'Avondtraining');
  },
  startTemplate(el) {
    startTemplateById(el.dataset.id);
  },
  newTemplate() {
    templateEditor(null);
  },
  editTemplate(el) {
    templateEditor(state.templates.find((t) => t.id === el.dataset.id));
  },
  openWorkout(el) {
    workoutDetail(state.workouts.find((w) => w.id === el.dataset.id));
  },
  addExercise() {
    exercisePicker((ex) => {
      update((s) => s.activeWorkout.exercises.push({ exId: ex.id, target: null, sets: [newSet(), newSet(), newSet()] }));
    });
  },
  addSet(el) {
    update(() => {
      const ex = getEx(el);
      const last = ex.sets[ex.sets.length - 1];
      const s = newSet();
      if (last && last.done) Object.assign(s, { kg: last.kg, reps: last.reps, seconds: last.seconds, minutes: last.minutes, km: last.km, done: false });
      ex.sets.push(s);
    });
  },
  copyPrev(el) {
    const ex = getEx(el);
    const si = Number(el.dataset.set);
    const working = ex.sets.slice(0, si).filter((s) => !s.warmup).length;
    const p = previousSets(ex.exId, state.activeWorkout.start).filter((s) => !s.warmup)[working];
    if (!p) return;
    update(() => Object.assign(ex.sets[si], { kg: p.kg ?? null, reps: p.reps ?? null, seconds: p.seconds ?? null, minutes: p.minutes ?? null, km: p.km ?? null }));
  },
  toggleSet(el) {
    unlockAudio();
    const w = state.activeWorkout;
    const ex = getEx(el);
    const si = Number(el.dataset.set);
    const s = ex.sets[si];
    const info = getExercise(ex.exId);
    if (s.done) {
      update(() => (s.done = false));
      return;
    }
    const working = ex.sets.slice(0, si).filter((x) => !x.warmup).length;
    const ph = placeholderFor(ex, s.warmup ? 0 : working, w.start);
    // Lege velden vullen met de grijze voorbeeldwaarden (vorige keer / doel)
    for (const c of COLS[info.type] || COLS.weight) {
      if (s[c.f] == null && ph[c.f] != null) s[c.f] = ph[c.f];
    }
    const ok =
      info.type === 'weight' ? s.reps > 0 && s.kg != null :
      info.type === 'reps' ? s.reps > 0 :
      info.type === 'time' ? s.seconds > 0 :
      (s.minutes > 0 || s.km > 0);
    if (!ok) {
      toast(info.type === 'weight' ? 'Vul gewicht en herhalingen in' : 'Vul eerst de set in');
      update(() => {}, { silent: false });
      return;
    }
    update(() => (s.done = true));
    if (info.type !== 'cardio' && state.profile.restSec > 0) {
      startRest(state.profile.restSec);
      renderWorkoutBar(true);
    }
    const levelText = liveLevelMessage(ex);
    if (levelText) {
      toast(levelText, { ms: 4000 });
      if (navigator.vibrate) navigator.vibrate([80, 60, 80]);
    }
  },
  setMenu(el) {
    const ex = getEx(el);
    const si = Number(el.dataset.set);
    const s = ex.sets[si];
    openSheet({
      title: `Set ${si + 1}`,
      body: `<div class="stack">
          <button class="btn block" data-act="warm">${s.warmup ? 'Markeer als werkset' : 'Markeer als warming-up'}</button>
          <button class="btn danger block" data-act="del">${icon('trash')} Verwijder set</button>
        </div>`,
      actions: {
        warm(_, __, sheet) {
          update(() => (s.warmup = !s.warmup));
          sheet.close();
        },
        del(_, __, sheet) {
          update(() => ex.sets.splice(si, 1));
          sheet.close();
        },
      },
    });
  },
  exerciseMenu(el) {
    const ei = Number(el.dataset.ex);
    const list = state.activeWorkout.exercises;
    const ex = list[ei];
    openSheet({
      title: getExercise(ex.exId).name,
      body: `<div class="stack">
          <button class="btn block" data-act="up" ${ei === 0 ? 'disabled' : ''}>Omhoog</button>
          <button class="btn block" data-act="down" ${ei === list.length - 1 ? 'disabled' : ''}>Omlaag</button>
          <button class="btn block" data-act="swap">Vervang oefening</button>
          <button class="btn danger block" data-act="remove">${icon('trash')} Verwijder oefening</button>
        </div>`,
      actions: {
        up(_, __, sheet) {
          update(() => list.splice(ei - 1, 0, list.splice(ei, 1)[0]));
          sheet.close();
        },
        down(_, __, sheet) {
          update(() => list.splice(ei + 1, 0, list.splice(ei, 1)[0]));
          sheet.close();
        },
        swap(_, __, sheet) {
          sheet.close();
          exercisePicker((nex) => update(() => (ex.exId = nex.id)));
        },
        remove(_, __, sheet) {
          if (ex.sets.some((s) => s.done) && !confirm('Deze oefening heeft afgevinkte sets. Toch verwijderen?')) return;
          update(() => list.splice(ei, 1));
          sheet.close();
        },
      },
    });
  },
  cancelWorkout() {
    const w = state.activeWorkout;
    const hasData = w.exercises.some((e) => e.sets.some((s) => s.done));
    if (hasData && !confirm('Training annuleren? Je afgevinkte sets gaan verloren.')) return;
    discardWorkout();
  },
  finishWorkout() {
    const w = state.activeWorkout;
    const doneSets = w.exercises.reduce((n, e) => n + e.sets.filter((s) => s.done).length, 0);
    if (!doneSets) {
      if (confirm('Je hebt nog geen sets afgevinkt. Training weggooien?')) discardWorkout();
      return;
    }
    const open = w.exercises.reduce((n, e) => n + e.sets.filter((s) => !s.done).length, 0);
    if (open && !confirm(`${open} set(s) zijn niet afgevinkt en worden niet opgeslagen. Afronden?`)) return;
    const finished = {
      ...w,
      end: Date.now(),
      exercises: w.exercises.map((e) => ({ ...e, sets: e.sets.filter((s) => s.done) })).filter((e) => e.sets.length),
    };
    finished.prs = findPRs(finished);
    rest = null;
    update((s) => {
      s.workouts.push(finished);
      s.activeWorkout = null;
    }, { silent: true });
    saveNow();
    location.hash = '#/training';
    renderWorkoutBar(false);
    setTimeout(() => workoutDetail(finished, true), 150);
  },
};

export const inputs = {
  set(el) {
    const s = getSet(el);
    const v = num(el.value);
    s[el.dataset.field] = Number.isFinite(v) ? v : null;
    update(() => {}, { silent: true });
  },
  workoutName(el) {
    update((s) => (s.activeWorkout.name = el.value.trim() || 'Training'), { silent: true });
  },
  workoutNote(el) {
    update((s) => (s.activeWorkout.note = el.value), { silent: true });
  },
};

// ---------------------------------------------------------------------
// Oefening kiezen
// ---------------------------------------------------------------------
export function exercisePicker(onPick) {
  let query = '';
  let muscle = '';
  const listHtml = () => {
    const q = query.toLowerCase();
    const items = allExercises()
      .filter((e) => (!muscle || e.muscle === muscle) && (!q || e.name.toLowerCase().includes(q)))
      .sort((a, b) => a.name.localeCompare(b.name, 'nl'));
    if (!items.length) return `<div class="empty">Niets gevonden. Maak hieronder een eigen oefening.</div>`;
    return items.map((e) => `
      <button class="list-item" data-act="pick" data-id="${esc(e.id)}">
        <div class="thumb">${muscleEmoji(e.muscle)}</div>
        <div class="main"><div class="title">${esc(e.name)}</div><div class="meta">${esc(e.muscle)}${e.custom ? ' · eigen' : ''}</div></div>
      </button>`).join('');
  };
  openSheet({
    title: 'Oefening kiezen',
    full: true,
    body: () => `
      <div class="search">${icon('search')}<input type="search" placeholder="Zoek oefening" data-input="q" value="${esc(query)}" autocomplete="off"></div>
      <div class="chips" style="margin:10px 0 4px">
        <button class="chip" data-act="muscle" data-m="" aria-pressed="${!muscle}">Alles</button>
        ${MUSCLES.map((m) => `<button class="chip" data-act="muscle" data-m="${m}" aria-pressed="${muscle === m}">${m}</button>`).join('')}
      </div>
      <div data-list>${listHtml()}</div>
      <div class="section-title">Eigen oefening</div>
      <form class="card" data-submit="create" style="margin-bottom:0">
        <label class="field"><span>Naam</span><input class="input" name="name" required maxlength="50" placeholder="Bijv. Cable kickback"></label>
        <div class="form-grid">
          <label class="field"><span>Spiergroep</span><select class="input" name="muscle">${MUSCLES.map((m) => `<option>${m}</option>`).join('')}</select></label>
          <label class="field"><span>Type</span><select class="input" name="type">${Object.entries(TYPE_LABELS).map(([k, v]) => `<option value="${k}">${v}</option>`).join('')}</select></label>
        </div>
        <button class="btn primary block">Toevoegen</button>
      </form>`,
    inputs: {
      q(el, _, sheet) {
        query = el.value;
        sheet.body.querySelector('[data-list]').innerHTML = listHtml();
      },
    },
    actions: {
      muscle(el, _, sheet) {
        muscle = el.dataset.m;
        sheet.body.querySelectorAll('[data-act="muscle"]').forEach((c) => c.setAttribute('aria-pressed', String(c.dataset.m === muscle)));
        sheet.body.querySelector('[data-list]').innerHTML = listHtml();
      },
      pick(el, _, sheet) {
        const ex = allExercises().find((e) => e.id === el.dataset.id);
        sheet.close();
        onPick(ex);
      },
      create(form, _, sheet) {
        const fd = new FormData(form);
        const name = String(fd.get('name') || '').trim();
        if (!name) return;
        const ex = addCustomExercise({ name, muscle: fd.get('muscle'), type: fd.get('type') });
        sheet.close();
        onPick(ex);
      },
    },
  });
}

// ---------------------------------------------------------------------
// Schema bewerken
// ---------------------------------------------------------------------
function templateEditor(tpl) {
  const draft = tpl ? JSON.parse(JSON.stringify(tpl)) : { id: 'tpl-' + uid(), name: '', exercises: [] };
  const isNew = !tpl;
  openSheet({
    title: isNew ? 'Nieuw schema' : 'Schema bewerken',
    full: true,
    left: { label: 'Annuleer' },
    right: { label: 'Bewaar', act: 'save' },
    body: () => `
      <label class="field"><span>Naam</span><input class="input" data-input="name" value="${esc(draft.name)}" placeholder="Bijv. Push dag" maxlength="40"></label>
      <div class="section-title" style="margin-top:8px">Oefeningen</div>
      <div class="card" style="padding:6px 14px">
        ${draft.exercises.length ? draft.exercises.map((e, i) => {
          const info = getExercise(e.exId);
          const unit = info.type === 'time' ? 'sec' : 'reps';
          return `<div class="list-item">
            <div class="main"><div class="title">${esc(info.name)}</div>
              ${info.type === 'cardio' ? `<div class="meta">Cardio</div>` : `<div class="row" style="gap:6px;margin-top:6px">
                <input class="input" style="width:64px;min-height:36px;padding:6px;text-align:center" inputmode="numeric" data-input="sets" data-i="${i}" value="${e.sets}" aria-label="Aantal sets"> <span class="muted small">sets ×</span>
                <input class="input" style="width:64px;min-height:36px;padding:6px;text-align:center" inputmode="numeric" data-input="reps" data-i="${i}" value="${e.reps ?? ''}" aria-label="Doel ${unit}"> <span class="muted small">${unit}</span>
              </div>`}
            </div>
            <button class="icon-btn" data-act="remove" data-i="${i}" aria-label="Verwijder">${icon('x')}</button>
          </div>`;
        }).join('') : '<div class="empty">Nog geen oefeningen</div>'}
      </div>
      <button class="btn block" data-act="add">${icon('plus')} Oefening toevoegen</button>
      ${isNew ? '' : `<button class="btn danger block" data-act="delete" style="margin-top:14px">${icon('trash')} Schema verwijderen</button>`}
    `,
    inputs: {
      name(el) { draft.name = el.value; },
      sets(el) { draft.exercises[el.dataset.i].sets = Math.max(1, Math.min(20, parseInt(el.value, 10) || 1)); },
      reps(el) { draft.exercises[el.dataset.i].reps = parseInt(el.value, 10) || null; },
    },
    actions: {
      add(_, __, sheet) {
        exercisePicker((ex) => {
          draft.exercises.push({ exId: ex.id, sets: 3, reps: ex.type === 'time' ? 30 : ex.type === 'cardio' ? null : 10 });
          sheet.render();
        });
      },
      remove(el, _, sheet) {
        draft.exercises.splice(Number(el.dataset.i), 1);
        sheet.render();
      },
      delete(_, __, sheet) {
        if (!confirm(`Schema "${draft.name}" verwijderen?`)) return;
        update((s) => (s.templates = s.templates.filter((t) => t.id !== draft.id)));
        sheet.close();
      },
      save(_, __, sheet) {
        draft.name = draft.name.trim() || 'Mijn schema';
        update((s) => {
          const i = s.templates.findIndex((t) => t.id === draft.id);
          if (i >= 0) s.templates[i] = draft;
          else s.templates.push(draft);
        });
        sheet.close();
        toast('Schema opgeslagen');
      },
    },
  });
}

// ---------------------------------------------------------------------
// Training bekijken (en samenvatting na afronden)
// ---------------------------------------------------------------------
function workoutDetail(w, justFinished = false) {
  if (!w) return;
  const prs = w.prs || [];
  openSheet({
    title: justFinished ? 'Goed gedaan!' : w.name,
    full: true,
    body: () => `
      ${justFinished ? `<p class="muted" style="margin-top:0;text-align:center">${esc(w.name)} is opgeslagen.</p>` : `<p class="muted" style="margin-top:0">${esc(fmtDateRelative(w.date))}</p>`}
      <div class="grid-2" style="margin-bottom:12px">
        <div class="card"><div class="stat-label">Duur</div><div class="stat-value">${fmtDuration(w.end - w.start)}</div></div>
        <div class="card"><div class="stat-label">Volume</div><div class="stat-value">${fmt(workoutVolume(w))}<small>kg</small></div></div>
        <div class="card"><div class="stat-label">Sets</div><div class="stat-value">${workoutSetCount(w)}</div></div>
        <div class="card"><div class="stat-label">Records</div><div class="stat-value">${prs.length}</div></div>
      </div>
      ${levelUps(w).length ? `<div class="card level-card"><div class="card-head"><h2>${icon('up')} Niveau gehaald: volgende keer zwaarder</h2></div><ul class="list">${levelUps(w).map((u) => `
        <li class="list-item"><div class="main"><div class="title">${esc(getExercise(u.exId).name)}</div></div><div class="end">${esc(u.text)}</div></li>`).join('')}</ul></div>` : ''}
      ${prs.length ? `<div class="card"><div class="card-head"><h2>Nieuwe records</h2></div><ul class="list">${prs.map((p) => `
        <li class="list-item"><div class="main"><div class="title">${esc(getExercise(p.exId).name)}</div><div class="meta">${esc(p.kind)}</div></div><div class="end">${esc(p.label)}</div></li>`).join('')}</ul></div>` : ''}
      ${w.exercises.map((e) => {
        const info = getExercise(e.exId);
        return `<div class="card"><div class="card-head"><h2>${esc(info.name)}</h2><a class="link small" href="#/voortgang/oefening/${encodeURIComponent(e.exId)}">Voortgang</a></div>
          <ul class="list">${e.sets.map((s, i) => `<li class="list-item" style="min-height:36px;padding:6px 0"><span class="muted tnum" style="width:28px">${s.warmup ? 'W' : i + 1}</span><span class="tnum">${esc(describeSet(s, info.type))}</span></li>`).join('')}</ul></div>`;
      }).join('')}
      ${w.note ? `<div class="card"><div class="stat-label">Notitie</div><p style="margin:4px 0 0">${esc(w.note)}</p></div>` : ''}
      <div class="stack">
        <button class="btn block" data-act="repeat" ${state.activeWorkout ? 'disabled' : ''}>${icon('play')} Herhaal deze training</button>
        <button class="btn block" data-act="asTemplate">${icon('copy')} Opslaan als schema</button>
        <button class="btn danger block" data-act="delete">${icon('trash')} Verwijderen</button>
      </div>`,
    actions: {
      repeat(_, __, sheet) {
        sheet.close();
        createWorkout(w.name, w.exercises.map((e) => ({ exId: e.exId, target: e.target || null, sets: e.sets.filter((s) => !s.warmup).map(newSet) })));
      },
      asTemplate(_, __, sheet) {
        const tpl = {
          id: 'tpl-' + uid(),
          name: w.name,
          exercises: w.exercises.map((e) => {
            const working = e.sets.filter((s) => !s.warmup);
            const info = getExercise(e.exId);
            const reps = info.type === 'time' ? Math.max(...working.map((s) => s.seconds || 0)) : info.type === 'cardio' ? null : Math.max(...working.map((s) => s.reps || 0));
            return { exId: e.exId, sets: working.length || 1, reps: reps || null };
          }),
        };
        update((s) => s.templates.push(tpl));
        sheet.close();
        toast('Opgeslagen als schema');
      },
      delete(_, __, sheet) {
        if (!confirm('Deze training verwijderen?')) return;
        update((s) => (s.workouts = s.workouts.filter((x) => x.id !== w.id)));
        sheet.close();
      },
    },
  });
}
