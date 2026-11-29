import {esc,APP_VERSION} from './core.js';
import {singleProfile} from './single-test-ui.js';

export function profileSyncStatus(sync){
 const message=sync.conflicts.length?'Є інша версія чернетки. Перегляньте обидві перед продовженням.':sync.error?'Не вдалося підтвердити синхронізацію. Локальну копію збережено.':sync.busy?'Синхронізуємо чернетки…':sync.pending?'Чернетки збережено на ПК й очікують надсилання.':sync.ready?'Чернетки синхронізовано. Можна продовжити на іншому ПК.':'Завантажуємо стан чернеток…';
 const label=sync.conflicts.length?'Переглянути зміни':sync.error?'Повторити синхронізацію':'Синхронізувати зараз';
 return `<p class="profile-sync-summary" role="status">${esc(message)}</p>${sync.error?`<p class="profile-sync-error">${esc(sync.error)}</p>`:''}${sync.lastAt?`<small>Остання успішна синхронізація: ${esc(new Date(sync.lastAt).toLocaleString('uk-UA'))}</small>`:''}<button data-action="${sync.conflicts.length?'sync-conflicts':'refresh'}" ${sync.busy?'disabled aria-busy="true"':''}>${label}</button>`;
}

export function renderProfilePage({account,user,updateInfo,updater,sync}){
 return `<div class="profile-layout">${singleProfile(account,user)}<section class="panel profile-updates"><div class="profile-card-heading"><h2>Оновлення застосунку</h2><span class="tag">${esc(APP_VERSION)}</span></div><p class="muted profile-version">Windows · версія ${esc(APP_VERSION)}</p><p id="update-message" role="status" aria-live="polite">${esc(updateInfo.message||'Оновлення перевіряються автоматично.')}</p><button data-action="check-update" ${updater.requested||updater.applying?'disabled':''}>Перевірити оновлення</button><small>Нові версії завантажуються у фоні й установлюються під час наступного запуску.</small></section><section class="panel profile-sync"><h2>Збереження чернеток</h2><div id="profile-sync-state" aria-live="polite">${profileSyncStatus(sync)}</div></section></div>`;
}
