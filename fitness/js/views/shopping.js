// Boodschappenlijst: "body is made in the kitchen".
// - Lijst per afdeling, afvinken in de winkel, delen als tekst.
// - Weekpakketten (eiwitrijk / blok- of examenweek / budget), hoeveelheden op basis van je eiwitdoel.
// - Snel aanvullen met wat je vaak eet.

import { state, update, getFood } from '../store.js';
import { icon, openSheet, toast } from '../ui.js';
import { esc, uid, todayKey, addDays } from '../util.js';

export const CATEGORIES = ['Vlees, vis & eiwit', 'Zuivel & eieren', 'Groente & fruit', 'Brood, granen & pasta', 'Snel & makkelijk', 'Overig'];

const CATEGORY_BY_FOOD = {
  'Vlees, vis & eiwit': ['kipfilet-rauw', 'kipfilet-bereid', 'gehakt-mager', 'gehakt-hoh', 'zalm', 'tonijn', 'ham', 'kipbeleg', 'tofu', 'kidneybonen', 'linzen', 'whey'],
  'Zuivel & eieren': ['ei', 'halfvolle-melk', 'magere-kwark', 'skyr', 'yoghurt', 'kaas-48', 'kaas-30', 'roomboter'],
  'Groente & fruit': ['banaan', 'appel', 'sinaasappel', 'blauwe-bessen', 'aardbeien', 'avocado', 'broccoli', 'spinazie', 'tomaat', 'komkommer', 'paprika', 'wortel', 'aardappel', 'zoete-aardappel'],
  'Brood, granen & pasta': ['havermout', 'muesli', 'cornflakes', 'volkorenbrood', 'bruinbrood', 'witbrood', 'rijstwafel', 'rijst-wit', 'rijst-zv', 'pasta', 'pasta-vk'],
};

export function categoryForFood(foodId) {
  const id = String(foodId || '').replace(/^basis:/, '');
  for (const [cat, ids] of Object.entries(CATEGORY_BY_FOOD)) if (ids.includes(id)) return cat;
  return 'Overig';
}

const ceilTo = (v, step) => Math.max(step, Math.ceil(v / step) * step);
const kgText = (g) => (g >= 1000 ? `${String(Math.round(g / 100) / 10).replace('.', ',')} kg` : `${g} g`);

/** Weekpakketten. Eiwitbronnen schalen mee met je eiwitdoel (± 60 % van je weekeiwit uit deze basis). */
export const PACKS = [
  {
    id: 'eiwit',
    name: 'Eiwitrijke week',
    hint: 'Zelf koken, alles voor een week',
    items(p) {
      const weekP = p * 7 * 0.6;
      return [
        ['Kipfilet', kgText(ceilTo(((weekP * 0.4) / 23.5) * 100, 100)), 'Vlees, vis & eiwit'],
        ['Magere kwark', `${ceilTo(((weekP * 0.3) / 10) * 100, 500) / 500} × 500 g`, 'Zuivel & eieren'],
        ['Eieren', `${ceilTo((weekP * 0.15) / 6.9, 6)} stuks`, 'Zuivel & eieren'],
        ['Tonijn in water', `${Math.ceil((weekP * 0.15) / 30)} blikjes`, 'Vlees, vis & eiwit'],
        ['Havermout', '500 g', 'Brood, granen & pasta'],
        ['Zilvervliesrijst', '1 kg', 'Brood, granen & pasta'],
        ['Volkorenpasta', '500 g', 'Brood, granen & pasta'],
        ['Broccoli', '1 kg', 'Groente & fruit'],
        ['Spinazie', '600 g', 'Groente & fruit'],
        ['Paprika', '4 stuks', 'Groente & fruit'],
        ['Bananen', '7 stuks', 'Groente & fruit'],
        ['Blauwe bessen', '2 bakjes', 'Groente & fruit'],
      ];
    },
  },
  {
    id: 'blok',
    name: 'Blok- of examenweek',
    hint: 'Snel & makkelijk: max. 5 minuten per maaltijd',
    items(p) {
      const weekP = p * 7 * 0.6;
      return [
        ['Skyr naturel', `${ceilTo(((weekP * 0.3) / 11) * 100, 450) / 450} × 450 g`, 'Zuivel & eieren'],
        ['Kipreepjes (gegaard, koelvak)', kgText(ceilTo(((weekP * 0.3) / 24) * 100, 200)), 'Snel & makkelijk'],
        ['Eieren (om te koken voor de hele week)', `${ceilTo((weekP * 0.15) / 6.9, 6)} stuks`, 'Zuivel & eieren'],
        ['Tonijn in water', `${Math.ceil((weekP * 0.15) / 30)} blikjes`, 'Vlees, vis & eiwit'],
        ['Whey proteïne (shake)', '1 zak', 'Snel & makkelijk'],
        ['Magnetronrijst (zilvervlies)', '5 zakjes', 'Snel & makkelijk'],
        ['Volkoren wraps', '2 pakken', 'Brood, granen & pasta'],
        ['Havermout (overnight oats)', '500 g', 'Brood, granen & pasta'],
        ['Diepvries wokgroente', '2 zakken', 'Snel & makkelijk'],
        ['Voorgesneden salade', '3 zakken', 'Groente & fruit'],
        ['Bananen', '7 stuks', 'Groente & fruit'],
        ['Notenmix (ongezouten)', '200 g', 'Snel & makkelijk'],
        ['Rijstwafels', '1 pak', 'Brood, granen & pasta'],
      ];
    },
  },
  {
    id: 'budget',
    name: 'Budgetweek',
    hint: 'Goedkope eiwitbronnen, toch genoeg eiwit',
    items(p) {
      const weekP = p * 7 * 0.6;
      return [
        ['Eieren', `${ceilTo((weekP * 0.25) / 6.9, 10)} stuks`, 'Zuivel & eieren'],
        ['Magere kwark (huismerk)', `${ceilTo(((weekP * 0.35) / 10) * 100, 500) / 500} × 500 g`, 'Zuivel & eieren'],
        ['Kipdijfilet of kipfilet (grootverpakking)', kgText(ceilTo(((weekP * 0.25) / 22) * 100, 250)), 'Vlees, vis & eiwit'],
        ['Linzen of kidneybonen (blik)', `${Math.ceil((weekP * 0.15) / 9)} blikken`, 'Vlees, vis & eiwit'],
        ['Havermout (huismerk)', '1 kg', 'Brood, granen & pasta'],
        ['Witte rijst', '1 kg', 'Brood, granen & pasta'],
        ['Aardappelen', '2,5 kg', 'Groente & fruit'],
        ['Diepvriesspinazie', '1 zak', 'Groente & fruit'],
        ['Wortels', '1 kg', 'Groente & fruit'],
        ['Bananen', '7 stuks', 'Groente & fruit'],
      ];
    },
  },
];

