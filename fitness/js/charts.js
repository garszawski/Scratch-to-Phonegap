// Lichtgewicht SVG-grafieken zonder externe bibliotheek.
// - Lijngrafiek: 2px lijnen, crosshair + tooltip die naar de dichtstbijzijnde datum springt.
// - Staafgrafiek: kolommen ≤ 24px, afgeronde top, tooltip per staaf.
// Teksten gebruiken altijd tekstkleuren; de seriekleur zit alleen op de markeringen.

import { fmtDateShort, fmt, parseKey, esc } from './util.js';

const NS = 'http://www.w3.org/2000/svg';

function niceTicks(min, max, count = 4) {
  if (min === max) {
    const pad = Math.abs(min) * 0.05 || 1;
    min -= pad;
    max += pad;
  }
  const span = max - min;
  const raw = span / count;
  const mag = Math.pow(10, Math.floor(Math.log10(raw)));
  const norm = raw / mag;
  const step = (norm >= 5 ? 10 : norm >= 2 ? 5 : norm >= 1 ? 2 : 1) * mag;
  const lo = Math.floor(min / step) * step;
  const hi = Math.ceil(max / step) * step;
  const ticks = [];
  for (let v = lo; v <= hi + step / 2; v += step) ticks.push(Math.round(v * 1e6) / 1e6);
  return { lo, hi, ticks, step };
}

function el(name, attrs = {}, parent) {
  const n = document.createElementNS(NS, name);
  for (const [k, v] of Object.entries(attrs)) n.setAttribute(k, v);
  if (parent) parent.appendChild(n);
  return n;
}

function makeTip(container) {
  const tip = document.createElement('div');
  tip.className = 'chart-tip hidden';
  container.appendChild(tip);
  return tip;
}

function placeTip(tip, container, x) {
  const w = container.clientWidth;
  tip.classList.remove('hidden');
  const tw = tip.offsetWidth;
  const left = Math.min(w - tw / 2, Math.max(tw / 2, x));
  tip.style.left = left + 'px';
  tip.style.top = '-4px';
}

function tableView(headers, rows) {
  const head = headers.map((h) => `<th>${esc(h)}</th>`).join('');
  const body = rows.map((r) => `<tr>${r.map((c) => `<td>${esc(c)}</td>`).join('')}</tr>`).join('');
  return `<details class="table-view"><summary>Toon als tabel</summary><table><thead><tr>${head}</tr></thead><tbody>${body}</tbody></table></details>`;
}

/** Observeert de breedte en tekent opnieuw bij draaien van het scherm. */
function responsive(container, draw) {
  let lastW = 0;
  const run = () => {
    const w = container.clientWidth;
    if (!w || w === lastW) return;
    lastW = w;
    draw(w);
  };
  if ('ResizeObserver' in window) {
    const ro = new ResizeObserver(run);
    ro.observe(container);
  } else {
    window.addEventListener('resize', run);
  }
  requestAnimationFrame(run);
}

// ---------------------------------------------------------------------
// Lijngrafiek
// ---------------------------------------------------------------------
/**
 * @param {HTMLElement} host
 * @param {object} cfg
 * @param {Array<{name:string,color:string,points:Array<{x:string,y:number}>,dots?:boolean,line?:boolean,main?:boolean}>} cfg.series
 * @param {(v:number)=>string} [cfg.format]
 * @param {number} [cfg.height]
 * @param {{value:number,label:string}} [cfg.ref]
 */
