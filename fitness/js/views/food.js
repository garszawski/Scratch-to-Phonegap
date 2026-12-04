// Voeding: dagboek per maaltijd, zoeken (eigen lijst + Open Food Facts), barcodescanner,
// eigen producten, snel toevoegen en water.

import {
  state, update, getFood, saveFood, allLocalFoods, touchRecent, toggleFav, nutrientsFor,
  entriesFor, totalsFor, waterFor,
} from '../store.js';
import { BASE_FOODS } from '../data/foods.js';
import { searchProducts, lookupBarcode } from '../off.js';
import { startScanner, scanImageFile } from '../scanner.js';
import { openShopping, addFood as addFoodToShopping } from './shopping.js';
import { icon, openSheet, toast, meter, ring } from '../ui.js';
import { esc, uid, todayKey, addDays, fmtDateRelative, fmtDateLong, fmt, num, round1, debounce, sum } from '../util.js';

export const MEALS = [
  { key: 'ontbijt', label: 'Ontbijt', emoji: '🌅' },
  { key: 'lunch', label: 'Lunch', emoji: '🥪' },
  { key: 'diner', label: 'Avondeten', emoji: '🍽️' },
  { key: 'snack', label: 'Tussendoor', emoji: '🍎' },
];

export function defaultMeal() {
  const h = new Date().getHours() + new Date().getMinutes() / 60;
  if (h < 10.5) return 'ontbijt';
  if (h < 14.5) return 'lunch';
  if (h >= 17 && h < 21) return 'diner';
  return 'snack';
}

let viewDate = todayKey();

// ---------------------------------------------------------------------
// Overzicht
// ---------------------------------------------------------------------
export function render({ params }) {
  if (params[0] && /^\d{4}-\d{2}-\d{2}$/.test(params[0])) viewDate = params[0];
  else viewDate = todayKey();
  const date = viewDate;
  const t = state.profile.targets;
  const tot = totalsFor(date);
  const left = t.kcal - tot.kcal;
  const entries = entriesFor(date);
  const water = waterFor(date);

  const mealCards = MEALS.map((m) => {
    const list = entries.filter((e) => e.meal === m.key);
    const kcal = Math.round(sum(list, (e) => e.kcal));
    const yesterday = entriesFor(addDays(date, -1)).filter((e) => e.meal === m.key);
    return `
      <section class="card meal">
        <div class="card-head">
          <h2>${m.label}</h2>
          <span class="kcal tnum">${kcal ? fmt(kcal) + ' kcal' : ''}</span>
        </div>
        ${list.length ? `<ul class="list">${list.map(entryRow).join('')}</ul>` : ''}
        <div class="meal-actions">
          <button class="btn sm" data-act="add" data-meal="${m.key}">${icon('plus')} Toevoegen</button>
          ${!list.length && yesterday.length ? `<button class="btn sm ghost" data-act="copyYesterday" data-meal="${m.key}">${icon('copy')} Zelfde als gisteren</button>` : ''}
        </div>
      </section>`;
  }).join('');

  const cups = Math.max(1, Math.round(t.waterMl / 250));
  const fullCups = Math.min(cups, Math.floor(water / 250));

  return {
    header: `<h1><span class="sub">${esc(fmtDateLong(date))}</span>Voeding</h1>
      <button class="icon-btn" data-act="shopping" aria-label="Boodschappenlijst">${icon('cart')}</button>
      <button class="icon-btn" data-act="scan" aria-label="Scan barcode">${icon('barcode')}</button>`,
    html: `
      <div class="date-nav">
        <button class="icon-btn" data-act="prevDay" aria-label="Vorige dag">${icon('left')}</button>
        <div class="label">${esc(fmtDateRelative(date))}${date !== todayKey() ? `<small><a href="#/voeding">naar vandaag</a></small>` : ''}</div>
        <button class="icon-btn" data-act="nextDay" aria-label="Volgende dag">${icon('right')}</button>
      </div>

      <section class="card">
        <div class="kcal-summary">
          ${ring(tot.kcal, t.kcal, `<b class="tnum">${fmt(Math.abs(left))}</b><span>${left >= 0 ? 'kcal over' : 'kcal te veel'}</span>`)}
          <div class="facts">
            <div class="fact"><span>Doel</span><b>${fmt(t.kcal)}</b></div>
            <div class="fact"><span>Gegeten</span><b>${fmt(tot.kcal)}</b></div>
            <div class="fact"><span>${left >= 0 ? 'Resterend' : 'Boven doel'}</span><b class="${left >= 0 ? '' : 'delta-bad'}">${fmt(Math.abs(left))}</b></div>
          </div>
        </div>
        ${macroGrid(tot, t)}
      </section>

      ${mealCards}

      <section class="card">
        <div class="card-head"><h2>Water</h2><span class="kcal tnum muted">${fmt(water)} / ${fmt(t.waterMl)} ml</span></div>
        <div class="water-cups" aria-hidden="true">${Array.from({ length: cups }, (_, i) => `<span class="cup ${i < fullCups ? 'full' : ''}"></span>`).join('')}</div>
        <div class="btn-row">
          <button class="btn sm" data-act="water" data-ml="-250" ${water <= 0 ? 'disabled' : ''}>− 250 ml</button>
          <button class="btn sm primary" data-act="water" data-ml="250">+ 1 glas (250 ml)</button>
          <button class="btn sm" data-act="water" data-ml="500">+ 500 ml</button>
        </div>
      </section>
      <p class="muted small" style="text-align:center">Productdata van <a href="https://world.openfoodfacts.org" target="_blank" rel="noopener">Open Food Facts</a> (ODbL).</p>
    `,
  };
}