// ---------------------------------------------------------------------
// Acties op de lijst
// ---------------------------------------------------------------------
function list() {
  if (!Array.isArray(state.shopping)) state.shopping = [];
  return state.shopping;
}

/** Voegt toe of werkt de hoeveelheid bij als het product al (niet afgevinkt) op de lijst staat. */
export function addShopping(name, amount = '', category = 'Overig', foodId = null) {
  const clean = String(name || '').trim();
  if (!clean) return false;
  let added = false;
  update((s) => {
    if (!Array.isArray(s.shopping)) s.shopping = [];
    const existing = s.shopping.find((i) => !i.checked && i.name.toLowerCase() === clean.toLowerCase());
    if (existing) {
      if (amount) existing.amount = amount;
    } else {
      s.shopping.push({ id: uid(), name: clean, amount, category, foodId, checked: false });
      added = true;
    }
  });
  return added;
}

export function addFood(food) {
  const amount = food.serving ? '' : '';
  const ok = addShopping(food.brand ? `${food.name} (${food.brand})` : food.name, amount, categoryForFood(food.id), food.id);
  toast(ok ? `${food.name} staat op je boodschappenlijst` : `${food.name} stond er al op`);
}

function addPack(pack) {
  const items = pack.items(state.profile.targets.p || 120);
  let n = 0;
  items.forEach(([name, amount, cat]) => { if (addShopping(name, amount, cat)) n++; });
  toast(`${pack.name}: ${n} nieuwe producten toegevoegd`);
}

function addFrequent() {
  const from = addDays(todayKey(), -14);
  const counts = new Map();
  state.foodLog.filter((e) => e.date >= from && e.foodId).forEach((e) => counts.set(e.foodId, (counts.get(e.foodId) || 0) + 1));
  const top = [...counts.entries()].sort((a, b) => b[1] - a[1]).slice(0, 12);
  let n = 0;
  top.forEach(([foodId]) => {
    const f = getFood(foodId);
    if (f && addShopping(f.brand ? `${f.name} (${f.brand})` : f.name, '', categoryForFood(f.id), f.id)) n++;
  });
  toast(n ? `${n} producten die je vaak eet toegevoegd` : 'Log eerst een paar dagen je eten, dan weet ik wat je vaak eet');
}