export function lineChart(host, cfg) {
  const series = cfg.series.filter((s) => s.points.length);
  const all = series.flatMap((s) => s.points);
  if (!all.length) {
    host.innerHTML = `<div class="chart-empty">${esc(cfg.empty || 'Nog geen gegevens')}</div>`;
    return;
  }
  const format = cfg.format || ((v) => fmt(v, 1));
  const height = cfg.height || 190;
  const showLegend = series.length > 1;

  host.innerHTML = `${showLegend ? `<div class="legend">${series
    .map((s) => `<span><i class="${s.line === false ? 'dot' : ''}" style="background:${s.color}"></i>${esc(s.name)}</span>`)
    .join('')}</div>` : ''}<div class="chart"></div>${cfg.table === false ? '' : tableView(['Datum', ...series.map((s) => s.name)], tableRows(series, format))}`;
  const container = host.querySelector('.chart');

  responsive(container, (width) => {
    container.innerHTML = '';
    const pad = { t: 14, r: 44, b: 24, l: 38 };
    const iw = width - pad.l - pad.r;
    const ih = height - pad.t - pad.b;

    const xs = [...new Set(all.map((p) => p.x))].sort();
    const t0 = parseKey(xs[0]).getTime();
    const t1 = parseKey(xs[xs.length - 1]).getTime();
    const xOf = (key) => (t1 === t0 ? iw / 2 : ((parseKey(key).getTime() - t0) / (t1 - t0)) * iw);

    let ymin = Math.min(...all.map((p) => p.y));
    let ymax = Math.max(...all.map((p) => p.y));
    if (cfg.ref) {
      ymin = Math.min(ymin, cfg.ref.value);
      ymax = Math.max(ymax, cfg.ref.value);
    }
    if (cfg.zero) ymin = Math.min(0, ymin);
    const { lo, hi, ticks } = niceTicks(ymin, ymax, 4);
    const yOf = (v) => ih - ((v - lo) / (hi - lo || 1)) * ih;

    const svg = el('svg', { viewBox: `0 0 ${width} ${height}`, height, role: 'img', 'aria-label': cfg.label || 'Grafiek' }, container);
    const g = el('g', { transform: `translate(${pad.l},${pad.t})` }, svg);

    // raster
    const grid = el('g', { class: 'grid' }, g);
    ticks.forEach((t) => {
      const y = Math.round(yOf(t)) + 0.5;
      el('line', { x1: 0, x2: iw, y1: y, y2: y }, grid);
      const label = el('text', { x: -8, y: y + 4, 'text-anchor': 'end' }, g);
      label.textContent = (cfg.tickFormat || format)(t);
    });

    // x-labels: begin, midden, eind
    const xLabelKeys = xs.length <= 2 ? xs : [xs[0], xs[Math.floor(xs.length / 2)], xs[xs.length - 1]];
    [...new Set(xLabelKeys)].forEach((k, i, arr) => {
      const anchor = arr.length === 1 ? 'middle' : i === 0 ? 'start' : i === arr.length - 1 ? 'end' : 'middle';
      const t = el('text', { x: xOf(k), y: ih + 17, 'text-anchor': anchor }, g);
      t.textContent = fmtDateShort(k);
    });

    // referentielijn (bv. doelgewicht)
    if (cfg.ref) {
      const y = Math.round(yOf(cfg.ref.value)) + 0.5;
      el('line', { x1: 0, x2: iw, y1: y, y2: y, class: 'ref' }, g);
      const t = el('text', { x: iw + 6, y: y + 4, class: 'ref-label' }, g);
      t.textContent = cfg.ref.label;
    }

    // series
    series.forEach((s) => {
      const pts = [...s.points].sort((a, b) => (a.x < b.x ? -1 : 1));
      if (s.line !== false && pts.length > 1) {
        const d = pts.map((p, i) => `${i ? 'L' : 'M'}${xOf(p.x).toFixed(1)},${yOf(p.y).toFixed(1)}`).join('');
        if (s.area) {
          el('path', { d: `${d}L${xOf(pts[pts.length - 1].x).toFixed(1)},${ih}L${xOf(pts[0].x).toFixed(1)},${ih}Z`, class: 'area', fill: s.color }, g);
        }
        el('path', { d, class: 'line', stroke: s.color }, g);
      }
      if (s.dots || pts.length === 1 || s.line === false) {
        pts.forEach((p) => el('circle', { cx: xOf(p.x), cy: yOf(p.y), r: s.line === false ? 3.5 : 4, class: 'dot', fill: s.color }, g));
      }
      if (s.main !== false && (s.main || series.length === 1)) {
        const last = pts[pts.length - 1];
        el('circle', { cx: xOf(last.x), cy: yOf(last.y), r: 4.5, class: 'dot', fill: s.color }, g);
        const t = el('text', { x: xOf(last.x) + 8, y: yOf(last.y) + 4, class: 'end-label' }, g);
        t.textContent = format(last.y);
      }
    });

    // interactie: crosshair die naar dichtstbijzijnde datum springt
    const cross = el('line', { x1: 0, x2: 0, y1: 0, y2: ih, class: 'crosshair', visibility: 'hidden' }, g);
    const hoverDots = el('g', {}, g);
    const tip = makeTip(container);
    const overlay = el('rect', { x: 0, y: 0, width: iw, height: ih, fill: 'transparent', tabindex: 0 }, g);
    let idx = -1;

    const show = (i) => {
      idx = Math.max(0, Math.min(xs.length - 1, i));
      const key = xs[idx];
      const x = xOf(key);
      cross.setAttribute('x1', x);
      cross.setAttribute('x2', x);
      cross.setAttribute('visibility', 'visible');
      hoverDots.innerHTML = '';
      tip.innerHTML = '';
      const date = document.createElement('div');
      date.className = 'td';
      date.textContent = fmtDateShort(key);
      tip.appendChild(date);
      series.forEach((s) => {
        const p = s.points.find((pt) => pt.x === key);
        if (!p) return;
        el('circle', { cx: x, cy: yOf(p.y), r: 5, class: 'dot', fill: s.color }, hoverDots);
        const row = document.createElement('div');
        row.className = 'tr';
        const key2 = document.createElement('i');
        key2.className = 'lk';
        key2.style.background = s.color;
        const v = document.createElement('span');
        v.className = 'tv';
        v.textContent = format(p.y);
        const n = document.createElement('span');
        n.className = 'muted';
        n.textContent = s.name;
        row.append(key2, v, n);
        tip.appendChild(row);
      });
      placeTip(tip, container, x + pad.l);
    };
    const hide = () => {
      cross.setAttribute('visibility', 'hidden');
      hoverDots.innerHTML = '';
      tip.classList.add('hidden');
      idx = -1;
    };
    const nearest = (clientX) => {
      const rect = svg.getBoundingClientRect();
      const px = ((clientX - rect.left) / rect.width) * width - pad.l;
      let best = 0;
      let bestD = Infinity;
      xs.forEach((k, i) => {
        const d = Math.abs(xOf(k) - px);
        if (d < bestD) {
          bestD = d;
          best = i;
        }
      });
      return best;
    };
    overlay.addEventListener('pointerdown', (e) => show(nearest(e.clientX)));
    overlay.addEventListener('pointermove', (e) => show(nearest(e.clientX)));
    overlay.addEventListener('pointerleave', hide);
    overlay.addEventListener('focus', () => show(xs.length - 1));
    overlay.addEventListener('blur', hide);
    overlay.addEventListener('keydown', (e) => {
      if (e.key === 'ArrowLeft') show(idx - 1);
      if (e.key === 'ArrowRight') show(idx + 1);
    });
  });
}