export function macroGrid(tot, t) {
  const m = (cls, label, val, goal) => `
    <div class="macro">
      <div class="top"><span><i class="key ${cls}"></i>${label}</span></div>
      <div class="val tnum"><b>${fmt(val)}</b> / ${fmt(goal)} g</div>
      ${meter(val, goal, cls + ' thin')}
    </div>`;
  return `<div class="macro-grid">${m('p', 'Eiwit', tot.p, t.p)}${m('c', 'Koolh.', tot.c, t.c)}${m('f', 'Vet', tot.f, t.f)}</div>`;
}

function entryRow(e) {
  const thumb = e.image ? `<img src="${esc(e.image)}" alt="" loading="lazy">` : esc(e.emoji || '🍽️');
  return `
    <button class="list-item" data-act="editEntry" data-id="${esc(e.id)}">
      <div class="thumb">${thumb}</div>
      <div class="main">
        <div class="title">${esc(e.name)}</div>
        <div class="meta">${e.grams ? fmt(e.grams) + ' g · ' : ''}E ${fmt(e.p)} · K ${fmt(e.c)} · V ${fmt(e.f)}</div>
      </div>
      <div class="end tnum">${fmt(e.kcal)}<small>kcal</small></div>
    </button>`;
}

export const actions = {
  prevDay() {
    location.hash = '#/voeding/' + addDays(viewDate, -1);
  },
  nextDay() {
    const next = addDays(viewDate, 1);
    location.hash = next === todayKey() ? '#/voeding' : '#/voeding/' + next;
  },
  add(el) {
    openAddFood({ meal: el.dataset.meal, date: viewDate });
  },
  shopping() {
    openShopping();
  },
  scan() {
    openScanner({ meal: defaultMeal(), date: viewDate });
  },
  editEntry(el) {
    const entry = state.foodLog.find((e) => e.id === el.dataset.id);
    if (!entry) return;
    const food = entry.foodId ? getFood(entry.foodId) : null;
    if (food) openAmount({ food, entry, meal: entry.meal, date: entry.date });
    else openQuickAdd({ entry, meal: entry.meal, date: entry.date });
  },
  copyYesterday(el) {
    const meal = el.dataset.meal;
    const src = entriesFor(addDays(viewDate, -1)).filter((e) => e.meal === meal);
    update((s) => {
      src.forEach((e) => s.foodLog.push({ ...e, id: uid(), date: viewDate, ts: Date.now() }));
    });
    toast(`${src.length} item(s) gekopieerd`);
  },
  water(el) {
    const ml = Number(el.dataset.ml);
    update((s) => {
      s.water[viewDate] = Math.max(0, (s.water[viewDate] || 0) + ml);
    });
  },
};

