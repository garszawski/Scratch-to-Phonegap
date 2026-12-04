// UI-bouwstenen: iconen, onderste panelen (sheets), meldingen (toasts).

import { esc } from './util.js';

const ICONS = {
  plus: '<path d="M12 5v14M5 12h14"/>',
  up: '<path d="M12 19V5M6 11l6-6 6 6"/>',
  down: '<path d="M12 5v14M6 13l6 6 6-6"/>',
  target: '<circle cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="4.5"/><circle cx="12" cy="12" r="0.8"/>',
  check: '<path d="m5 12.5 4.5 4.5L19 7.5"/>',
  left: '<path d="m15 5-7 7 7 7"/>',
  right: '<path d="m9 5 7 7-7 7"/>',
  x: '<path d="M6 6l12 12M18 6 6 18"/>',
  search: '<circle cx="11" cy="11" r="6.5"/><path d="m20 20-4.2-4.2"/>',
  barcode: '<path d="M4 6v12M7 6v12M10.5 6v12M13 6v12M16.5 6v12M20 6v12"/>',
  star: '<path d="m12 3.8 2.5 5.2 5.6.7-4.1 3.9 1 5.6-5-2.7-5 2.7 1-5.6-4.1-3.9 5.6-.7z"/>',
  trash: '<path d="M4.5 7h15M9.5 7V4.5h5V7M6.5 7l1 13h9l1-13"/>',
  edit: '<path d="M4 20h4L19 9l-4-4L4 16z"/><path d="m13.5 6.5 4 4"/>',
  clock: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
  play: '<path d="M8 5.5v13l10.5-6.5z"/>',
  camera: '<path d="M4 8h3.5L9 5.5h6L16.5 8H20v11H4z"/><circle cx="12" cy="13.2" r="3.5"/>',
  dots: '<circle cx="5.5" cy="12" r="1.2"/><circle cx="12" cy="12" r="1.2"/><circle cx="18.5" cy="12" r="1.2"/>',
  cart: '<path d="M3 4h2.5l2.2 10.5h10.6L20.5 7H7"/><circle cx="9.5" cy="19" r="1.4"/><circle cx="17" cy="19" r="1.4"/>',
  copy: '<rect x="8.5" y="8.5" width="11" height="11" rx="2"/><path d="M15.5 8.5v-4h-11v11h4"/>',
  share: '<path d="M12 3.5v11M8 7.5l4-4 4 4"/><path d="M6 11v9h12v-9"/>',
  download: '<path d="M12 4v11M8 11l4 4 4-4"/><path d="M5 19.5h14"/>',
  upload: '<path d="M12 15V4M8 8l4-4 4 4"/><path d="M5 19.5h14"/>',
  fire: '<path d="M12 21c-3.9 0-6.5-2.6-6.5-6 0-3.2 2.4-5.2 3.6-8.5 2 1.4 2.6 3.2 2.6 4.6 1-.8 1.6-2 1.8-3.2 2.4 1.9 5 4.6 5 7.4 0 3.2-2.6 5.7-6.5 5.7z"/>',
  drop: '<path d="M12 3.5c3.2 4 6 7.3 6 10.6a6 6 0 0 1-12 0c0-3.3 2.8-6.6 6-10.6z"/>',
  scale: '<rect x="3.5" y="3.5" width="17" height="17" rx="4"/><path d="M8.5 9.5a5 5 0 0 1 7 0L12 13z"/>',
  trophy: '<path d="M8 4.5h8V10a4 4 0 0 1-8 0zM8 6.5H4.5c0 2.6 1.4 4 3.6 4.2M16 6.5h3.5c0 2.6-1.4 4-3.6 4.2M12 14v3.5M8.5 20h7M9.5 17.5h5"/>',
};

export function icon(name, cls = '') {
  return `<svg viewBox="0 0 24 24" aria-hidden="true" class="${cls}">${ICONS[name] || ''}</svg>`;
}

// ---------------------------------------------------------------------
// Sheets
// ---------------------------------------------------------------------
const sheetRoot = () => document.getElementById('sheet-root');
const openSheets = [];

/**
 * Opent een paneel dat van onder inschuift.
 * @param {object} o
 * @param {string} o.title
 * @param {string|function} o.body  HTML of functie die HTML teruggeeft
 * @param {object} [o.left]  { label, act } – standaard "Sluit"
 * @param {object} [o.right] { label, act }
 * @param {object} [o.actions] map van data-act naam → functie(el, event, sheet)
 * @param {object} [o.inputs]  map van data-input naam → functie(el, event, sheet)
 */
