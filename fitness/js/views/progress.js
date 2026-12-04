// Voortgang: gewicht (met trendlijn), calorieën, trainingsfrequentie, krachtprogressie en lichaamsmaten.

import { state, update, sortedWeights, currentWeight, setWeight, totalsFor, getExercise, e1rm, workoutVolume, MEASURES, bestsFor } from '../store.js';
import { lineChart, barChart } from '../charts.js';
import { icon, openSheet, toast } from '../ui.js';
import { esc, todayKey, addDays, weekStart, daysBetween, fmt, fmtKg, fmtCompact, fmtDateShort, fmtDateRelative, num, sum, round1 } from '../util.js';
import { describeSet } from './training.js';
import { advice, adviceHtml } from '../progression.js';
import { muscleEmoji } from '../data/exercises.js';

const RANGES = [
  { key: '1m', label: '1M', days: 30 },
  { key: '3m', label: '3M', days: 91 },
  { key: '6m', label: '6M', days: 182 },
  { key: '1j', label: '1J', days: 365 },
  { key: 'all', label: 'Alles', days: 99999 },
];
let range = '3m';
let measureKey = 'waist';

/**
 * Trendgewicht: exponentieel voortschrijdend gemiddelde (10 % per dag, zoals bij "The Hacker's Diet").
 * Dagelijkse schommelingen door vocht/zout vallen zo weg; je ziet de echte richting.
 */
export function trendSeries(weights) {
  const out = [];
  let prev = null;
  for (const w of weights) {
    if (!prev) {
      out.push({ x: w.date, y: w.kg });
      prev = { date: w.date, y: w.kg };
      continue;
    }
    const gap = Math.max(1, daysBetween(prev.date, w.date));
    const alpha = 1 - Math.pow(0.9, gap);
    const y = prev.y + alpha * (w.kg - prev.y);
    out.push({ x: w.date, y: Math.round(y * 100) / 100 });
    prev = { date: w.date, y };
  }
  return out;
}

function rangeStart() {
  const r = RANGES.find((x) => x.key === range);
  return addDays(todayKey(), -r.days);
}

// ---------------------------------------------------------------------
export function render({ params }) {
  if (params[0] === 'oefening' && params[1]) return renderExercise(decodeURIComponent(params[1]));
  return renderOverview();
}