// ---------------------------------------------------------------------
// Product toevoegen: zoeken / recent / favorieten
// ---------------------------------------------------------------------
export function openAddFood({ meal = defaultMeal(), date = todayKey() } = {}) {
  let query = '';
  let tab = state.recentFoods.length ? 'recent' : 'basis';
  let online = { status: 'idle', results: [], query: '' };
  let reqId = 0;

  const foodRow = (f) => {
    const per = f.serving ? `${f.serving.label} (${f.serving.g} g) · ${fmt(nutrientsFor(f, f.serving.g).kcal)} kcal` : `100 g · ${fmt(f.per100.kcal)} kcal`;
    const thumb = f.image ? `<img src="${esc(f.image)}" alt="" loading="lazy">` : esc(f.emoji || '🍽️');
    return `<button class="list-item" data-act="pick" data-id="${esc(f.id)}">
      <div class="thumb">${thumb}</div>
      <div class="main"><div class="title">${esc(f.name)}</div><div class="meta">${f.brand ? esc(f.brand) + ' · ' : ''}${esc(per)}</div></div>
      ${state.favFoods.includes(f.id) ? `<span class="fav-star" aria-label="favoriet">${icon('star')}</span>` : ''}
    </button>`;
  };

  const listHtml = () => {
    const q = query.trim().toLowerCase();
    if (!q) {
      let items = [];
      if (tab === 'recent') items = state.recentFoods.map(getFood).filter(Boolean);
      if (tab === 'fav') items = state.favFoods.map(getFood).filter(Boolean);
      if (tab === 'eigen') items = Object.values(state.foods).filter((f) => f.source === 'custom');
      if (tab === 'basis') items = BASE_FOODS;
      if (!items.length) {
        const msg = { recent: 'Nog niets toegevoegd.', fav: 'Tik op de ster bij een product om het als favoriet te bewaren.', eigen: 'Nog geen eigen producten.', basis: '' }[tab];
        return `<div class="empty">${msg}</div>`;
      }
      return items.map(foodRow).join('');
    }
    const local = allLocalFoods().filter((f) => `${f.name} ${f.brand || ''}`.toLowerCase().includes(q)).slice(0, 30);
    const localIds = new Set(local.map((f) => f.id));
    let html = local.length ? `<div class="section-title" style="margin-top:10px">Op dit toestel</div>${local.map(foodRow).join('')}` : '';
    html += `<div class="section-title">Online · Open Food Facts</div>`;
    if (online.status === 'loading') html += `<div class="empty">Zoeken…</div>`;
    else if (online.status === 'error') html += `<div class="empty">${esc(online.error)}</div>`;
    else if (online.status === 'done') {
      const res = online.results.filter((f) => !localIds.has(f.id));
      html += res.length ? res.map(foodRow).join('') : `<div class="empty">Geen online resultaten voor “${esc(online.query)}”.</div>`;
    } else if (q.length < 3) html += `<div class="empty">Typ minstens 3 letters om online te zoeken.</div>`;
    return html;
  };

  const runOnline = debounce(async (sheet) => {
    const q = query.trim();
    if (q.length < 3) return;
    if (!navigator.onLine) {
      online = { status: 'error', error: 'Je bent offline. Zoeken in je eigen lijst werkt wel.', results: [], query: q };
      refresh(sheet);
      return;
    }
    const id = ++reqId;
    online = { status: 'loading', results: [], query: q };
    refresh(sheet);
    try {
      const results = await searchProducts(q);
      if (id !== reqId) return;
      online = { status: 'done', results, query: q };
    } catch (err) {
      if (id !== reqId) return;
      online = { status: 'error', error: 'Online zoeken lukt nu niet. Probeer het later of scan de barcode.', results: [], query: q };
    }
    refresh(sheet);
  }, 450);

  const refresh = (sheet) => {
    const box = sheet.body.querySelector('[data-list]');
    if (box) box.innerHTML = listHtml();
  };

  openSheet({
    title: MEALS.find((m) => m.key === meal)?.label || 'Toevoegen',
    full: true,
    body: () => `
      <div class="search">${icon('search')}<input type="search" placeholder="Zoek product of merk" data-input="q" value="${esc(query)}" autocomplete="off" enterkeyhint="search"></div>
      <div class="btn-row" style="margin:10px 0">
        <button class="btn sm" data-act="scan">${icon('barcode')} Scan</button>
        <button class="btn sm" data-act="custom">${icon('edit')} Eigen product</button>
        <button class="btn sm" data-act="quick">${icon('fire')} Snel</button>
      </div>
      <div class="segmented" data-tabs ${query ? 'hidden' : ''}>
        ${[['recent', 'Recent'], ['fav', 'Favorieten'], ['eigen', 'Eigen'], ['basis', 'Basis']].map(([k, l]) => `<button data-act="tab" data-tab="${k}" aria-pressed="${tab === k}">${l}</button>`).join('')}
      </div>
      <div data-list>${listHtml()}</div>`,
    inputs: {
      q(el, _, sheet) {
        query = el.value;
        sheet.body.querySelector('[data-tabs]').hidden = !!query;
        online = { status: 'idle', results: [], query: '' };
        reqId++;
        refresh(sheet);
        runOnline(sheet);
      },
    },
    actions: {
      tab(el, _, sheet) {
        tab = el.dataset.tab;
        sheet.body.querySelectorAll('[data-act="tab"]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.tab === tab)));
        refresh(sheet);
      },
      pick(el, _, sheet) {
        const id = el.dataset.id;
        const food = getFood(id) || online.results.find((f) => f.id === id);
        if (!food) return;
        openAmount({ food, meal, date, onDone: () => sheet.close() });
      },
      scan(_, __, sheet) {
        openScanner({ meal, date, onDone: () => sheet.close() });
      },
      custom(_, __, sheet) {
        openCustomFood({ meal, date, name: query, onDone: () => sheet.close() });
      },
      quick(_, __, sheet) {
        openQuickAdd({ meal, date, onDone: () => sheet.close() });
      },
    },
    onMount(sheet) {
      // Op iOS opent het toetsenbord alleen na een tik; daarom geen autofocus.
      if (!/iphone|ipad/i.test(navigator.userAgent)) sheet.body.querySelector('input')?.focus();
    },
  });
}

// ---------------------------------------------------------------------
// Hoeveelheid kiezen
// ---------------------------------------------------------------------
export function openAmount({ food, meal = defaultMeal(), date = todayKey(), entry = null, onDone }) {
  let grams = entry?.grams || food.serving?.g || 100;
  let selMeal = entry?.meal || meal;

  const preview = () => {
    const n = nutrientsFor(food, grams || 0);
    return `<div><b>${fmt(n.kcal)}</b><span>kcal</span></div><div><b>${fmt(n.p, 1)}</b><span>eiwit (g)</span></div><div><b>${fmt(n.c, 1)}</b><span>koolh. (g)</span></div><div><b>${fmt(n.f, 1)}</b><span>vet (g)</span></div>`;
  };
  const chips = () => {
    const opts = [];
    if (food.serving) {
      opts.push({ g: food.serving.g, label: `${food.serving.label} · ${food.serving.g} g` });
      opts.push({ g: food.serving.g * 2, label: `2× · ${food.serving.g * 2} g` });
    }
    [50, 100, 150, 200].forEach((g) => opts.push({ g, label: `${g} g` }));
    return opts.map((o) => `<button class="chip" data-act="grams" data-g="${o.g}" aria-pressed="${Math.round(grams) === Math.round(o.g)}">${esc(o.label)}</button>`).join('');
  };

  openSheet({
    title: entry ? 'Bewerken' : 'Hoeveelheid',
    right: { label: entry ? 'Bewaar' : 'Voeg toe', act: 'save' },
    left: { label: 'Terug' },
    body: () => `
      <div class="row" style="margin-bottom:12px">
        <div class="thumb">${food.image ? `<img src="${esc(food.image)}" alt="">` : esc(food.emoji || '🍽️')}</div>
        <div class="main" style="flex:1;min-width:0">
          <div style="font-weight:650;font-size:17px">${esc(food.name)}</div>
          <div class="muted small">${food.brand ? esc(food.brand) + ' · ' : ''}${fmt(food.per100.kcal)} kcal per 100 g</div>
        </div>
        <button class="icon-btn" data-act="fav" aria-pressed="${state.favFoods.includes(food.id)}" aria-label="Favoriet">${icon('star')}</button>
      </div>
      <label class="field"><span>Hoeveelheid</span>
        <div class="input-unit"><input class="input" inputmode="decimal" data-input="grams" value="${String(grams).replace('.', ',')}" enterkeyhint="done"><em>gram</em></div>
      </label>
      <div class="chips" data-chips style="margin-bottom:14px">${chips()}</div>
      <div class="nutri-preview" data-preview>${preview()}</div>
      <div class="field"><span class="muted small" style="display:block;margin-bottom:5px">Maaltijd</span>
        <div class="segmented">${MEALS.map((m) => `<button data-act="meal" data-meal="${m.key}" aria-pressed="${selMeal === m.key}">${m.label}</button>`).join('')}</div>
      </div>
      <button class="btn primary block" data-act="save" style="margin-top:6px">${entry ? 'Bewaar' : 'Voeg toe'}</button>
      <button class="btn block" data-act="toShopping" style="margin-top:6px">${icon('cart')} Op boodschappenlijst</button>
      ${entry ? `<button class="btn danger block" data-act="delete" style="margin-top:6px">${icon('trash')} Verwijderen</button>` : ''}
    `,
    inputs: {
      grams(el, _, sheet) {
        const v = num(el.value);
        grams = Number.isFinite(v) && v >= 0 ? v : 0;
        sheet.body.querySelector('[data-preview]').innerHTML = preview();
        sheet.body.querySelector('[data-chips]').innerHTML = chips();
      },
    },
    actions: {
      grams(el, _, sheet) {
        grams = Number(el.dataset.g);
        sheet.body.querySelector('[data-input="grams"]').value = String(grams);
        sheet.body.querySelector('[data-preview]').innerHTML = preview();
        sheet.body.querySelector('[data-chips]').innerHTML = chips();
      },
      meal(el, _, sheet) {
        selMeal = el.dataset.meal;
        sheet.body.querySelectorAll('[data-act="meal"]').forEach((b) => b.setAttribute('aria-pressed', String(b.dataset.meal === selMeal)));
      },
      toShopping() {
        addFoodToShopping(food);
      },
      fav(_, __, sheet) {
        if (!getFood(food.id)) saveFood(food);
        toggleFav(food.id);
        sheet.render();
      },
      save(_, __, sheet) {
        if (!grams || grams <= 0) return toast('Vul een hoeveelheid in');
        if (food.source === 'off' && !state.foods[food.id]) saveFood(food); // bewaren voor offline gebruik
        const n = nutrientsFor(food, grams);
        update((s) => {
          if (entry) {
            Object.assign(s.foodLog.find((e) => e.id === entry.id) || {}, { grams: round1(grams), meal: selMeal, ...n });
          } else {
            s.foodLog.push({
              id: uid(), date, meal: selMeal, foodId: food.id, name: food.name, brand: food.brand || '',
              emoji: food.emoji || '', image: food.image || '', grams: round1(grams), ...n, ts: Date.now(),
            });
          }
          touchRecent(food.id);
        });
        sheet.close();
        onDone?.();
        if (!entry) toast(`${food.name} toegevoegd`);
      },
      delete(_, __, sheet) {
        update((s) => (s.foodLog = s.foodLog.filter((e) => e.id !== entry.id)));
        sheet.close();
        toast('Verwijderd', {
          action: { label: 'Ongedaan maken', fn: () => update((s) => s.foodLog.push(entry)) },
        });
      },
    },
  });
}

// ---------------------------------------------------------------------
// Eigen product
// ---------------------------------------------------------------------
export function openCustomFood({ meal, date, name = '', barcode = '', onDone, food = null }) {
  const f = food || { name, brand: '', barcode, per100: { kcal: '', p: '', c: '', f: '' }, serving: null };
  openSheet({
    title: food ? 'Product bewerken' : 'Eigen product',
    full: true,
    left: { label: 'Annuleer' },
    right: { label: 'Bewaar', act: 'submit' },
    body: () => `
      <form data-submit="save" id="custom-food-form">
        ${barcode ? `<p class="muted small" style="margin-top:0">Barcode ${esc(barcode)} staat nog niet in Open Food Facts. Neem de waarden over van het etiket.</p>` : ''}
        <label class="field"><span>Naam *</span><input class="input" name="name" required maxlength="80" value="${esc(f.name)}" placeholder="Bijv. Proteïnepudding"></label>
        <label class="field"><span>Merk</span><input class="input" name="brand" maxlength="60" value="${esc(f.brand || '')}"></label>
        <div class="section-title" style="margin-top:4px">Per 100 gram (zie etiket)</div>
        <div class="form-grid">
          <label class="field"><span>Energie *</span><div class="input-unit"><input class="input" name="kcal" inputmode="decimal" required value="${esc(f.per100.kcal)}"><em>kcal</em></div></label>
          <label class="field"><span>Eiwit</span><div class="input-unit"><input class="input" name="p" inputmode="decimal" value="${esc(f.per100.p)}"><em>g</em></div></label>
          <label class="field"><span>Koolhydraten</span><div class="input-unit"><input class="input" name="c" inputmode="decimal" value="${esc(f.per100.c)}"><em>g</em></div></label>
          <label class="field"><span>Vet</span><div class="input-unit"><input class="input" name="f" inputmode="decimal" value="${esc(f.per100.f)}"><em>g</em></div></label>
        </div>
        <div class="section-title" style="margin-top:4px">Portie (optioneel)</div>
        <div class="form-grid">
          <label class="field"><span>Omschrijving</span><input class="input" name="servingLabel" maxlength="30" placeholder="1 stuk" value="${esc(f.serving?.label || '')}"></label>
          <label class="field"><span>Gewicht</span><div class="input-unit"><input class="input" name="servingG" inputmode="decimal" value="${esc(f.serving?.g || '')}"><em>g</em></div></label>
        </div>
        <label class="field"><span>Barcode</span><input class="input" name="barcode" inputmode="numeric" value="${esc(f.barcode || barcode)}"></label>
        <button class="btn primary block">Bewaar product</button>
      </form>`,
    actions: {
      submit(_, __, sheet) {
        sheet.body.querySelector('form').requestSubmit();
      },
      save(form, _, sheet) {
        const fd = new FormData(form);
        const kcal = num(fd.get('kcal'));
        const nm = String(fd.get('name') || '').trim();
        if (!nm || !Number.isFinite(kcal)) return toast('Naam en energie zijn verplicht');
        const sg = num(fd.get('servingG'));
        const product = saveFood({
          id: food?.id || 'custom:' + uid(),
          name: nm,
          brand: String(fd.get('brand') || '').trim(),
          barcode: String(fd.get('barcode') || '').replace(/\D/g, ''),
          emoji: '🥫',
          per100: { kcal: Math.round(kcal), p: round1(num(fd.get('p')) || 0), c: round1(num(fd.get('c')) || 0), f: round1(num(fd.get('f')) || 0) },
          serving: sg > 0 ? { label: String(fd.get('servingLabel') || '').trim() || '1 portie', g: round1(sg) } : null,
          source: 'custom',
        });
        sheet.close();
        if (meal) openAmount({ food: product, meal, date, onDone });
        else onDone?.();
      },
    },
  });
}

// ---------------------------------------------------------------------
// Snel toevoegen (alleen calorieën/macro's)
// ---------------------------------------------------------------------
export function openQuickAdd({ meal = defaultMeal(), date = todayKey(), entry = null, onDone } = {}) {
  openSheet({
    title: entry ? 'Bewerken' : 'Snel toevoegen',
    left: { label: 'Annuleer' },
    right: { label: 'Bewaar', act: 'submit' },
    body: () => `
      <form data-submit="save">
        <label class="field"><span>Omschrijving</span><input class="input" name="name" maxlength="60" value="${esc(entry?.name || '')}" placeholder="Bijv. Lunch op het werk"></label>
        <div class="form-grid">
          <label class="field"><span>Energie *</span><div class="input-unit"><input class="input" name="kcal" inputmode="decimal" required value="${entry ? entry.kcal : ''}"><em>kcal</em></div></label>
          <label class="field"><span>Eiwit</span><div class="input-unit"><input class="input" name="p" inputmode="decimal" value="${entry ? String(entry.p).replace('.', ',') : ''}"><em>g</em></div></label>
          <label class="field"><span>Koolhydraten</span><div class="input-unit"><input class="input" name="c" inputmode="decimal" value="${entry ? String(entry.c).replace('.', ',') : ''}"><em>g</em></div></label>
          <label class="field"><span>Vet</span><div class="input-unit"><input class="input" name="f" inputmode="decimal" value="${entry ? String(entry.f).replace('.', ',') : ''}"><em>g</em></div></label>
        </div>
        <button class="btn primary block">${entry ? 'Bewaar' : 'Voeg toe'}</button>
        ${entry ? `<button type="button" class="btn danger block" data-act="delete" style="margin-top:6px">${icon('trash')} Verwijderen</button>` : ''}
      </form>`,
    actions: {
      submit(_, __, sheet) {
        sheet.body.querySelector('form').requestSubmit();
      },
      save(form, _, sheet) {
        const fd = new FormData(form);
        const kcal = num(fd.get('kcal'));
        if (!Number.isFinite(kcal) || kcal < 0) return toast('Vul de calorieën in');
        const data = {
          name: String(fd.get('name') || '').trim() || 'Snel toegevoegd',
          kcal: Math.round(kcal),
          p: round1(num(fd.get('p')) || 0),
          c: round1(num(fd.get('c')) || 0),
          f: round1(num(fd.get('f')) || 0),
        };
        update((s) => {
          if (entry) Object.assign(s.foodLog.find((e) => e.id === entry.id) || {}, data);
          else s.foodLog.push({ id: uid(), date, meal, foodId: null, emoji: '⚡', grams: null, ...data, ts: Date.now() });
        });
        sheet.close();
        onDone?.();
      },
      delete(_, __, sheet) {
        update((s) => (s.foodLog = s.foodLog.filter((e) => e.id !== entry.id)));
        sheet.close();
      },
    },
  });
}

// ---------------------------------------------------------------------
// Barcodescanner
// ---------------------------------------------------------------------
export function openScanner({ meal = defaultMeal(), date = todayKey(), onDone } = {}) {
  let stop = null;
  let handled = false;

  const handleCode = async (code, sheet) => {
    if (handled) return;
    handled = true;
    stop?.();
    const status = sheet.body.querySelector('[data-status]');
    if (status) status.textContent = `Barcode ${code} opzoeken…`;
    const local = Object.values(state.foods).find((f) => f.barcode === code);
    if (local) {
      sheet.close();
      return openAmount({ food: local, meal, date, onDone });
    }
    try {
      const res = await lookupBarcode(code);
      sheet.close();
      if (res && res.product) return openAmount({ food: res.product, meal, date, onDone });
      toast(res ? 'Product gevonden, maar zonder voedingswaarden' : 'Product niet gevonden');
      openCustomFood({ meal, date, barcode: code, name: res?.raw?.product_name || '', onDone });
    } catch (err) {
      handled = false;
      if (status) status.textContent = navigator.onLine ? 'Opzoeken mislukt. Probeer opnieuw.' : 'Je bent offline – barcode opzoeken heeft internet nodig.';
    }
  };

  openSheet({
    title: 'Scan barcode',
    full: true,
    body: () => `
      <div class="scanner"><video playsinline muted></video><div class="frame"></div><div class="scan-msg" data-status>Camera starten…</div></div>
      <form data-submit="manual" class="row" style="margin-bottom:10px">
        <input class="input" name="code" inputmode="numeric" placeholder="Of typ de barcode" autocomplete="off" style="flex:1">
        <button class="btn primary">Zoek</button>
      </form>
      <label class="btn block">${icon('camera')} Maak een foto van de barcode
        <input type="file" accept="image/*" capture="environment" data-change="photo" hidden>
      </label>
      <p class="muted small">Werkt de camera niet? Op iPhone: Instellingen › Safari › Camera › Sta toe. In de app op het beginscherm vraagt iOS de eerste keer om toestemming.</p>`,
    actions: {
      manual(form, _, sheet) {
        const code = String(new FormData(form).get('code') || '').replace(/\D/g, '');
        if (code.length < 8) return toast('Een barcode heeft 8 tot 14 cijfers');
        handleCode(code, sheet);
      },
    },
    inputs: {
      async photo(el, _, sheet) {
        const file = el.files?.[0];
        if (!file) return;
        const status = sheet.body.querySelector('[data-status]');
        status.textContent = 'Foto lezen…';
        try {
          const code = await scanImageFile(file);
          if (code) handleCode(code, sheet);
          else status.textContent = 'Geen barcode gevonden op de foto. Probeer dichterbij en scherp.';
        } catch (err) {
          status.textContent = 'Foto lezen mislukt.';
        }
      },
    },
    async onMount(sheet) {
      const video = sheet.body.querySelector('video');
      const status = sheet.body.querySelector('[data-status]');
      try {
        stop = await startScanner(video, (code) => handleCode(code, sheet), (msg) => (status.textContent = msg));
        if (!sheet.el.isConnected) stop();
      } catch (err) {
        console.warn(err);
        status.textContent = err && err.name === 'NotAllowedError' ? 'Geen toegang tot de camera.' : 'Camera niet beschikbaar. Typ de barcode of maak een foto.';
      }
    },
    onClose() {
      stop?.();
    },
  });
}