export function openSheet(o) {
  const backdrop = document.createElement('div');
  backdrop.className = 'sheet-backdrop';
  backdrop.innerHTML = `
    <div class="sheet ${o.full ? 'full' : ''}" role="dialog" aria-modal="true" aria-label="${esc(o.title)}">
      <div class="grabber"></div>
      <div class="sheet-head">
        <button class="btn left" data-act="__close">${esc(o.left?.label ?? 'Sluit')}</button>
        <h2>${esc(o.title)}</h2>
        ${o.right ? `<button class="btn right" data-act="${esc(o.right.act)}">${esc(o.right.label)}</button>` : '<span style="min-width:70px"></span>'}
      </div>
      <div class="sheet-body"></div>
    </div>`;
  const bodyEl = backdrop.querySelector('.sheet-body');
  const sheet = {
    el: backdrop,
    body: bodyEl,
    data: o.data || {},
    close() {
      if (!backdrop.isConnected) return;
      backdrop.remove();
      openSheets.splice(openSheets.indexOf(sheet), 1);
      o.onClose?.(sheet);
      if (!openSheets.length) document.body.style.overflow = '';
    },
    render() {
      const html = typeof o.body === 'function' ? o.body(sheet) : o.body;
      const scroll = bodyEl.scrollTop;
      bodyEl.innerHTML = html;
      bodyEl.scrollTop = scroll;
      o.onRender?.(sheet);
    },
    setTitle(t) {
      backdrop.querySelector('.sheet-head h2').textContent = t;
    },
  };

  backdrop.addEventListener('click', (ev) => {
    if (ev.target === backdrop) return sheet.close();
    const el = ev.target.closest('[data-act]');
    if (!el || !backdrop.contains(el)) return;
    const act = el.dataset.act;
    if (act === '__close') return o.left?.act && o.actions?.[o.left.act] ? o.actions[o.left.act](el, ev, sheet) : sheet.close();
    const fn = o.actions?.[act];
    if (fn) {
      ev.preventDefault();
      fn(el, ev, sheet);
    }
  });
  const onInput = (ev) => {
    const el = ev.target.closest('[data-input]');
    if (!el) return;
    o.inputs?.[el.dataset.input]?.(el, ev, sheet);
  };
  backdrop.addEventListener('input', onInput);
  backdrop.addEventListener('change', (ev) => {
    const el = ev.target.closest('[data-change]');
    if (el) o.inputs?.[el.dataset.change]?.(el, ev, sheet);
  });
  backdrop.addEventListener('submit', (ev) => {
    ev.preventDefault();
    const act = ev.target.dataset.submit;
    if (act) o.actions?.[act]?.(ev.target, ev, sheet);
  });

  sheetRoot().appendChild(backdrop);
  openSheets.push(sheet);
  document.body.style.overflow = 'hidden';
  sheet.render();
  o.onMount?.(sheet);
  return sheet;
}

export function closeAllSheets() {
  [...openSheets].reverse().forEach((s) => s.close());
}

document.addEventListener('keydown', (ev) => {
  if (ev.key === 'Escape' && openSheets.length) openSheets[openSheets.length - 1].close();
});

// ---------------------------------------------------------------------
// Toasts
// ---------------------------------------------------------------------
export function toast(message, { action, ms = 2600 } = {}) {
  const root = document.getElementById('toast-root');
  const el = document.createElement('div');
  el.className = 'toast';
  el.innerHTML = `<span>${esc(message)}</span>`;
  if (action) {
    const b = document.createElement('button');
    b.textContent = action.label;
    b.onclick = () => {
      action.fn();
      el.remove();
    };
    el.appendChild(b);
  }
  root.appendChild(el);
  setTimeout(() => el.remove(), action ? Math.max(ms, 5000) : ms);
}

// ---------------------------------------------------------------------
// Kleine HTML-helpers
// ---------------------------------------------------------------------
export function meter(value, max, cls = '') {
  const pct = max > 0 ? Math.min(100, (value / max) * 100) : 0;
  const over = max > 0 && value > max * 1.05;
  return `<div class="meter ${cls} ${over ? 'over' : ''}" role="meter" aria-valuemin="0" aria-valuemax="${Math.round(max)}" aria-valuenow="${Math.round(value)}"><span style="width:${pct.toFixed(1)}%"></span></div>`;
}

export function ring(value, max, centerHtml) {
  const r = 46;
  const c = 2 * Math.PI * r;
  const pct = max > 0 ? Math.min(1, value / max) : 0;
  const over = max > 0 && value > max * 1.05;
  return `<div class="ring ${over ? 'over' : ''}">
    <svg viewBox="0 0 112 112" aria-hidden="true">
      <circle class="track" cx="56" cy="56" r="${r}"/>
      <circle class="val" cx="56" cy="56" r="${r}" stroke-dasharray="${c.toFixed(1)}" stroke-dashoffset="${(c * (1 - pct)).toFixed(1)}"/>
    </svg>
    <div class="center">${centerHtml}</div>
  </div>`;
}

/** Bestand downloaden (werkt op iOS: opent het deelmenu / bestanden). */
export async function downloadFile(filename, text, mime = 'application/json') {
  const blob = new Blob([text], { type: mime });
  const file = typeof File === 'function' ? new File([blob], filename, { type: mime }) : null;
  if (file && navigator.canShare && navigator.canShare({ files: [file] })) {
    try {
      await navigator.share({ files: [file], title: filename });
      return;
    } catch (err) {
      if (err && err.name === 'AbortError') return;
    }
  }
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  a.remove();
  setTimeout(() => URL.revokeObjectURL(url), 4000);
}