function renderOverview() {
  const p = state.profile;
  const from = rangeStart();
  const today = todayKey();

  // Gewicht
  const weights = sortedWeights();
  const inRange = weights.filter((w) => w.date >= from);
  const trend = trendSeries(weights).filter((x) => x.x >= from);
  const first = trend[0];
  const lastT = trend[trend.length - 1];
  const delta = first && lastT && trend.length > 1 ? lastT.y - first.y : null;
  const toGoal = p.goalWeightKg ? currentWeight() - p.goalWeightKg : null;

  // Calorieën
  const span = Math.min(daysBetween(from, today) + 1, 3650);
  const daily = span <= 31;
  const kcalBars = [];
  if (daily) {
    for (let i = span - 1; i >= 0; i--) {
      const d = addDays(today, -i);
      const t = totalsFor(d);
      kcalBars.push({ label: fmtDateShort(d).split(' ')[0], tip: fmtDateRelative(d), value: t.kcal, logged: t.count > 0 });
    }
  } else {
    let ws = weekStart(from);
    while (ws <= today) {
      const days = Array.from({ length: 7 }, (_, i) => addDays(ws, i)).filter((d) => d <= today);
      const logged = days.map(totalsFor).filter((t) => t.count > 0);
      const avg = logged.length ? sum(logged, (t) => t.kcal) / logged.length : 0;
      kcalBars.push({ label: fmtDateShort(ws), tip: `Week van ${fmtDateShort(ws)} (gem. per gelogde dag)`, value: Math.round(avg), logged: logged.length > 0 });
      ws = addDays(ws, 7);
    }
  }
  const loggedBars = kcalBars.filter((b) => b.logged);
  const avgKcal = loggedBars.length ? Math.round(sum(loggedBars, (b) => b.value) / loggedBars.length) : null;
  const loggedDays = [...new Set(state.foodLog.filter((e) => e.date >= from).map((e) => e.date))];
  const avgProtein = loggedDays.length ? sum(loggedDays, (d) => totalsFor(d).p) / loggedDays.length : null;

  // Training
  const workouts = state.workouts.filter((w) => w.date >= from);
  const weeks = [];
  let ws = weekStart(range === 'all' && state.workouts.length ? [...state.workouts].sort((a, b) => a.date < b.date ? -1 : 1)[0].date : from);
  const maxWeeks = 26;
  const allWeeks = [];
  while (ws <= today) {
    allWeeks.push(ws);
    ws = addDays(ws, 7);
  }
  allWeeks.slice(-maxWeeks).forEach((w) => {
    const list = state.workouts.filter((x) => x.date >= w && x.date <= addDays(w, 6));
    weeks.push({ label: fmtDateShort(w), tip: `Week van ${fmtDateShort(w)}`, value: list.length });
  });
  const totalVolume = sum(workouts, workoutVolume);
  const avgDuration = workouts.length ? sum(workouts, (w) => (w.end - w.start) / 60000) / workouts.length : 0;

  // Oefeningen (meest gedaan)
  const counts = new Map();
  state.workouts.forEach((w) => w.exercises.forEach((e) => counts.set(e.exId, (counts.get(e.exId) || 0) + 1)));
  const topExercises = [...counts.entries()].sort((a, b) => b[1] - a[1]).slice(0, 8);

  // Maten
  const measures = [...state.measurements].sort((a, b) => (a.date < b.date ? -1 : 1));
  const latestMeasure = (key) => [...measures].reverse().find((m) => m[key] != null);

  return {
    header: `<h1><span class="sub">Kijk hoe ver je al bent</span>Voortgang</h1>`,
    html: `
      <div class="segmented" style="margin:4px 0 14px" role="group" aria-label="Periode">
        ${RANGES.map((r) => `<button data-act="range" data-range="${r.key}" aria-pressed="${range === r.key}">${r.label}</button>`).join('')}
      </div>

      <section class="card">
        <div class="card-head"><h2>Gewicht</h2><button class="link" data-act="weigh">+ Weging</button></div>
        <div class="row" style="gap:22px;margin-bottom:10px;flex-wrap:wrap">
          <div><div class="stat-label">Nu (trend)</div><div class="stat-value">${fmtKg(lastT ? lastT.y : currentWeight())}<small>kg</small></div></div>
          <div><div class="stat-label">Verandering</div><div class="stat-value" style="font-size:20px">${delta == null ? '–' : `${delta > 0 ? '+' : ''}${fmtKg(delta)}`}<small>kg</small></div></div>
          ${toGoal != null ? `<div><div class="stat-label">Tot doel</div><div class="stat-value" style="font-size:20px">${fmtKg(Math.abs(toGoal))}<small>kg</small></div></div>` : ''}
        </div>
        <div data-chart="weight"></div>
        <p class="muted small" style="margin:8px 0 0">De trendlijn middelt dagelijkse schommelingen (vocht, zout) weg. Weeg je bij voorkeur elke ochtend, na het toilet.</p>
      </section>

      <section class="card">
        <div class="card-head"><h2>Calorieën</h2><span class="muted small">${daily ? 'per dag' : 'gem. per week'}</span></div>
        <div class="row" style="gap:22px;margin-bottom:10px">
          <div><div class="stat-label">Gemiddeld</div><div class="stat-value" style="font-size:22px">${avgKcal == null ? '–' : fmt(avgKcal)}<small>kcal</small></div></div>
          <div><div class="stat-label">Eiwit gem.</div><div class="stat-value" style="font-size:22px">${avgProtein == null ? '–' : fmt(avgProtein)}<small>/ ${fmt(p.targets.p)} g</small></div></div>
        </div>
        <div data-chart="kcal"></div>
      </section>

      <section class="card">
        <div class="card-head"><h2>Trainingen per week</h2><span class="muted small">doel ${p.weeklyWorkouts}×</span></div>
        <div class="row" style="gap:22px;margin-bottom:10px">
          <div><div class="stat-label">Trainingen</div><div class="stat-value" style="font-size:22px">${workouts.length}</div></div>
          <div><div class="stat-label">Volume</div><div class="stat-value" style="font-size:22px">${fmtCompact(totalVolume)}<small>kg</small></div></div>
          <div><div class="stat-label">Gem. duur</div><div class="stat-value" style="font-size:22px">${fmt(avgDuration)}<small>min</small></div></div>
        </div>
        <div data-chart="weeks"></div>
      </section>

      <div class="section-title">Kracht per oefening</div>
      <div class="card" style="padding-top:6px;padding-bottom:6px">
        ${topExercises.length ? topExercises.map(([id, n]) => {
          const info = getExercise(id);
          const b = bestsFor(id);
          const best = info.type === 'weight' ? `${fmtKg(b.e1rm)} kg` : info.type === 'reps' ? `${b.reps} reps` : info.type === 'time' ? `${b.seconds} s` : `${fmt(b.km, 1)} km`;
          const sub = info.type === 'weight' ? 'geschatte 1RM' : 'record';
          return `<a class="list-item" href="#/voortgang/oefening/${encodeURIComponent(id)}" style="color:inherit;text-decoration:none">
            <div class="thumb">${muscleEmoji(info.muscle)}</div>
            <div class="main"><div class="title">${esc(info.name)}</div><div class="meta">${n}× gedaan</div></div>
            <div class="end tnum">${best}<small>${sub}</small></div>
          </a>`;
        }).join('') : `<div class="empty">Rond een training af om je krachtprogressie te zien.</div>`}
      </div>

      <div class="section-title">Lichaamsmaten</div>
      <section class="card">
        <div class="card-head"><h2>Maten</h2><button class="link" data-act="measure">+ Meting</button></div>
        <div class="chips" style="margin-bottom:10px">
          ${MEASURES.map((m) => `<button class="chip" data-act="measureKey" data-key="${m.key}" aria-pressed="${measureKey === m.key}">${m.label}${latestMeasure(m.key) ? ` · ${fmt(latestMeasure(m.key)[m.key], 1)}` : ''}</button>`).join('')}
        </div>
        <div data-chart="measure"></div>
      </section>
    `,
    mount(root) {
      lineChart(root.querySelector('[data-chart="weight"]'), {
        series: [
          { name: 'Weging', color: 'var(--series-muted)', points: inRange.map((w) => ({ x: w.date, y: w.kg })), line: false, main: false },
          { name: 'Trend', color: 'var(--series-1)', points: trend, main: true },
        ],
        format: (v) => fmtKg(v),
        ref: p.goalWeightKg && inRange.length ? { value: p.goalWeightKg, label: 'Doel' } : null,
        empty: 'Nog geen wegingen in deze periode. Tik op “+ Weging”.',
        label: 'Gewicht en trend',
      });
      barChart(root.querySelector('[data-chart="kcal"]'), {
        bars: kcalBars.map((b) => ({ ...b, color: 'var(--series-1)' })),
        color: 'var(--series-1)',
        ref: { value: p.targets.kcal, label: 'Doel' },
        unit: 'kcal',
        labelHeader: 'Dag',
        valueHeader: 'kcal',
        empty: 'Nog niets gelogd in deze periode.',
        tickFormat: (v) => fmtCompact(v),
        label: 'Calorie-inname',
      });
      barChart(root.querySelector('[data-chart="weeks"]'), {
        bars: weeks,
        color: 'var(--series-1)',
        ref: { value: p.weeklyWorkouts, label: 'Doel' },
        labelHeader: 'Week',
        valueHeader: 'Trainingen',
        empty: 'Nog geen trainingen in deze periode.',
        label: 'Trainingen per week',
      });
      const mInfo = MEASURES.find((m) => m.key === measureKey);
      lineChart(root.querySelector('[data-chart="measure"]'), {
        series: [{ name: mInfo.label, color: 'var(--series-1)', points: measures.filter((m) => m[measureKey] != null).map((m) => ({ x: m.date, y: m[measureKey] })), dots: true }],
        format: (v) => `${fmt(v, 1)} ${mInfo.unit}`,
        tickFormat: (v) => fmt(v, 1),
        empty: `Nog geen metingen voor ${mInfo.label.toLowerCase()}.`,
        label: mInfo.label,
      });
    },
  };
}

