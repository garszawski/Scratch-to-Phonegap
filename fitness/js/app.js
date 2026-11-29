// FitLog – opstarten, navigatie en service worker.

import { state, subscribe, update } from './store.js';
import { closeAllSheets, toast } from './ui.js';
import * as today from './views/today.js';
import * as training from './views/training.js';
import * as food from './views/food.js';
import * as progress from './views/progress.js';
import * as profile from './views/profile.js';
import { renderWorkoutBar } from './views/training.js';

const VIEWS = { vandaag: today, training, voeding: food, voortgang: progress, profiel: profile };

const topbar = document.getElementById('topbar');
const viewEl = document.getElementById('view');
const tabbar = document.getElementById('tabbar');

let current = null;
let currentName = '';

function parseRoute() {
  const parts = location.hash.replace(/^#\/?/, '').split('/').filter(Boolean);
  const name = VIEWS[parts[0]] ? parts[0] : 'vandaag';
  return { name, params: parts.slice(1) };
}

export function render() {
  const { name, params } = parseRoute();
  const view = VIEWS[name];
  const changed = name !== currentName || params.join('/') !== (current?.paramsKey || '');
  currentName = name;
  const out = view.render({ params });
  current = { view, out, paramsKey: params.join('/') };

  topbar.className = 'topbar' + (out.compact ? ' compact' : '');
  topbar.innerHTML = out.header;
  const scroll = window.scrollY;
  viewEl.innerHTML = out.html;
  out.mount?.(viewEl);
  window.scrollTo(0, changed ? 0 : scroll);

  tabbar.querySelectorAll('a').forEach((a) => {
    if (a.dataset.tab === name) a.setAttribute('aria-current', 'page');
    else a.removeAttribute('aria-current');
  });
  renderWorkoutBar(name === 'training' && params[0] === 'actief');
}

// Eén centrale klik-afhandeling voor alle knoppen met data-act in de huidige weergave.
function delegate(root) {
  root.addEventListener('click', (ev) => {
    const el = ev.target.closest('[data-act]');
    if (!el || !root.contains(el) || !current) return;
    const fn = current.view.actions?.[el.dataset.act];
    if (fn) {
      ev.preventDefault();
      fn(el, ev);
    }
  });
  root.addEventListener('input', (ev) => {
    const el = ev.target.closest('[data-input]');
    if (el && current) current.view.inputs?.[el.dataset.input]?.(el, ev);
  });
  root.addEventListener('change', (ev) => {
    const el = ev.target.closest('[data-change]');
    if (el && current) current.view.inputs?.[el.dataset.change]?.(el, ev);
  });
  root.addEventListener('submit', (ev) => {
    const form = ev.target;
    if (!form.dataset.submit || !current) return;
    ev.preventDefault();
    current.view.actions?.[form.dataset.submit]?.(form, ev);
  });
}
delegate(viewEl);
delegate(topbar);

window.addEventListener('hashchange', () => {
  closeAllSheets();
  render();
});
subscribe(render);

// Thema (auto / licht / donker)
export function applyTheme() {
  const t = state.profile.theme;
  if (t === 'light' || t === 'dark') document.documentElement.dataset.theme = t;
  else delete document.documentElement.dataset.theme;
}
subscribe(applyTheme);
applyTheme();

// Nieuwe dag? Bij terugkeer naar de app opnieuw tekenen (datum "vandaag" kan veranderd zijn).
let lastDay = new Date().toDateString();
document.addEventListener('visibilitychange', () => {
  if (document.visibilityState === 'visible' && new Date().toDateString() !== lastDay) {
    lastDay = new Date().toDateString();
    render();
  }
});

render();

// Eerste keer: profiel instellen
if (!state.profile.onboarded) {
  setTimeout(() => profile.openOnboarding(), 300);
}

// ---------------------------------------------------------------------
// Service worker: maakt de app offline bruikbaar en installeerbaar.
// ---------------------------------------------------------------------
if ('serviceWorker' in navigator && location.protocol !== 'file:') {
  window.addEventListener('load', () => {
    navigator.serviceWorker
      .register('sw.js')
      .then((reg) => {
        reg.addEventListener('updatefound', () => {
          const nw = reg.installing;
          nw?.addEventListener('statechange', () => {
            if (nw.state === 'installed' && navigator.serviceWorker.controller) {
              toast('Nieuwe versie beschikbaar', {
                action: { label: 'Vernieuwen', fn: () => nw.postMessage('skipWaiting') },
              });
            }
          });
        });
      })
      .catch((err) => console.warn('Service worker niet geregistreerd', err));
    let reloaded = false;
    navigator.serviceWorker.addEventListener('controllerchange', () => {
      if (reloaded) return;
      reloaded = true;
      location.reload();
    });
  });
}

// Handig bij debuggen in de console
window.fitlog = { state: () => state, update };
