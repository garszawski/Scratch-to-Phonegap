// Vandaag: dashboard met calorieën, macro's, water, training van deze week en gewicht.

import { state, update, totalsFor, waterFor, sortedWeights, currentWeight, streak, workoutVolume, getExercise } from '../store.js';
import { startTemplateById } from './training.js';
import { icon, meter, ring } from '../ui.js';
import { lineChart } from '../charts.js';
import { esc, todayKey, addDays, weekStart, fmt, fmtKg, fmtDateLong, fmtDateRelative, fmtDuration, isIOS, isStandalone } from '../util.js';
import { macroGrid, openAddFood, defaultMeal } from './food.js';
import { openWeightSheet, trendSeries } from './progress.js';
import { todaysGymReminder } from '../personalize.js';
import { parseKey } from '../util.js';

const DAY_LETTERS = ['M', 'D', 'W', 'D', 'V', 'Z', 'Z'];

function greeting() {
  const h = new Date().getHours();
  return h < 6 ? 'Goedenacht' : h < 12 ? 'Goedemorgen' : h < 18 ? 'Goedemiddag' : 'Goedenavond';
}

export function render() {
  const p = state.profile;
  const t = p.targets;
  const date = todayKey();
  const tot = totalsFor(date);
  const left = t.kcal - tot.kcal;
  const water = waterFor(date);

  // Training deze week
  const ws = weekStart(date);
  const weekDays = Array.from({ length: 7 }, (_, i) => addDays(ws, i));
  const thisWeek = state.workouts.filter((w) => w.date >= ws && w.date <= addDays(ws, 6));
  const trainedDays = new Set(thisWeek.map((w) => w.date));
  const last = [...state.workouts].sort((a, b) => b.start - a.start)[0];

  // Gewicht
  const weights = sortedWeights();
  const cw = currentWeight();
  const trend = trendSeries(weights);
  const monthAgo = addDays(date, -30);
  const past = trend.filter((x) => x.x <= monthAgo).pop() || trend[0];
  const nowTrend = trend[trend.length - 1];
  const change = past && nowTrend && past !== nowTrend ? nowTrend.y - past.y : null;
  const weighedToday = weights.some((w) => w.date === date);

  const st = streak();
  const gym = todaysGymReminder();
  const todayTpl = state.templates.find((t) => t.day === parseKey(date).getDay());
  const trainedToday = state.workouts.some((x) => x.date === date);
  const showInstall = isIOS() && !isStandalone() && !localStorage.getItem('fitlog.hideInstall');

  return {
    header: `<h1><span class="sub">${esc(fmtDateLong(date))}</span>${greeting()}${p.name ? ', ' + esc(p.name) : ''}</h1>
      ${st ? `<span class="streak" title="Dagen op rij gelogd">${icon('fire')}${st}</span>` : ''}`,
    html: `
      ${gym ? `<a class="card gym-reminder" href="#/training"><div class="stat-label">Gymdag vandaag · ${esc(gym.time)}</div><b>${esc(gym.title)}</b><p>${esc(gym.body)}</p></a>` : ''}
      ${todayTpl && !trainedToday && !state.activeWorkout ? `<div class="card row" style="justify-content:space-between"><div><div class="stat-label">Training van vandaag</div><b style="font-size:18px">${esc(todayTpl.name)}</b><div class="muted small">${todayTpl.exercises.filter((e) => !getExercise(e.exId).mobility).length} oefeningen + warming-up</div></div><button class="btn primary sm" data-act="startToday" data-id="${esc(todayTpl.id)}">${icon('play')} Start</button></div>` : ''}
      ${showInstall ? `
        <div class="card install-tip">
          
          <div style="flex:1"><b>Zet FitLog op je beginscherm</b>
            <p>Tik in Safari op <svg class="share-ico" viewBox="0 0 24 24"><path d="M12 3.5v11M8 7.5l4-4 4 4"/><path d="M6 11v9h12v-9"/></svg> <b>Deel</b> en kies <b>Zet op beginscherm</b>. Dan werkt de app schermvullend en offline.</p>
          </div>
          <button class="icon-btn" data-act="hideInstall" aria-label="Verberg">${icon('x')}</button>
        </div>` : ''}

      <a class="card" href="#/voeding" style="display:block;color:inherit;text-decoration:none">
        <div class="card-head"><h2>Calorieën</h2><span class="link">Voeding ›</span></div>
        <div class="kcal-summary">
          ${ring(tot.kcal, t.kcal, `<b class="tnum">${fmt(Math.abs(left))}</b><span>${left >= 0 ? 'kcal over' : 'kcal te veel'}</span>`)}
          <div class="facts">
            <div class="fact"><span>Doel</span><b>${fmt(t.kcal)}</b></div>
            <div class="fact"><span>Gegeten</span><b>${fmt(tot.kcal)}</b></div>
            <div class="fact"><span>Items</span><b>${tot.count}</b></div>
          </div>
        </div>
        ${macroGrid(tot, t)}
      </a>

      <div class="btn-row" style="margin-bottom:12px">
        <button class="btn primary" data-act="addFood">${icon('plus')} Eten</button>
        ${state.activeWorkout
          ? `<a class="btn" href="#/training/actief">${icon('play')} Ga verder</a>`
          : `<a class="btn" href="#/training">${icon('play')} Training</a>`}
        <button class="btn" data-act="weigh">${icon('scale')} Gewicht</button>
      </div>

      <section class="card">
        <div class="card-head"><h2>Training deze week</h2><a class="link" href="#/training">Alles ›</a></div>
        <div class="hero" style="margin-bottom:10px">
          <div><div class="stat-value">${thisWeek.length}<small>/ ${p.weeklyWorkouts} trainingen</small></div></div>
        </div>
        ${meter(thisWeek.length, p.weeklyWorkouts)}
        <div class="row between" style="margin-top:12px">
          ${weekDays.map((d, i) => `<div style="text-align:center;flex:1">
            <div class="small muted">${DAY_LETTERS[i]}</div>
            <div style="width:26px;height:26px;margin:4px auto 0;border-radius:50%;display:flex;align-items:center;justify-content:center;font-size:13px;
              ${trainedDays.has(d) ? 'background:var(--accent);color:var(--accent-ink)' : d === date ? 'border:2px solid var(--accent)' : 'background:var(--surface-2)'}">${trainedDays.has(d) ? '✓' : ''}</div>
          </div>`).join('')}
        </div>
        ${last ? `<p class="muted small" style="margin:12px 0 0">Laatste: <b style="color:var(--text)">${esc(last.name)}</b> · ${esc(fmtDateRelative(last.date))} · ${fmtDuration(last.end - last.start)} · ${fmt(workoutVolume(last))} kg</p>` : ''}
      </section>

      <div class="grid-2" style="margin-bottom:12px">
        <button class="card" data-act="weigh" style="text-align:left;font:inherit;color:inherit">
          <div class="stat-label">Gewicht</div>
          <div class="stat-value">${fmtKg(cw)}<small>kg</small></div>
          <div class="small ${change == null ? 'muted' : ''}" style="margin-top:4px">${change == null ? (weighedToday ? 'Vandaag gewogen' : 'Tik om te wegen') : `<span class="${changeClass(change, p.goal)}">${change > 0 ? '+' : ''}${fmtKg(change)} kg</span> <span class="muted">30 dagen</span>`}</div>
        </button>
        <button class="card" data-act="water" style="text-align:left;font:inherit;color:inherit">
          <div class="stat-label">Water</div>
          <div class="stat-value">${fmt(water / 1000, 1)}<small>/ ${fmt(t.waterMl / 1000, 1)} L</small></div>
          <div class="small muted" style="margin-top:4px">Tik: + 1 glas</div>
        </button>
      </div>

      ${weights.length >= 2 ? `<section class="card">
        <div class="card-head"><h2>Gewicht (trend)</h2><a class="link" href="#/voortgang">Voortgang ›</a></div>
        <div data-chart="weight"></div>
      </section>` : ''}
    `,
    mount(root) {
      const host = root.querySelector('[data-chart="weight"]');
      if (host) {
        const recent = weights.filter((w) => w.date >= addDays(date, -60));
        const trendRecent = trend.filter((x) => x.x >= addDays(date, -60));
        lineChart(host, {
          series: [
            { name: 'Weging', color: 'var(--series-muted)', points: recent.map((w) => ({ x: w.date, y: w.kg })), line: false, main: false },
            { name: 'Trend', color: 'var(--series-1)', points: trendRecent, main: true },
          ],
          format: (v) => fmtKg(v),
          height: 150,
          table: false,
          label: 'Gewicht laatste 60 dagen',
        });
      }
    },
  };
}

function changeClass(delta, goal) {
  if (Math.abs(delta) < 0.1) return 'muted';
  const wantsDown = goal === 'lose' || goal === 'lose-slow';
  const wantsUp = goal === 'gain';
  if (wantsDown) return delta < 0 ? 'delta-good' : 'delta-bad';
  if (wantsUp) return delta > 0 ? 'delta-good' : 'delta-bad';
  return 'muted';
}

export const actions = {
  startToday(el) {
    startTemplateById(el.dataset.id);
  },
  addFood() {
    openAddFood({ meal: defaultMeal(), date: todayKey() });
  },
  weigh() {
    openWeightSheet();
  },
  water() {
    const d = todayKey();
    update((s) => (s.water[d] = (s.water[d] || 0) + 250));
  },
  hideInstall() {
    try {
      localStorage.setItem('fitlog.hideInstall', '1');
    } catch {
      /* negeren */
    }
    update(() => {}, {});
  },
};