// ---------------------------------------------------------------------
// Detail per oefening
// ---------------------------------------------------------------------
function renderExercise(exId) {
  const info = getExercise(exId);
  const sessions = state.workouts
    .filter((w) => w.exercises.some((e) => e.exId === exId))
    .sort((a, b) => a.start - b.start)
    .map((w) => {
      const sets = w.exercises.filter((e) => e.exId === exId).flatMap((e) => e.sets.filter((s) => s.done && !s.warmup));
      return { w, sets };
    })
    .filter((s) => s.sets.length);

  const metric = (s) => {
    if (info.type === 'weight') return Math.max(...s.sets.map((x) => e1rm(x.kg, x.reps)));
    if (info.type === 'reps') return Math.max(...s.sets.map((x) => x.reps || 0));
    if (info.type === 'time') return Math.max(...s.sets.map((x) => x.seconds || 0));
    return Math.max(...s.sets.map((x) => x.km || 0));
  };
  const metricName = { weight: 'Geschatte 1RM', reps: 'Meeste herhalingen', time: 'Langste tijd', cardio: 'Afstand' }[info.type];
  const metricFmt = { weight: (v) => `${fmtKg(v)} kg`, reps: (v) => `${fmt(v)}`, time: (v) => `${fmt(v)} s`, cardio: (v) => `${fmt(v, 1)} km` }[info.type];
  const points = new Map();
  sessions.forEach((s) => points.set(s.w.date, Math.max(points.get(s.w.date) || 0, metric(s))));
  const b = bestsFor(exId);
  const next = sessions.length ? advice({ exId, target: null }) : null;

  return {
    compact: true,
    header: `<a class="icon-btn" href="#/voortgang" aria-label="Terug">${icon('left')}</a><h1>${esc(info.name)}</h1><span style="width:40px"></span>`,
    html: `
      ${next ? `<div class="section-title" style="margin-top:6px">Volgende training</div>${adviceHtml(next, esc, icon)}` : ''}
      <section class="card">
        <div class="card-head"><h2>${metricName}</h2></div>
        <div data-chart="ex"></div>
        ${info.type === 'weight' ? `<p class="muted small" style="margin:8px 0 0">De geschatte 1RM (Epley: gewicht × (1 + reps/30)) laat zien of je sterker wordt, ook als je met verschillende herhalingen traint.</p>` : ''}
      </section>
      <div class="grid-2" style="margin-bottom:12px">
        ${info.type === 'weight' ? `
          <div class="card"><div class="stat-label">Zwaarste gewicht</div><div class="stat-value">${fmtKg(b.kg)}<small>kg</small></div></div>
          <div class="card"><div class="stat-label">Geschatte 1RM</div><div class="stat-value">${fmtKg(b.e1rm)}<small>kg</small></div></div>
          <div class="card"><div class="stat-label">Beste set (kg × reps)</div><div class="stat-value">${fmtCompact(b.volume)}<small>kg</small></div></div>` : ''}
        ${info.type === 'reps' || info.type === 'weight' ? `<div class="card"><div class="stat-label">Meeste herhalingen</div><div class="stat-value">${b.reps}</div></div>` : ''}
        ${info.type === 'time' ? `<div class="card"><div class="stat-label">Langste tijd</div><div class="stat-value">${b.seconds}<small>s</small></div></div>` : ''}
        ${info.type === 'cardio' ? `<div class="card"><div class="stat-label">Langste afstand</div><div class="stat-value">${fmt(b.km, 1)}<small>km</small></div></div>` : ''}
        <div class="card"><div class="stat-label">Sessies</div><div class="stat-value">${sessions.length}</div></div>
      </div>
      <div class="section-title">Geschiedenis</div>
      <div class="card" style="padding-top:6px;padding-bottom:6px">
        ${sessions.length ? [...sessions].reverse().map((s) => `
          <div class="list-item">
            <div class="main"><div class="title">${esc(fmtDateRelative(s.w.date))}</div><div class="meta">${esc(s.sets.map((x) => describeSet(x, info.type)).join('  ·  '))}</div></div>
            <div class="end tnum">${metricFmt(metric(s))}</div>
          </div>`).join('') : '<div class="empty">Nog geen sessies.</div>'}
      </div>`,
    mount(root) {
      lineChart(root.querySelector('[data-chart="ex"]'), {
        series: [{ name: metricName, color: 'var(--series-1)', points: [...points.entries()].map(([x, y]) => ({ x, y: round1(y) })), dots: true, area: true }],
        format: metricFmt,
        tickFormat: (v) => fmt(v),
        empty: 'Nog geen gegevens voor deze oefening.',
        label: metricName,
      });
    },
  };
}