function tableRows(series, format) {
  const xs = [...new Set(series.flatMap((s) => s.points.map((p) => p.x)))].sort().reverse();
  return xs.map((x) => [fmtDateShort(x), ...series.map((s) => {
    const p = s.points.find((pt) => pt.x === x);
    return p ? format(p.y) : '–';
  })]);
}

// ---------------------------------------------------------------------
// Staafgrafiek (kolommen)
// ---------------------------------------------------------------------
/**
 * @param {HTMLElement} host
 * @param {object} cfg
 * @param {Array<{label:string,value:number,tip?:string,highlight?:boolean}>} cfg.bars
 * @param {string} cfg.color
 * @param {(v:number)=>string} [cfg.format]
 * @param {{value:number,label:string}} [cfg.ref]
 */
export function barChart(host, cfg) {
  const bars = cfg.bars;
  if (!bars.length || bars.every((b) => !b.value) && !cfg.showEmpty) {
    host.innerHTML = `<div class="chart-empty">${esc(cfg.empty || 'Nog geen gegevens')}</div>`;
    return;
  }
  const format = cfg.format || ((v) => fmt(v));
  const height = cfg.height || 170;
  host.innerHTML = `<div class="chart"></div>${tableView([cfg.labelHeader || 'Periode', cfg.valueHeader || 'Waarde'], bars.map((b) => [b.tip || b.label, format(b.value)]))}`;
  const container = host.querySelector('.chart');

  responsive(container, (width) => {
    container.innerHTML = '';
    const pad = { t: 22, r: cfg.ref ? 44 : 8, b: 24, l: 38 };
    const iw = width - pad.l - pad.r;
    const ih = height - pad.t - pad.b;
    const max = Math.max(...bars.map((b) => b.value), cfg.ref ? cfg.ref.value : 0, 1);
    const { hi, ticks } = niceTicks(0, max, 3);
    const yOf = (v) => ih - (v / hi) * ih;
    const band = iw / bars.length;
    const bw = Math.min(24, Math.max(4, band * 0.62));

    const svg = el('svg', { viewBox: `0 0 ${width} ${height}`, height, role: 'img', 'aria-label': cfg.label || 'Staafgrafiek' }, container);
    const g = el('g', { transform: `translate(${pad.l},${pad.t})` }, svg);
    const grid = el('g', { class: 'grid' }, g);
    ticks.forEach((t) => {
      const y = Math.round(yOf(t)) + 0.5;
      if (t !== 0) el('line', { x1: 0, x2: iw, y1: y, y2: y }, grid);
      const label = el('text', { x: -8, y: y + 4, 'text-anchor': 'end' }, g);
      label.textContent = (cfg.tickFormat || format)(t);
    });
    el('line', { x1: 0, x2: iw, y1: ih + 0.5, y2: ih + 0.5, class: 'baseline' }, g);

    const labelEvery = Math.ceil(bars.length / Math.max(1, Math.floor(iw / 38)));
    const tip = makeTip(container);
    const rects = [];

    bars.forEach((b, i) => {
      const cx = band * i + band / 2;
      const x = cx - bw / 2;
      const h = Math.max(0, ih - yOf(b.value));
      const y = ih - h;
      if (h > 0) {
        const r = Math.min(4, h, bw / 2);
        const d = `M${x},${ih}V${y + r}Q${x},${y} ${x + r},${y}H${x + bw - r}Q${x + bw},${y} ${x + bw},${y + r}V${ih}Z`;
        rects.push(el('path', { d, class: 'bar', fill: b.color || cfg.color }, g));
      } else {
        rects.push(null);
      }
      if ((bars.length - 1 - i) % labelEvery === 0) {
        const t = el('text', { x: cx, y: ih + 16, 'text-anchor': 'middle' }, g);
        t.textContent = b.label;
      }
      if (b.highlight && h > 0) {
        const t = el('text', { x: cx, y: y - 6, 'text-anchor': 'middle', class: 'end-label' }, g);
        t.textContent = format(b.value);
      }
      const hit = el('rect', { x: band * i, y: 0, width: band, height: ih, fill: 'transparent', tabindex: 0 }, g);
      const show = () => {
        rects.forEach((r, j) => r && r.classList.toggle('dim', j !== i));
        tip.innerHTML = '';
        const d = document.createElement('div');
        d.className = 'td';
        d.textContent = b.tip || b.label;
        const v = document.createElement('div');
        v.className = 'tv';
        v.textContent = format(b.value) + (cfg.unit ? ' ' + cfg.unit : '');
        tip.append(d, v);
        placeTip(tip, container, cx + pad.l);
      };
      const hide = () => {
        rects.forEach((r) => r && r.classList.remove('dim'));
        tip.classList.add('hidden');
      };
      hit.addEventListener('pointerdown', show);
      hit.addEventListener('pointerenter', show);
      hit.addEventListener('pointerleave', hide);
      hit.addEventListener('focus', show);
      hit.addEventListener('blur', hide);
    });

    if (cfg.ref) {
      const y = Math.round(yOf(cfg.ref.value)) + 0.5;
      el('line', { x1: 0, x2: iw, y1: y, y2: y, class: 'ref' }, g);
      const t = el('text', { x: iw + 6, y: y + 4, class: 'ref-label' }, g);
      t.textContent = cfg.ref.label;
    }
  });
}
