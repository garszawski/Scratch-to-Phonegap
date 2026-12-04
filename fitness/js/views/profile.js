// Profiel: persoonlijke gegevens, doelen (automatisch berekend of handmatig), thema en back-up.

import { state, update, currentWeight, setWeight, exportJSON, replaceState, resetAll } from '../store.js';
import { ACTIVITY_LEVELS, GOALS, computeTargets, bmi } from '../nutrition.js';
import { icon, openSheet, toast, downloadFile } from '../ui.js';
import { esc, num, fmt, fmtKg, todayKey, isIOS, isStandalone } from '../util.js';
import { ACCENTS, GYM_DAYS, applyAccent } from '../personalize.js';

export function recalcTargets() {
  if (!state.profile.autoTargets) return;
  const t = computeTargets(state.profile, currentWeight());
  update((s) => {
    s.profile.targets = { kcal: t.kcal, p: t.p, c: t.c, f: t.f, waterMl: t.waterMl };
  });
}

export function render() {
  const p = state.profile;
  const w = currentWeight();
  const calc = computeTargets(p, w);
  const t = p.targets;
  const b = bmi(w, p.heightCm);

  const sel = (name, options, value) => {
    const cur = options.find((o) => String(o.value) === String(value));
    return `<select class="input" data-change="${name}">${options.map((o) => `<option value="${o.value}" ${o === cur ? 'selected' : ''}>${esc(o.label)}</option>`).join('')}</select>
      ${cur?.hint ? `<span class="muted small" style="display:block;margin-top:5px">${esc(cur.hint)}</span>` : ''}`;
  };

  return {
    header: `<h1><span class="sub">Instellingen en doelen</span>Profiel</h1>`,
    html: `
      <section class="card">
        <div class="card-head"><h2>Over jou</h2></div>
        <label class="field"><span>Naam (optioneel)</span><input class="input" data-change="name" value="${esc(p.name)}" maxlength="30" autocomplete="given-name"></label>
        <div class="field"><span>Geslacht (voor de berekening)</span>
          <div class="segmented">
            <button data-act="sex" data-v="m" aria-pressed="${p.sex === 'm'}">Man</button>
            <button data-act="sex" data-v="v" aria-pressed="${p.sex === 'v'}">Vrouw</button>
          </div>
        </div>
        <div class="form-grid">
          <label class="field"><span>Geboortejaar</span><input class="input" inputmode="numeric" data-change="birthYear" value="${p.birthYear}"></label>
          <label class="field"><span>Lengte</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="heightCm" value="${p.heightCm}"><em>cm</em></div></label>
          <label class="field"><span>Gewicht nu</span><div class="input-unit"><input class="input" inputmode="decimal" data-change="weight" value="${String(w).replace('.', ',')}"><em>kg</em></div></label>
          <label class="field"><span>Streefgewicht</span><div class="input-unit"><input class="input" inputmode="decimal" data-change="goalWeightKg" value="${p.goalWeightKg ? String(p.goalWeightKg).replace('.', ',') : ''}" placeholder="optioneel"><em>kg</em></div></label>
        </div>
        <p class="muted small" style="margin:0">BMI: ${fmt(b, 1)} · BMI zegt weinig bij veel spiermassa; kijk vooral naar je trend en taille.</p>
      </section>

      <section class="card">
        <div class="card-head"><h2>Kleur</h2></div>
        <div class="row" style="gap:14px;margin-bottom:12px">
          <img src="icons/logo-${esc(p.accent || 'red')}.png" alt="FitLog-logo" width="64" height="64" style="border-radius:14px">
          <p class="muted small" style="margin:0">Kies je kleur voor de hele app. In de iPhone-app verandert ook het app-icoon mee.</p>
        </div>
        <div class="swatches">
          ${ACCENTS.map((a) => `<button class="swatch" data-act="accent" data-v="${a.key}" aria-pressed="${(p.accent || 'red') === a.key}" aria-label="${a.name}"><i style="background:${a.hex}"></i><span>${a.name}</span></button>`).join('')}
        </div>
      </section>

      <section class="card">
        <div class="card-head"><h2>Gym-herinneringen</h2></div>
        <div class="segmented" style="margin-bottom:12px">
          <button data-act="gymReminders" data-v="1" aria-pressed="${!!p.gymReminders}">Aan</button>
          <button data-act="gymReminders" data-v="0" aria-pressed="${!p.gymReminders}">Uit</button>
        </div>
        ${p.gymReminders ? `
          <div class="gym-days">${GYM_DAYS.map(([l, d]) => `<button data-act="gymDay" data-v="${d}" aria-pressed="${(p.gymDays || []).includes(d)}">${l}</button>`).join('')}</div>
          <label class="field" style="margin-top:12px"><span>Tijdstip</span><input class="input" type="time" data-change="gymTime" value="${esc(p.gymTime || '18:00')}"></label>
          <p class="muted small" style="margin:0">Op je gymdagen zie je bovenaan <b>Vandaag</b> een herinnering (elke dag een andere). Echte pushmeldingen op het afgesproken tijdstip werken in de iPhone-app.</p>` : '<p class="muted small" style="margin:0">Kies je gymdagen en krijg een originele herinnering.</p>'}
      </section>

      <section class="card">
        <div class="card-head"><h2>Doel & activiteit</h2></div>
        <label class="field"><span>Doel</span>${sel('goal', GOALS, p.goal)}</label>
        <label class="field"><span>Activiteitsniveau</span>${sel('activity', ACTIVITY_LEVELS, p.activity)}</label>
        <div class="form-grid">
          <label class="field"><span>Trainingen per week</span><input class="input" inputmode="numeric" data-change="weeklyWorkouts" value="${p.weeklyWorkouts}"></label>
          <label class="field"><span>Rusttijd tussen sets</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="restSec" value="${p.restSec}"><em>sec</em></div></label>
        </div>
      </section>

      <section class="card">
        <div class="card-head"><h2>Dagelijkse doelen</h2></div>
        <div class="segmented" style="margin-bottom:12px">
          <button data-act="auto" data-v="1" aria-pressed="${p.autoTargets}">Automatisch</button>
          <button data-act="auto" data-v="0" aria-pressed="${!p.autoTargets}">Handmatig</button>
        </div>
        ${p.autoTargets ? `
          <ul class="list">
            <li class="list-item"><div class="main"><div class="title">Ruststofwisseling</div><div class="meta">Mifflin-St Jeor-formule</div></div><div class="end tnum">${fmt(calc.bmr)} kcal</div></li>
            <li class="list-item"><div class="main"><div class="title">Verbruik per dag</div><div class="meta">× activiteitsfactor ${String(p.activity).replace('.', ',')}</div></div><div class="end tnum">${fmt(calc.tdee)} kcal</div></li>
            <li class="list-item"><div class="main"><div class="title">Calorie-doel</div><div class="meta">${esc(GOALS.find((g) => g.value === p.goal)?.label || '')}</div></div><div class="end tnum">${fmt(t.kcal)} kcal</div></li>
            <li class="list-item"><div class="main"><div class="title"><i class="key p" style="display:inline-block;width:8px;height:8px;border-radius:2px;margin-right:6px"></i>Eiwit</div><div class="meta">${p.goal.startsWith('lose') ? '2,0' : '1,6'} g per kg lichaamsgewicht</div></div><div class="end tnum">${fmt(t.p)} g</div></li>
            <li class="list-item"><div class="main"><div class="title"><i class="key f" style="display:inline-block;width:8px;height:8px;border-radius:2px;margin-right:6px"></i>Vet</div><div class="meta">27 % van je calorieën</div></div><div class="end tnum">${fmt(t.f)} g</div></li>
            <li class="list-item"><div class="main"><div class="title"><i class="key c" style="display:inline-block;width:8px;height:8px;border-radius:2px;margin-right:6px"></i>Koolhydraten</div><div class="meta">de rest</div></div><div class="end tnum">${fmt(t.c)} g</div></li>
            <li class="list-item"><div class="main"><div class="title">Water</div><div class="meta">± 35 ml per kg</div></div><div class="end tnum">${fmt(t.waterMl)} ml</div></li>
          </ul>
          <p class="muted small" style="margin:6px 0 0">Dit is een schatting. Houd 2–3 weken je gewichtstrend in de gaten: gaat het te snel of te langzaam, pas dan je doel of activiteitsniveau aan.</p>`
        : `
          <div class="form-grid">
            <label class="field"><span>Calorieën</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="t-kcal" value="${t.kcal}"><em>kcal</em></div></label>
            <label class="field"><span>Eiwit</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="t-p" value="${t.p}"><em>g</em></div></label>
            <label class="field"><span>Koolhydraten</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="t-c" value="${t.c}"><em>g</em></div></label>
            <label class="field"><span>Vet</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="t-f" value="${t.f}"><em>g</em></div></label>
            <label class="field"><span>Water</span><div class="input-unit"><input class="input" inputmode="numeric" data-change="t-waterMl" value="${t.waterMl}"><em>ml</em></div></label>
          </div>
          <p class="muted small" style="margin:0">Macro's tellen op tot ${fmt(t.p * 4 + t.c * 4 + t.f * 9)} kcal.</p>`}
      </section>

      

      <section class="card">
        <div class="card-head"><h2>Back-up</h2></div>
        <p class="muted small" style="margin-top:0">Je gegevens staan alleen op dit toestel. Maak af en toe een back-up (bijv. naar iCloud Drive of Bestanden), zeker voordat je de app verwijdert of van telefoon wisselt.</p>
        <div class="btn-row">
          <button class="btn" data-act="export">${icon('download')} Exporteer</button>
          <label class="btn">${icon('upload')} Importeer<input type="file" accept="application/json,.json" data-change="import" hidden></label>
        </div>
        <p class="muted small" data-storage style="margin-bottom:0"></p>
      </section>

      <section class="card">
        <div class="card-head"><h2>Over de app</h2></div>
        <p class="small muted" style="margin-top:0">${isStandalone() ? 'Je gebruikt FitLog als app vanaf je beginscherm.' : isIOS() ? 'Tip: tik in Safari op Deel → <b>Zet op beginscherm</b> om FitLog als app te gebruiken.' : 'Installeer FitLog via het menu van je browser (“App installeren” / “Toevoegen aan startscherm”).'}</p>
        <p class="small muted">Productinformatie: <a href="https://world.openfoodfacts.org" target="_blank" rel="noopener">Open Food Facts</a>, beschikbaar onder de Open Database License. Barcodescanner: ZXing (open source).</p>
        <p class="small muted">FitLog geeft algemene richtlijnen en is geen medisch advies.</p>
        <button class="btn danger block" data-act="reset">${icon('trash')} Alle gegevens wissen</button>
      </section>
    `,
    mount(root) {
      const el = root.querySelector('[data-storage]');
      if (navigator.storage && navigator.storage.estimate) {
        Promise.all([navigator.storage.estimate(), navigator.storage.persisted ? navigator.storage.persisted() : false])
          .then(([est, persisted]) => {
            const kb = new Blob([localStorage.getItem('fitlog.v1') || '']).size / 1024;
            el.textContent = `Gegevens: ${fmt(kb)} kB · ${persisted ? 'opslag beschermd tegen opruimen' : 'opslag kan door de browser worden opgeruimd – maak back-ups'}${est.quota ? '' : ''}`;
          })
          .catch(() => {});
      }
    },
  };
}

function setProfile(field, value, recalc = true) {
  update((s) => (s.profile[field] = value));
  if (recalc) recalcTargets();
}

export const actions = {
  accent(el) {
    applyAccent(el.dataset.v);
    setProfile('accent', el.dataset.v, false);
  },
  gymReminders(el) {
    setProfile('gymReminders', el.dataset.v === '1', false);
  },
  gymDay(el) {
    const d = Number(el.dataset.v);
    const days = new Set(state.profile.gymDays || []);
    if (days.has(d)) days.delete(d); else days.add(d);
    setProfile('gymDays', [...days], false);
  },
  sex(el) {
    setProfile('sex', el.dataset.v);
  },
  auto(el) {
    setProfile('autoTargets', el.dataset.v === '1');
  },
  theme(el) {
    setProfile('theme', el.dataset.v, false);
  },
  async export() {
    await downloadFile(`fitlog-backup-${todayKey()}.json`, exportJSON());
  },
  reset() {
    if (!confirm('Weet je het zeker? Alle trainingen, voeding en metingen worden gewist.')) return;
    if (!confirm('Echt alles wissen? Dit kan niet ongedaan worden gemaakt.')) return;
    resetAll();
    toast('Alle gegevens zijn gewist');
    setTimeout(openOnboarding, 300);
  },
};

const intIn = (min, max) => (v) => {
  const n = Math.round(num(v));
  return Number.isFinite(n) ? Math.min(max, Math.max(min, n)) : null;
};

export const inputs = {
  gymTime(el) {
    if (/^\d{2}:\d{2}$/.test(el.value)) setProfile('gymTime', el.value, false);
  },
  name(el) {
    setProfile('name', el.value.trim(), false);
  },
  birthYear(el) {
    const v = intIn(1920, new Date().getFullYear() - 12)(el.value);
    if (v) setProfile('birthYear', v);
  },
  heightCm(el) {
    const v = intIn(120, 230)(el.value);
    if (v) setProfile('heightCm', v);
  },
  weight(el) {
    const v = num(el.value);
    if (v > 20 && v < 400) {
      setWeight(todayKey(), v);
      update((s) => (s.profile.weightKg = Math.round(v * 10) / 10));
      recalcTargets();
    }
  },
  goalWeightKg(el) {
    const v = num(el.value);
    setProfile('goalWeightKg', v > 20 && v < 400 ? Math.round(v * 10) / 10 : null, false);
  },
  goal(el) {
    setProfile('goal', el.value);
  },
  activity(el) {
    setProfile('activity', Number(el.value));
  },
  weeklyWorkouts(el) {
    const v = intIn(1, 14)(el.value);
    if (v) setProfile('weeklyWorkouts', v, false);
  },
  restSec(el) {
    const v = intIn(0, 600)(el.value);
    if (v != null) setProfile('restSec', v, false);
  },
  't-kcal'(el) { setTarget('kcal', el.value, 800, 8000); },
  't-p'(el) { setTarget('p', el.value, 0, 500); },
  't-c'(el) { setTarget('c', el.value, 0, 1000); },
  't-f'(el) { setTarget('f', el.value, 0, 400); },
  't-waterMl'(el) { setTarget('waterMl', el.value, 0, 8000); },
  async import(el) {
    const file = el.files?.[0];
    if (!file) return;
    try {
      const data = JSON.parse(await file.text());
      if (!data || typeof data !== 'object' || !data.profile) throw new Error('Geen FitLog-back-up');
      if (!confirm('Back-up importeren? Je huidige gegevens worden vervangen.')) return;
      delete data.app;
      delete data.exportedAt;
      replaceState(data);
      toast('Back-up geïmporteerd');
    } catch (err) {
      toast('Dit bestand is geen geldige FitLog-back-up');
    } finally {
      el.value = '';
    }
  },
};

function setTarget(key, value, min, max) {
  const v = intIn(min, max)(value);
  if (v == null) return;
  update((s) => (s.profile.targets[key] = v));
}

// ---------------------------------------------------------------------
// Eerste keer openen
// ---------------------------------------------------------------------
export function openOnboarding() {
  const p = state.profile;
  const draft = { sex: p.sex, birthYear: p.birthYear, heightCm: p.heightCm, weightKg: currentWeight(), activity: p.activity, goal: p.goal };
  openSheet({
    title: 'Welkom bij FitLog',
    full: true,
    left: { label: 'Later', act: 'later' },
    right: { label: 'Start', act: 'submit' },
    body: () => `
      <p class="muted" style="margin-top:0">Vul een paar gegevens in, dan berekent FitLog je calorie- en eiwitdoel. Alles blijft op je telefoon.</p>
      <form data-submit="save">
        <div class="field"><span>Geslacht</span>
          <div class="segmented">
            <button type="button" data-act="sex" data-v="m" aria-pressed="${draft.sex === 'm'}">Man</button>
            <button type="button" data-act="sex" data-v="v" aria-pressed="${draft.sex === 'v'}">Vrouw</button>
          </div>
        </div>
        <div class="form-grid">
          <label class="field"><span>Geboortejaar</span><input class="input" name="birthYear" inputmode="numeric" value="${draft.birthYear}" required></label>
          <label class="field"><span>Lengte</span><div class="input-unit"><input class="input" name="heightCm" inputmode="numeric" value="${draft.heightCm}" required><em>cm</em></div></label>
          <label class="field"><span>Gewicht</span><div class="input-unit"><input class="input" name="weightKg" inputmode="decimal" value="${String(draft.weightKg).replace('.', ',')}" required><em>kg</em></div></label>
          <label class="field"><span>Trainingen/week</span><input class="input" name="weekly" inputmode="numeric" value="${p.weeklyWorkouts}"></label>
        </div>
        <label class="field"><span>Wat is je doel?</span><select class="input" name="goal">${GOALS.map((g) => `<option value="${g.value}" ${g.value === draft.goal ? 'selected' : ''}>${esc(g.label)} – ${esc(g.hint)}</option>`).join('')}</select></label>
        <label class="field"><span>Hoe actief ben je?</span><select class="input" name="activity">${ACTIVITY_LEVELS.map((a) => `<option value="${a.value}" ${a.value === draft.activity ? 'selected' : ''}>${esc(a.label)} – ${esc(a.hint)}</option>`).join('')}</select></label>
        <button class="btn primary block">Bereken mijn doelen</button>
      </form>`,
    actions: {
      sex(el, _, sheet) {
        draft.sex = el.dataset.v;
        sheet.body.querySelectorAll('[data-act="sex"]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.v === draft.sex)));
      },
      later(_, __, sheet) {
        update((s) => (s.profile.onboarded = true));
        sheet.close();
      },
      submit(_, __, sheet) {
        sheet.body.querySelector('form').requestSubmit();
      },
      save(form, _, sheet) {
        const fd = new FormData(form);
        const kg = num(fd.get('weightKg'));
        const height = intIn(120, 230)(fd.get('heightCm'));
        const year = intIn(1920, new Date().getFullYear() - 12)(fd.get('birthYear'));
        if (!(kg > 20 && kg < 400) || !height || !year) return toast('Controleer je gegevens');
        update((s) => {
          Object.assign(s.profile, {
            sex: draft.sex,
            birthYear: year,
            heightCm: height,
            weightKg: Math.round(kg * 10) / 10,
            goal: String(fd.get('goal')),
            activity: Number(fd.get('activity')),
            weeklyWorkouts: intIn(1, 14)(fd.get('weekly')) || 3,
            autoTargets: true,
            onboarded: true,
          });
        });
        setWeight(todayKey(), kg);
        recalcTargets();
        sheet.close();
        const t = state.profile.targets;
        toast(`Je doel: ${fmt(t.kcal)} kcal en ${fmt(t.p)} g eiwit per dag`, { ms: 4500 });
      },
    },
  });
}