// ---------------------------------------------------------------------
export const actions = {
  range(el) {
    range = el.dataset.range;
    update(() => {}, {});
  },
  measureKey(el) {
    measureKey = el.dataset.key;
    update(() => {}, {});
  },
  weigh() {
    openWeightSheet();
  },
  measure() {
    openMeasureSheet();
  },
};

// ---------------------------------------------------------------------
// Weging invoeren
// ---------------------------------------------------------------------
export function openWeightSheet() {
  const today = todayKey();
  const existing = state.weights.find((w) => w.date === today);
  openSheet({
    title: 'Weging',
    left: { label: 'Annuleer' },
    right: { label: 'Bewaar', act: 'submit' },
    body: () => {
      const recent = sortedWeights().slice(-8).reverse();
      return `
      <form data-submit="save">
        <div class="form-grid">
          <label class="field"><span>Gewicht</span><div class="input-unit"><input class="input" name="kg" inputmode="decimal" required value="${String(existing?.kg ?? currentWeight()).replace('.', ',')}"><em>kg</em></div></label>
          <label class="field"><span>Datum</span><input class="input" type="date" name="date" value="${today}" max="${today}"></label>
        </div>
        <button class="btn primary block">Bewaar</button>
      </form>
      ${recent.length ? `<div class="section-title">Laatste wegingen</div><ul class="list">${recent.map((w) => `
        <li class="list-item"><div class="main"><div class="title tnum">${fmtKg(w.kg)} kg</div><div class="meta">${esc(fmtDateRelative(w.date))}</div></div>
        <button class="icon-btn" data-act="del" data-date="${w.date}" aria-label="Verwijder">${icon('trash')}</button></li>`).join('')}</ul>` : ''}`;
    },
    actions: {
      submit(_, __, sheet) {
        sheet.body.querySelector('form').requestSubmit();
      },
      save(form, _, sheet) {
        const fd = new FormData(form);
        const kg = num(fd.get('kg'));
        if (!(kg > 20 && kg < 400)) return toast('Vul een geldig gewicht in');
        setWeight(String(fd.get('date') || today), kg);
        sheet.close();
        toast('Weging opgeslagen');
        maybeRecalc();
      },
      del(el, _, sheet) {
        setWeight(el.dataset.date, null);
        sheet.render();
      },
    },
  });
}