function shareText() {
  const lines = ['Boodschappenlijst (FitLog)', ''];
  for (const cat of CATEGORIES) {
    const items = list().filter((i) => (i.category || 'Overig') === cat && !i.checked);
    if (!items.length) continue;
    lines.push(cat.toUpperCase());
    items.forEach((i) => lines.push(`- ${i.name}${i.amount ? ` (${i.amount})` : ''}`));
    lines.push('');
  }
  return lines.join('\n').trim();
}

// ---------------------------------------------------------------------
// Scherm
// ---------------------------------------------------------------------
export function openShopping() {
  openSheet({
    title: 'Boodschappen',
    full: true,
    body: () => {
      const items = list();
      const open = items.filter((i) => !i.checked).length;
      const groups = CATEGORIES.map((cat) => {
        const inCat = items.filter((i) => (i.category || 'Overig') === cat)
          .sort((a, b) => Number(a.checked) - Number(b.checked));
        if (!inCat.length) return '';
        return `<div class="section-title">${esc(cat)}</div>
          <div class="card" style="padding-top:4px;padding-bottom:4px">${inCat.map((i) => `
            <div class="list-item shop-item ${i.checked ? 'checked' : ''}">
              <button class="shop-check" data-act="toggle" data-id="${esc(i.id)}" aria-pressed="${i.checked}" aria-label="Afvinken">${icon('check')}</button>
              <div class="main"><div class="title">${esc(i.name)}</div>${i.amount ? `<div class="meta">${esc(i.amount)}</div>` : ''}</div>
              <button class="icon-btn" data-act="remove" data-id="${esc(i.id)}" aria-label="Verwijder">${icon('x')}</button>
            </div>`).join('')}</div>`;
      }).join('');
      return `
        <form data-submit="add" class="row" style="margin-bottom:12px">
          <input class="input" name="name" placeholder="Product toevoegen…" autocomplete="off" style="flex:1">
          <button class="btn primary" aria-label="Toevoegen">${icon('plus')}</button>
        </form>
        <div class="section-title" style="margin-top:4px">Snel vullen</div>
        <div class="stack">
          ${PACKS.map((p) => `<button class="btn block pack-btn" data-act="pack" data-id="${p.id}"><span><b>${esc(p.name)}</b><small>${esc(p.hint)}</small></span>${icon('plus')}</button>`).join('')}
          <button class="btn block pack-btn" data-act="frequent"><span><b>Wat ik vaak eet</b><small>Top-producten uit je voedingsdagboek (14 dagen)</small></span>${icon('plus')}</button>
        </div>
        ${items.length ? groups : '<div class="empty" style="margin-top:12px">Je lijst is leeg. Kies hierboven een weekpakket of typ een product.</div>'}
        ${items.length ? `<div class="btn-row" style="margin-top:14px">
          <button class="btn" data-act="share" ${open ? '' : 'disabled'}>${icon('share')} Deel lijst</button>
          <button class="btn" data-act="clearChecked" ${items.length - open ? '' : 'disabled'}>Wis afgevinkt</button>
        </div>
        <button class="btn danger block" data-act="clearAll" style="margin-top:6px">Hele lijst wissen</button>` : ''}
        <p class="muted small">Tip: open een product bij Voeding en tik op "Op boodschappenlijst".</p>`;
    },
    actions: {
      add(form, _, sheet) {
        const name = new FormData(form).get('name');
        if (addShopping(name)) sheet.render();
        const input = sheet.body.querySelector('input[name=name]');
        if (input) { input.value = ''; input.focus(); }
      },
      toggle(el, _, sheet) {
        update((s) => { const i = s.shopping.find((x) => x.id === el.dataset.id); if (i) i.checked = !i.checked; });
        sheet.render();
      },
      remove(el, _, sheet) {
        update((s) => { s.shopping = s.shopping.filter((x) => x.id !== el.dataset.id); });
        sheet.render();
      },
      pack(el, _, sheet) {
        addPack(PACKS.find((p) => p.id === el.dataset.id));
        sheet.render();
      },
      frequent(_, __, sheet) {
        addFrequent();
        sheet.render();
      },
      async share() {
        const text = shareText();
        try {
          if (navigator.share) await navigator.share({ title: 'Boodschappenlijst', text });
          else { await navigator.clipboard.writeText(text); toast('Lijst gekopieerd'); }
        } catch (err) {
          if (err && err.name !== 'AbortError') toast('Delen lukte niet');
        }
      },
      clearChecked(_, __, sheet) {
        update((s) => { s.shopping = s.shopping.filter((x) => !x.checked); });
        sheet.render();
      },
      clearAll(_, __, sheet) {
        if (!confirm('Hele boodschappenlijst wissen?')) return;
        update((s) => { s.shopping = []; });
        sheet.render();
      },
    },
  });
}