/** Bij automatische doelen: herbereken na een nieuwe weging. */
function maybeRecalc() {
  import('./profile.js').then((m) => m.recalcTargets());
}

function openMeasureSheet() {
  const today = todayKey();
  const existing = state.measurements.find((m) => m.date === today) || {};
  openSheet({
    title: 'Lichaamsmaten',
    left: { label: 'Annuleer' },
    right: { label: 'Bewaar', act: 'submit' },
    body: () => `
      <form data-submit="save">
        <label class="field"><span>Datum</span><input class="input" type="date" name="date" value="${today}" max="${today}"></label>
        <div class="form-grid">
          ${MEASURES.map((m) => `<label class="field"><span>${m.label}</span><div class="input-unit"><input class="input" name="${m.key}" inputmode="decimal" value="${existing[m.key] != null ? String(existing[m.key]).replace('.', ',') : ''}"><em>${m.unit}</em></div></label>`).join('')}
        </div>
        <p class="muted small">Meet op hetzelfde moment van de dag, bijvoorbeeld 's ochtends. Taille: ter hoogte van de navel.</p>
        <button class="btn primary block">Bewaar</button>
      </form>`,
    actions: {
      submit(_, __, sheet) {
        sheet.body.querySelector('form').requestSubmit();
      },
      save(form, _, sheet) {
        const fd = new FormData(form);
        const date = String(fd.get('date') || today);
        const entry = { date };
        let any = false;
        MEASURES.forEach((m) => {
          const v = num(fd.get(m.key));
          if (Number.isFinite(v) && v > 0) {
            entry[m.key] = round1(v);
            any = true;
          }
        });
        if (!any) return toast('Vul minstens één maat in');
        update((s) => {
          const i = s.measurements.findIndex((x) => x.date === date);
          if (i >= 0) s.measurements[i] = { ...s.measurements[i], ...entry };
          else s.measurements.push(entry);
        });
        sheet.close();
        toast('Meting opgeslagen');
      },
    },
  });
}
