/* =====================================================================
   ExonCore — Uygulama Mantığı
   app.js : Durum, kabuk, sekmeler, indirme kuyruğu, katalog tarayıcı,
            canlı tuş atama + Gamepad API, kurulum sihirbazı, oyun içi
            simülasyon ve 2B D-Pad gezinti motoru.
   file:// uyumlu: modül yok, tek IIFE, window.ExonCore üzerinden bağlı.
   ===================================================================== */
(function () {
  'use strict';

  const EC = window.ExonCore;
  const D = EC.data;
  const SVG = EC.svg;

  /* ==================================================================
     1. YARDIMCILAR
     ================================================================== */
  const $ = (s, r) => (r || document).querySelector(s);
  const $$ = (s, r) => Array.from((r || document).querySelectorAll(s));
  const esc = (s) => String(s == null ? '' : s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const clone = (o) => JSON.parse(JSON.stringify(o));
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const icon = (n, cls) => '<i data-lucide="' + n + '" class="ic ' + (cls || '') + '"></i>';

  function ls(k, v) {
    try {
      if (v === undefined) { const x = localStorage.getItem('exoncore.' + k); return x ? JSON.parse(x) : null; }
      localStorage.setItem('exoncore.' + k, JSON.stringify(v));
    } catch (e) { return null; }
    return null;
  }

  function refreshIcons() {
    if (window.lucide && typeof window.lucide.createIcons === 'function') {
      try {
        const opts = { attrs: { 'stroke-width': 1.75 } };
        if (window.lucide.icons) opts.icons = window.lucide.icons;
        window.lucide.createIcons(opts);
      } catch (e) { /* yedek ikonlara düş */ }
    }
    // Lucide yüklenemediyse veya ikon bulunamadıysa güvenli inline SVG yedeği
    $$('i[data-lucide]').forEach((el) => {
      const n = el.getAttribute('data-lucide');
      const p = D.ICONS[n] || D.ICONS._default;
      el.outerHTML = '<svg class="' + (el.getAttribute('class') || '') + ' lucide" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.75" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' + p + '</svg>';
    });
  }

  function fmtSize(mb) {
    if (mb < 1) return Math.max(1, Math.round(mb * 1024)) + ' KB';
    if (mb < 1024) return (mb < 10 ? mb.toFixed(1) : Math.round(mb)) + ' MB';
    return (mb / 1024).toFixed(2) + ' GB';
  }
  function fmtSpeed(v) {
    if (!v) return '—';
    if (v < 1) return Math.max(1, Math.round(v * 1024)) + ' KB/sn';
    return v.toFixed(1) + ' MB/sn';
  }
  function fmtEta(sec) {
    if (!isFinite(sec) || sec <= 0) return '—';
    sec = Math.ceil(sec);
    if (sec < 60) return sec + ' sn';
    const m = Math.floor(sec / 60), s = sec % 60;
    if (m < 60) return m + ' dk ' + s + ' sn';
    return Math.floor(m / 60) + ' sa ' + (m % 60) + ' dk';
  }
  function fmtPlay(min) {
    if (!min) return 'Hiç oynanmadı';
    if (min < 60) return min + ' dk';
    return Math.floor(min / 60) + ' sa ' + (min % 60) + ' dk';
  }
  function fmtAgo(ts) {
    if (!ts) return 'Hiç';
    const m = (Date.now() - ts) / 60000;
    if (m < 1) return 'Az önce';
    if (m < 60) return Math.floor(m) + ' dk önce';
    if (m < 60 * 24) return Math.floor(m / 60) + ' saat önce';
    if (m < 60 * 48) return 'Dün';
    return Math.floor(m / 1440) + ' gün önce';
  }
  function clock() {
    const d = new Date();
    return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0');
  }

  const LOGO = '<svg viewBox="0 0 32 32" aria-hidden="true"><path d="M16 2.5 28.5 9.5v13L16 29.5 3.5 22.5v-13Z" fill="none" stroke="#3B82F6" stroke-width="2"/><path d="M10.5 11 21.5 21M21.5 11 10.5 21" stroke="#F3F4F6" stroke-width="2.6" stroke-linecap="square"/></svg>';

  const TABS = [
    { id: 'games', label: 'Oyunlar', icon: 'house' },
    { id: 'store', label: 'Mağaza', icon: 'shopping-bag' },
    { id: 'library', label: 'Kütüphane', icon: 'library' },
    { id: 'platforms', label: 'Platformlar', icon: 'cpu' },
    { id: 'controllers', label: 'Kontrolcüler', icon: 'gamepad-2' },
    { id: 'settings', label: 'Ayarlar', icon: 'settings' }
  ];

  /* ==================================================================
     2. UYGULAMA DURUMU
     ================================================================== */
  const NOW = Date.now();
  function hydrateGame(g) {
    g.lastTs = g.last != null ? NOW - g.last * 3600e3 : null;
    g.saves = (g.saves || []).map((s) => ({ slot: s.slot, ts: s.ts || NOW - s.h * 3600e3 }));
    return g;
  }

  const S = {
    tab: 'games',
    settings: Object.assign({ lang: 'tr', scale: 'desktop', device: 'pc', notify: 'on', video: 'original', aspect: 'original', perf: 'balanced', rewind: 'on', uiSound: 'off', autosave: 'on', autoCore: 'on' }, ls('settings') || {}),
    games: clone(D.GAMES).map(hydrateGame),
    cores: clone(D.CORES),
    sources: clone(D.SOURCES),
    queue: [],
    done: [],
    speedHist: [],
    lib: { filter: 'all', q: '', sel: null, collapsed: {}, platform: null },
    store: { platform: 'all', genre: 'all', sort: 'popular' },
    ctrl: { sel: 'p1', slots: clone(D.SLOTS), assign: null, test: false, seq: false, readout: null },
    set: { section: 'general' },
    scan: { running: false, log: [], results: [], error: null, url: '', invalid: false },
    net: 'online',
    hero: null,
    drawer: false,
    drawerPrev: null,
    modal: null,
    game: null,
    prep: null,
    wizard: null
  };

  // Kayıtlı kontrolcü profilleri (yalnızca mod ve tuş atamaları)
  (function restoreSlots() {
    const saved = ls('slots');
    if (!saved) return;
    S.ctrl.slots.forEach((s) => {
      const x = saved[s.id];
      if (x) { s.mode = x.mode || s.mode; s.bindings = Object.assign(s.bindings, x.bindings || {}); }
    });
  })();
  function persistSlots() {
    const o = {};
    S.ctrl.slots.forEach((s) => { o[s.id] = { mode: s.mode, bindings: s.bindings }; });
    ls('slots', o);
  }

  const plat = (id) => D.platformById(id);
  const gameById = (id) => S.games.find((g) => g.id === id);
  const slotById = (id) => S.ctrl.slots.find((s) => s.id === id);
  const curSlot = () => slotById(S.ctrl.sel);
  const ownedGames = () => S.games.filter((g) => g.owned);
  const coreQueued = (pid) => S.queue.some((q) => q.key === 'core-' + pid);
  const qPct = (q) => Math.floor((q.done / q.sizeMB) * 100);
  const connectedCount = () => S.ctrl.slots.filter((s) => s.status === 'connected' || s.status === 'assigning').length;

  function gameState(g) {
    const q = S.queue.find((x) => x.key === g.id);
    if (q) {
      const map = { paused: 'paused', downloading: 'downloading', 'waiting-net': 'waiting', queued: 'queued' };
      return { s: map[q.status] || 'queued', q: q };
    }
    if (g.installed) return { s: 'installed' };
    return { s: g.owned ? 'none' : 'store' };
  }

  /* ==================================================================
     3. BİLDİRİM (TOAST) VE MODAL
     ================================================================== */
  function toast(title, type, sub) {
    if (S.settings.notify === 'off' && type !== 'err') return;
    const icons = { info: 'info', ok: 'circle-check', warn: 'triangle-alert', err: 'circle-x', dl: 'download' };
    const el = document.createElement('div');
    el.className = 'toast ' + (type && type !== 'dl' && type !== 'info' ? type : '');
    el.innerHTML = '<div class="t-ic">' + icon(icons[type] || 'info') + '</div><div><b>' + esc(title) + '</b>' + (sub ? '<span>' + esc(sub) + '</span>' : '') + '</div>';
    const root = $('#toasts');
    root.appendChild(el);
    refreshIcons();
    while (root.children.length > 4) root.firstChild.remove();
    setTimeout(() => { el.classList.add('out'); setTimeout(() => el.remove(), 320); }, 4200);
  }

  /* o = { icon, title, body, list:[{label, icon, meta, danger, fn}], actions:[{label, kind, fn, focus}] } */
  function openModal(o) {
    const prev = S.modal ? S.modal.prevNid : navNid();
    S.modal = o;
    o.prevNid = prev;
    o._fns = [];
    const listHtml = (o.list || []).map((it, i) => {
      o._fns.push(it.fn);
      return '<button class="fx ' + (it.danger ? 'danger' : '') + '" data-nid="m-l' + i + '" data-act="modal-fn" data-arg="' + (o._fns.length - 1) + '"' + (i === 0 ? ' data-autofocus' : '') + '>' + icon(it.icon || 'chevron-right') + '<span>' + esc(it.label) + '</span>' + (it.meta ? '<span class="meta">' + esc(it.meta) + '</span>' : '') + '</button>';
    }).join('');
    const actHtml = (o.actions || []).map((a, i) => {
      o._fns.push(a.fn);
      return '<button class="btn ' + (a.kind || '') + ' fx" data-nid="m-a' + i + '" data-act="modal-fn" data-arg="' + (o._fns.length - 1) + '"' + (a.focus ? ' data-autofocus' : '') + '>' + esc(a.label) + '</button>';
    }).join('');
    const root = $('#modal-root');
    root.innerHTML = '<div class="modal" role="dialog"><div class="modal-head"><div class="m-ic">' + icon(o.icon || 'info') + '</div><h3>' + esc(o.title) + '</h3></div>' +
      (o.body ? '<div class="modal-body">' + o.body + '</div>' : '') +
      (listHtml ? '<div class="modal-list">' + listHtml + '</div>' : '') +
      (actHtml ? '<div class="modal-actions">' + actHtml + '</div>' : '') + '</div>';
    root.classList.add('open');
    refreshIcons();
    restoreFocus(null);
    renderLegend();
  }
  function closeModal(restore) {
    if (!S.modal) return;
    const prev = S.modal.prevNid;
    S.modal = null;
    const root = $('#modal-root');
    root.classList.remove('open');
    root.innerHTML = '';
    if (restore !== false) restoreFocus(prev);
    renderLegend();
  }

  /* ==================================================================
     4. KABUK: ÜST BAR, TUŞ REHBERİ, RENDER DÖNGÜSÜ
     ================================================================== */
  function renderTopbar() {
    const tabs = TABS.map((t) =>
      '<button class="tab fx ' + (S.tab === t.id ? 'active' : '') + '" data-nid="tab-' + t.id + '" data-act="tab" data-arg="' + t.id + '" data-legend="' + t.label + ' Sekmesini Aç">' + icon(t.icon) + '<span>' + t.label + '</span></button>'
    ).join('');
    const off = S.net === 'offline';
    $('#topbar').innerHTML =
      '<div class="logo">' + LOGO + '<div class="logo-word">EXON<span>CORE</span></div></div>' +
      '<nav class="tabs"><span class="shoulder">Q</span>' + tabs + '<span class="shoulder">E</span></nav>' +
      '<div class="tb-right">' +
        '<button class="tb-item fx" data-nid="tb-ctrl" data-act="tab" data-arg="controllers" data-legend="Kontrolcüleri Aç" title="Bağlı kontrolcüler">' + icon('gamepad-2') + '<span id="tb-ctrl-n">' + connectedCount() + '</span></button>' +
        '<button class="tb-item tb-dl fx" id="tb-dl" data-nid="tb-dl" data-act="drawer" data-legend="İndirme Kuyruğunu Aç">' + icon('download') + '<span class="dl-label">İndirmeler</span><span class="dl-mini" id="tb-dl-mini"></span><span class="dl-line"><i id="tb-dl-line"></i></span></button>' +
        '<div class="tb-item ' + (off ? 'net-off' : '') + '" id="tb-net">' + icon(off ? 'wifi-off' : 'wifi') + '<span>' + (off ? 'Bağlantı Yok' : 'Çevrimiçi') + '</span></div>' +
        '<div class="tb-sep"></div>' +
        '<div class="tb-item tb-clock" id="tb-clock">' + clock() + '</div>' +
        '<div class="avatar" title="Profil: amome">AM</div>' +
      '</div>';
  }

  function updateTopbarDyn() {
    const n = $('#tb-ctrl-n');
    if (n) n.textContent = connectedCount();
    const dl = $('#tb-dl');
    if (dl) {
      const a = activeItem();
      dl.classList.toggle('active', S.queue.length > 0);
      const mini = $('#tb-dl-mini'), line = $('#tb-dl-line');
      if (S.queue.length) {
        mini.textContent = a ? (a.status === 'waiting-net' ? 'Bekleniyor' : '%' + qPct(a)) : S.queue.length + ' duraklatıldı';
        line.style.width = (a ? qPct(a) : 0) + '%';
      }
    }
  }

  function legendItems() {
    if (S.prep) return [['', 'Sistem çekirdeği hazırlanıyor, lütfen bekleyin']];
    if (S.game) {
      if (S.game.menu) return [['Yön Tuşları', 'Gezin'], ['Enter', 'Seç'], ['Esc', 'Oyundan Çık']];
      const s = slotById('p1'), m = s.bindings[s.mode], roles = D.MODES[s.mode].roles;
      return [['Yön Tuşları', 'Hareket'], [D.shortKey(m[roles.jump]), 'Zıpla'], [D.shortKey(m[roles.fire]), 'Ateş Et'], ['Esc', 'Hızlı Menü']];
    }
    if (S.ctrl.assign) return [['Herhangi Bir Tuş / Gamepad Tuşu', 'Ata'], ['Esc', 'İptal']];
    const ae = document.activeElement;
    if (ae && ae.tagName === 'INPUT') return [['Yazın', 'Metin Girişi'], ['Enter', 'Onayla'], ['Esc', 'Kutudan Çık']];
    const ctx = (navEl && navEl.dataset.legend) || 'Seç';
    const base = [['Yön Tuşları', 'Gezin'], ['Enter', ctx]];
    if (S.wizard) return base.concat([['Esc', S.wizard.step > 0 ? 'Önceki Adım' : 'Geri']]);
    if (S.modal) return base.concat([['Esc', 'Kapat']]);
    if (S.drawer) return base.concat([['Esc', 'Kuyruğu Kapat']]);
    if (S.tab === 'controllers' && S.ctrl.test) return [['Herhangi Bir Tuş', 'Canlı Giriş Testi'], ['Esc', 'Testten Çık']];
    return base.concat([['Q / E', 'Sekme Değiştir'], ['Esc', 'Geri']]);
  }

  function renderLegend() {
    const el = $('#legend');
    if (!el) return;
    const items = legendItems();
    el.innerHTML = items.map((it, i) =>
      (i ? '<span class="lg-dot">•</span>' : '') + '<span class="lg">' + (it[0] ? '<kbd>' + esc(it[0]) + '</kbd>' : '') + esc(it[1]) + '</span>'
    ).join('') + '<span class="lg-right">ExonCore Prototip 0.1 • ' + (location.protocol === 'file:' ? 'Yerel dosya modu' : location.host) + '</span>';
  }

  const VIEWS = {};
  const AFTER = {};

  /* Ana render: tüm sekmeyi yeniden çizer, kaydırma ve odağı korur.
     focusNid: undefined = mevcut odağı koru, null = sekmenin varsayılan odağı */
  function render(focusNid) {
    const v = $('#view');
    const ae = document.activeElement;
    const editing = ae && ae.tagName === 'INPUT' && ae.dataset.nid ? { nid: ae.dataset.nid, s: ae.selectionStart, e: ae.selectionEnd } : null;
    const prev = focusNid === undefined ? navNid() : focusNid;
    const scrolls = {};
    $$('[data-sk]', v).forEach((el) => { scrolls[el.dataset.sk] = [el.scrollLeft, el.scrollTop]; });

    renderTopbar();
    document.body.classList.toggle('tab-games', S.tab === 'games');
    v.className = 'view-' + S.tab;
    v.innerHTML = VIEWS[S.tab]();

    $$('[data-sk]', v).forEach((el) => {
      const sc = scrolls[el.dataset.sk];
      if (sc) { el.scrollTo({ left: sc[0], top: sc[1], behavior: 'instant' }); }
    });
    refreshIcons();
    if (AFTER[S.tab]) AFTER[S.tab]();
    updateHeroBg();

    if (!S.modal && !S.drawer && !S.wizard && !S.game && !S.prep) restoreFocus(prev);
    else if (navEl && !navEl.isConnected) navEl = null;

    if (editing) {
      const el = $('[data-nid="' + editing.nid + '"]');
      if (el) { el.focus(); try { el.setSelectionRange(editing.s, editing.e); } catch (e) { /* */ } }
    }
    updateTopbarDyn();
    updateDownloadsUI();
    renderLegend();
  }

  /* Belirli bir bölgenin içeriğini değiştirir, ikonları ve odağı korur */
  function patch(sel, html) {
    const el = typeof sel === 'string' ? $(sel) : sel;
    if (!el) return;
    const had = navEl && el.contains(navEl) ? navNid() : null;
    const sk = [el.scrollLeft, el.scrollTop];
    el.innerHTML = html;
    el.scrollTo({ left: sk[0], top: sk[1], behavior: 'instant' });
    refreshIcons();
    if (had) restoreFocus(had, { scroll: false });
  }

  /* ==================================================================
     5. OYUN AKSİYONLARI (Yükle / Oyna / Favori)
     ================================================================== */
  function primaryLabel(g) {
    const st = gameState(g).s;
    if (st === 'installed') return 'Oyna';
    if (st === 'store') return 'Kütüphaneye Ekle ve Yükle';
    if (st === 'none') return 'Yükle';
    return 'İndirme Kuyruğunu Aç';
  }
  function progLabel(q) {
    if (!q) return '';
    if (q.status === 'paused') return 'Duraklatıldı %' + qPct(q);
    if (q.status === 'waiting-net') return 'Bağlantı Bekleniyor %' + qPct(q);
    if (q.status === 'queued') return q.done > 0 ? 'Sırada %' + qPct(q) : 'Sırada';
    return 'İndiriliyor %' + qPct(q);
  }

  function primaryButton(g, ctx, extra) {
    const st = gameState(g);
    const nid = ctx + '-primary';
    const af = extra && extra.autofocus ? ' data-autofocus' : '';
    if (st.s === 'installed')
      return '<button class="btn primary lg fx" data-nid="' + nid + '" data-act="play" data-arg="' + g.id + '" data-legend="Oyunu Başlat"' + af + '>' + icon('play') + '<span>Oyna</span></button>';
    if (st.q)
      return '<button class="btn dl lg fx" data-nid="' + nid + '" data-act="drawer" data-legend="İndirme Kuyruğunu Aç"' + af + '><span class="prog-in" data-prog="' + g.id + '" style="width:' + qPct(st.q) + '%"></span>' + icon('download') + '<span data-progtext="' + g.id + '">' + progLabel(st.q) + '</span></button>';
    return '<button class="btn light lg fx" data-nid="' + nid + '" data-act="install" data-arg="' + g.id + '" data-legend="' + primaryLabel(g) + '"' + af + '>' + icon('download') + '<span>' + (g.owned ? 'Yükle' : 'Kütüphaneye Ekle ve Yükle') + '</span></button>';
  }

  function corePill(pid) {
    const c = S.cores[pid];
    if (c.installed) return '<span class="pill ok">Çekirdek Hazır</span>';
    if (coreQueued(pid)) return '<span class="pill warn">Çekirdek İndiriliyor</span>';
    return '<span class="pill warn">Otomatik İndirilecek</span>';
  }

  function primary(id) {
    const g = gameById(id);
    if (!g) return;
    const st = gameState(g);
    if (st.s === 'installed') return play(g);
    if (st.q) return openDrawer();
    enqueueGame(g);
  }

  function play(g) {
    if (!g.installed) return enqueueGame(g);
    const p = plat(g.platform);
    if (!S.cores[p.id].installed) return prepCore(g, () => launchGame(g));
    launchGame(g);
  }

  function toggleFav(id) {
    const g = gameById(id);
    g.fav = !g.fav;
    toast(g.fav ? 'Favorilere eklendi' : 'Favorilerden çıkarıldı', g.fav ? 'ok' : 'info', g.title);
    render();
  }

  function manageGame(id) {
    const g = gameById(id);
    const p = plat(g.platform);
    const list = [];
    if (g.installed) list.push({ label: 'Oyunu Kaldır', icon: 'trash-2', danger: true, meta: fmtSize(g.sizeMB), fn: () => confirmUninstall(g) });
    list.push({ label: g.fav ? 'Favorilerden Çıkar' : 'Favorilere Ekle', icon: 'star', fn: () => { closeModal(); toggleFav(g.id); } });
    list.push({ label: 'Dosya Konumu', icon: 'folder', meta: '/roms/' + p.dir + '/', fn: () => { closeModal(); toast('Dosya konumu', 'info', '/roms/' + p.dir + '/' + g.file); } });
    list.push({ label: 'Kontrolcü Profilini Düzenle', icon: 'gamepad-2', fn: () => { closeModal(false); switchTab('controllers', true); } });
    if (!g.installed && !gameState(g).q) list.push({ label: 'Kütüphaneden Çıkar', icon: 'x', danger: true, fn: () => {
      g.owned = false; closeModal(false); toast('Kütüphaneden çıkarıldı', 'info', g.title + ' mağazada kalmaya devam eder');
      S.lib.sel = null; render(null);
    } });
    openModal({ icon: 'sliders-horizontal', title: g.title, body: '<span class="meta">' + esc(p.name) + ' • ' + esc(g.genre) + ' • ' + g.year + '</span>', list: list });
  }

  function confirmUninstall(g) {
    openModal({
      icon: 'trash-2', title: 'Oyun kaldırılsın mı?',
      body: '<b style="color:var(--t1)">' + esc(g.title) + '</b> cihazınızdan kaldırılacak ve ' + fmtSize(g.sizeMB) + ' alan boşalacak. Kayıtlarınız ve oynama süreniz korunur; oyunu istediğiniz zaman yeniden yükleyebilirsiniz.',
      actions: [
        { label: 'Vazgeç', kind: 'ghost', fn: () => closeModal() },
        { label: 'Kaldır', kind: 'danger', focus: true, fn: () => {
          g.installed = false; closeModal(false);
          toast(g.title + ' kaldırıldı', 'info', fmtSize(g.sizeMB) + ' alan boşaltıldı');
          render('ld-primary');
        } }
      ]
    });
  }

  /* ==================================================================
     6. İNDİRME KUYRUĞU MOTORU (Steam mantığı: tek aktif, sıralı kuyruk)
     ================================================================== */
  function makeItem(type, ref) {
    if (type === 'core') {
      const p = plat(ref), c = S.cores[ref];
      return { key: 'core-' + ref, type: 'core', ref: ref, title: p.name + ' Sistem Çekirdeği', sizeMB: c.sizeMB, done: 0, status: 'queued', speed: 0, dur: 2.5 + Math.random() * 1.5 };
    }
    const g = gameById(ref);
    return { key: g.id, type: 'game', ref: ref, title: g.title, sizeMB: g.sizeMB, done: 0, status: 'queued', speed: 0, dur: clamp(5 + Math.log2(g.sizeMB + 1) * 1.25, 6, 22) };
  }
  function activeItem() { return S.queue.find((q) => q.status !== 'paused') || null; }

  function enqueueGame(g) {
    if (!g.owned) { g.owned = true; toast(g.title + ' kütüphaneye eklendi', 'ok'); }
    if (g.installed || S.queue.some((q) => q.key === g.id)) { structural(); return; }
    const p = plat(g.platform);
    if (!S.cores[p.id].installed && !coreQueued(p.id) && S.settings.autoCore === 'on') {
      S.queue.push(makeItem('core', p.id));
      toast(p.name + ' sistem çekirdeği otomatik indirilecek', 'info', 'Bu platformdaki ilk oyununuz için gerekli bileşen kuyruğa eklendi');
    }
    S.queue.push(makeItem('game', g.id));
    toast(g.title + ' indirme kuyruğuna eklendi', 'dl', fmtSize(g.sizeMB) + ' • Hedef: /roms/' + p.dir + '/');
    structural();
  }

  function completeItem(a) {
    S.queue = S.queue.filter((q) => q !== a);
    if (a.type === 'core') {
      S.cores[a.ref].installed = true;
      toast(plat(a.ref).name + ' sistem çekirdeği hazır', 'ok', 'Bu platformdaki oyunlar artık doğrudan açılabilir');
    } else {
      const g = gameById(a.ref);
      g.installed = true;
      S.done.unshift({ key: a.key, title: a.title, ts: Date.now() });
      S.done = S.done.slice(0, 6);
      toast(g.title + ' yüklendi', 'ok', 'Oynamaya hazır • ' + fmtSize(g.sizeMB));
    }
    structural();
  }

  function tick() {
    const a = activeItem();
    let changed = false;
    S.queue.forEach((q) => {
      if (q !== a && (q.status === 'downloading' || q.status === 'waiting-net')) { q.status = 'queued'; q.speed = 0; changed = true; }
    });
    if (a) {
      if (S.net === 'offline') {
        if (a.status !== 'waiting-net') { a.status = 'waiting-net'; changed = true; }
        a.speed = 0;
      } else {
        if (a.status !== 'downloading') { a.status = 'downloading'; changed = true; }
        const target = (a.sizeMB / a.dur) * (0.7 + Math.random() * 0.6);
        a.speed = a.speed ? a.speed * 0.6 + target * 0.4 : target;
        a.done = Math.min(a.sizeMB, a.done + a.speed * 0.25);
        if (a.done >= a.sizeMB) { completeItem(a); return; }
      }
    }
    S.speedHist.push(a ? a.speed : 0);
    if (S.speedHist.length > 48) S.speedHist.shift();
    if (changed) structural(); else updateDownloadsUI();
  }

  function structural() {
    render();
    renderDrawer();
  }

  function dlAction(kind, key) {
    const q = S.queue.find((x) => x.key === key);
    if (kind === 'pause-all') { S.queue.forEach((x) => { x.status = 'paused'; x.speed = 0; }); toast('Tüm indirmeler duraklatıldı', 'info'); }
    else if (kind === 'resume-all') { S.queue.forEach((x) => { if (x.status === 'paused') x.status = 'queued'; }); toast('İndirmeler sürdürülüyor', 'dl'); }
    else if (!q) return;
    else if (kind === 'pause') { q.status = 'paused'; q.speed = 0; toast(q.title + ' duraklatıldı', 'info', '%' + qPct(q) + ' tamamlandı, kaldığı yerden devam edecek'); }
    else if (kind === 'resume') { q.status = 'queued'; toast(q.title + ' sürdürülüyor', 'dl', '%' + qPct(q) + ' konumundan devam ediliyor'); }
    else if (kind === 'top') { S.queue = [q].concat(S.queue.filter((x) => x !== q)); if (q.status === 'paused') q.status = 'queued'; toast(q.title + ' öne alındı', 'dl'); }
    else if (kind === 'remove') { S.queue = S.queue.filter((x) => x !== q); toast(q.title + ' kuyruktan kaldırıldı', 'info'); }
    structural();
  }

  /* Her tick'te yalnızca sayısal alanları günceller (odak bozulmaz) */
  function updateDownloadsUI() {
    S.queue.forEach((q) => {
      const p = qPct(q);
      $$('[data-prog="' + q.key + '"]').forEach((el) => { el.style.width = p + '%'; });
      $$('[data-progtext="' + q.key + '"]').forEach((el) => { el.textContent = progLabel(q); });
      $$('[data-speed="' + q.key + '"]').forEach((el) => { el.textContent = q.status === 'waiting-net' ? 'Bağlantı bekleniyor' : fmtSpeed(q.speed); });
      $$('[data-eta="' + q.key + '"]').forEach((el) => { el.textContent = q.status === 'downloading' ? 'Kalan: ' + fmtEta((q.sizeMB - q.done) / q.speed) : '—'; });
      $$('[data-bytes="' + q.key + '"]').forEach((el) => { el.textContent = fmtSize(q.done) + ' / ' + fmtSize(q.sizeMB); });
      $$('[data-pct="' + q.key + '"]').forEach((el) => { el.textContent = '%' + p; });
      $$('[data-libstate="' + q.key + '"]').forEach((el) => { el.textContent = q.status === 'downloading' ? '%' + p : q.status === 'paused' ? 'Durdu' : 'Sırada'; });
    });
    const a = activeItem();
    const tot = $('#dr-total');
    if (tot) tot.textContent = (a && a.speed ? fmtSpeed(a.speed) : 'Boşta') + ' • ' + S.queue.length + ' öğe kuyrukta';
    const sp = $('#spark');
    if (sp) {
      const max = Math.max(0.0001, ...S.speedHist);
      const bars = sp.children;
      for (let i = 0; i < bars.length; i++) {
        const v = S.speedHist[S.speedHist.length - bars.length + i] || 0;
        bars[i].style.height = Math.max(2, (v / max) * 100) + '%';
      }
    }
    updateTopbarDyn();
  }

  /* ---------------- İndirme Çekmecesi ---------------- */
  function qThumb(q) {
    if (q.type === 'core') return '<div class="core-ic">' + icon('cpu') + '</div>';
    return '<img src="' + D.cover(gameById(q.ref)) + '" alt="">';
  }
  function qStatusPill(q) {
    if (q.status === 'downloading') return '<span class="pill warn">İndiriliyor</span>';
    if (q.status === 'waiting-net') return '<span class="pill err">Bağlantı Bekleniyor</span>';
    if (q.status === 'paused') return '<span class="pill">Duraklatıldı</span>';
    return '<span class="pill">Sırada</span>';
  }

  function renderDrawer() {
    const d = $('#drawer');
    d.classList.toggle('open', S.drawer);
    $('#drawer-scrim').classList.toggle('open', S.drawer);
    const a = activeItem();
    const rest = S.queue.filter((q) => q !== a);
    const allPaused = S.queue.length && S.queue.every((q) => q.status === 'paused');

    let active;
    if (a) {
      active = '<div class="panel dr-active">' + (a.type === 'core' ? '<div class="core-ic" style="width:6.5rem;height:8.6rem;font-size:2rem">' + icon('cpu') + '</div>' : qThumb(a)) +
        '<div><div style="display:flex;gap:.5rem;align-items:center">' + qStatusPill(a) + '<span class="meta">' + (a.type === 'core' ? 'Otomatik bileşen' : esc(plat(gameById(a.ref).platform).name)) + '</span></div>' +
        '<h3>' + esc(a.title) + '</h3>' +
        '<div class="progress warn stripe"><i data-prog="' + a.key + '" style="width:' + qPct(a) + '%"></i></div>' +
        '<div class="dr-figs"><div><div class="k">İlerleme</div><div class="v" data-pct="' + a.key + '">%' + qPct(a) + '</div></div>' +
        '<div><div class="k">Hız</div><div class="v" data-speed="' + a.key + '">' + fmtSpeed(a.speed) + '</div></div>' +
        '<div><div class="k">İndirilen</div><div class="v" data-bytes="' + a.key + '">' + fmtSize(a.done) + ' / ' + fmtSize(a.sizeMB) + '</div></div>' +
        '<div><div class="k">Kalan Süre</div><div class="v" data-eta="' + a.key + '">—</div></div></div>' +
        '<div class="dr-actions"><button class="btn fx" data-nid="dr-a-pause" data-act="dl" data-arg="pause:' + a.key + '" data-autofocus>' + icon('pause') + 'Duraklat</button>' +
        '<button class="btn ghost fx" data-nid="dr-a-remove" data-act="dl" data-arg="remove:' + a.key + '">' + icon('x') + 'Kuyruktan Kaldır</button></div>' +
        '<div class="spark" id="spark">' + new Array(48).fill('<i></i>').join('') + '</div></div></div>';
    } else if (S.queue.length) {
      active = '<div class="dr-empty">Tüm indirmeler duraklatıldı.<br><br><button class="btn primary fx" data-nid="dr-resume-all" data-act="dl" data-arg="resume-all:" data-autofocus>' + icon('play') + 'Tümünü Sürdür</button></div>';
    } else {
      active = '<div class="dr-empty">Şu anda indirilen bir öğe yok.<br><span class="meta">Mağaza veya Kütüphane üzerinden bir oyun yükleyin.</span></div>';
    }

    const restHtml = rest.length ? rest.map((q, i) =>
      '<div class="dr-item">' + qThumb(q) + '<div style="min-width:0"><b>' + esc(q.title) + '</b><span>' +
        (q.status === 'paused' ? 'Duraklatıldı • %' + qPct(q) : 'Sırada • ' + fmtSize(q.sizeMB)) + '</span></div><div class="acts">' +
        '<button class="btn sm icon fx" title="Öne Al" data-nid="dr-top-' + q.key + '" data-act="dl" data-arg="top:' + q.key + '" data-legend="Öne Al / Şimdi İndir">' + icon('arrow-up-to-line') + '</button>' +
        (q.status === 'paused'
          ? '<button class="btn sm icon fx" title="Devam Et" data-nid="dr-res-' + q.key + '" data-act="dl" data-arg="resume:' + q.key + '" data-legend="Devam Et">' + icon('play') + '</button>'
          : '<button class="btn sm icon fx" title="Duraklat" data-nid="dr-pau-' + q.key + '" data-act="dl" data-arg="pause:' + q.key + '" data-legend="Duraklat">' + icon('pause') + '</button>') +
        '<button class="btn sm icon fx" title="Kuyruktan Kaldır" data-nid="dr-rem-' + q.key + '" data-act="dl" data-arg="remove:' + q.key + '" data-legend="Kuyruktan Kaldır">' + icon('x') + '</button>' +
      '</div></div>'
    ).join('') : '<div class="dr-empty" style="padding:1.25rem">Sırada bekleyen öğe yok.</div>';

    const doneHtml = S.done.length ? S.done.map((x) => {
      const g = gameById(x.key);
      return '<div class="dr-item"><img src="' + D.cover(g) + '" alt=""><div style="min-width:0"><b>' + esc(x.title) + '</b><span>Tamamlandı • ' + fmtAgo(x.ts) + '</span></div><div class="acts">' +
        '<button class="btn sm primary fx" data-nid="dr-play-' + x.key + '" data-act="play" data-arg="' + x.key + '" data-legend="Oyna">' + icon('play') + 'Oyna</button></div></div>';
    }).join('') : '<div class="meta">Bu oturumda tamamlanan indirme yok.</div>';

    d.innerHTML =
      '<div class="dr-head">' + icon('download') + '<h2>İndirmeler</h2><span class="dr-total" id="dr-total"></span><span class="spacer"></span>' +
        (S.queue.length ? (allPaused
          ? '<button class="btn sm fx" data-nid="dr-resall" data-act="dl" data-arg="resume-all:">' + icon('play') + 'Tümünü Sürdür</button>'
          : '<button class="btn sm fx" data-nid="dr-pauall" data-act="dl" data-arg="pause-all:">' + icon('pause') + 'Tümünü Duraklat</button>') : '') +
        '<button class="btn sm ghost fx" data-nid="dr-close" data-act="drawer-close" data-legend="Kapat">' + icon('x') + 'Kapat</button></div>' +
      '<div class="dr-body"><div><div class="section-title">Şu An İndiriliyor</div>' + active + '</div>' +
        '<div><div class="section-title">Sıradakiler (' + rest.length + ')</div><div class="dr-list">' + restHtml + '</div>' +
        '<div class="section-title" style="margin-top:1.4rem">Tamamlananlar</div><div class="dr-list">' + doneHtml + '</div></div></div>';
    refreshIcons();
    updateDownloadsUI();
    if (S.drawer && !S.modal) {
      if (!navEl || !d.contains(navEl) || !navEl.isConnected) restoreFocus(navEl && navEl.dataset ? navEl.dataset.nid : null, { scroll: false });
    }
  }
  function openDrawer() {
    if (S.drawer) return;
    S.drawerPrev = navNid();
    S.drawer = true;
    navEl = null;
    renderDrawer();
    restoreFocus(null);
    renderLegend();
  }
  function closeDrawer() {
    if (!S.drawer) return;
    S.drawer = false;
    renderDrawer();
    restoreFocus(S.drawerPrev);
    renderLegend();
  }

  /* ==================================================================
     7. OYUNLAR SEKMESİ (Ana Ekran / Hero Backdrop)
     ================================================================== */
  function gameRows() {
    const own = ownedGames();
    const byTitle = (a, b) => a.title.localeCompare(b.title, 'tr');
    return [
      { k: 'recent', t: 'Son Oynananlar', list: own.filter((g) => g.lastTs).sort((a, b) => b.lastTs - a.lastTs) },
      { k: 'fav', t: 'Favoriler', list: own.filter((g) => g.fav) },
      { k: 'arcade', t: 'Arcade Klasikleri', list: own.filter((g) => g.platform === 'arcade' || g.platform === 'atari').sort(byTitle) },
      { k: 'portable', t: 'Taşınabilir Efsaneler', list: own.filter((g) => g.platform === 'gba' || g.platform === 'psp').sort(byTitle) },
      { k: 'all', t: 'Kütüphanendeki Tüm Oyunlar', list: own.slice().sort(byTitle) }
    ].filter((r) => r.list.length);
  }

  function cardHtml(g, rk, first) {
    const st = gameState(g);
    let stIc;
    if (st.s === 'installed') stIc = '<span class="c-state ok" title="Yüklü">' + icon('check') + '</span>';
    else if (st.q) stIc = '<span class="c-state dl" title="İndiriliyor">' + icon('download') + '</span>';
    else stIc = '<span class="c-state" title="Yüklü değil">' + icon('download') + '</span>';
    const prog = st.q ? '<div class="c-prog"><div class="progress warn"><i data-prog="' + g.id + '" style="width:' + qPct(st.q) + '%"></i></div></div>' : '';
    return '<button class="card fx" data-nid="card-' + rk + '-' + g.id + '" data-act="primary" data-arg="' + g.id + '" data-hero="' + g.id + '" data-legend="' + primaryLabel(g) + '"' + (first ? ' data-autofocus' : '') + '>' +
      '<div class="cover"><img src="' + D.cover(g) + '" alt="' + esc(g.title) + '">' + stIc + prog + '</div><div class="c-title">' + esc(g.title) + '</div></button>';
  }

  function heroInfoHtml(g) {
    if (!g) return '<div class="hero-title">Kütüphaneniz boş</div><p class="hero-desc">Mağaza sekmesinden oyun ekleyerek başlayın.</p>';
    const p = plat(g.platform);
    const last = g.saves.length ? g.saves.reduce((a, b) => (a.ts > b.ts ? a : b)) : null;
    return '<div class="hero-badges"><span class="badge">' + esc(p.short) + '</span><span class="badge soft">' + esc(g.genre) + ' • ' + g.year + '</span>' + corePill(p.id) + '</div>' +
      '<h1 class="hero-title">' + esc(g.title) + '</h1>' +
      '<div class="hero-meta">' +
        '<span>' + icon('clock') + 'Son oynama: ' + fmtAgo(g.lastTs) + '</span>' +
        '<span>' + icon('gamepad-2') + fmtPlay(g.playMin) + '</span>' +
        '<span>' + icon('save') + (last ? 'Son kayıt: Slot ' + last.slot + ', ' + fmtAgo(last.ts) : 'Kayıt yok') + '</span>' +
      '</div>' +
      '<p class="hero-desc">' + esc(g.desc) + '</p>' +
      '<div class="hero-actions">' + primaryButton(g, 'hero') +
        '<button class="btn lg icon fx" data-nid="hero-fav" data-act="fav" data-arg="' + g.id + '" title="Favori" data-legend="' + (g.fav ? 'Favorilerden Çıkar' : 'Favorilere Ekle') + '" style="' + (g.fav ? 'color:var(--warn)' : '') + '">' + icon('star') + '</button>' +
        '<button class="btn lg ghost fx" data-nid="hero-lib" data-act="lib-goto" data-arg="' + g.id + '" data-legend="Kütüphanede Göster">' + icon('library') + '<span>Kütüphanede Göster</span></button>' +
      '</div>';
  }

  VIEWS.games = () => {
    const rows = gameRows();
    if (!S.hero || !gameById(S.hero) || !gameById(S.hero).owned) S.hero = rows.length ? rows[0].list[0].id : null;
    let first = true;
    const rowsHtml = rows.map((r) => {
      const html = '<section class="row"><h3 class="row-title">' + r.t + '<span class="cnt">' + r.list.length + '</span></h3>' +
        '<div class="row-track hscroll" data-sk="row-' + r.k + '">' + r.list.map((g) => { const c = cardHtml(g, r.k, first); first = false; return c; }).join('') + '</div></section>';
      return html;
    }).join('');
    return '<div class="games"><div id="hero-info">' + heroInfoHtml(gameById(S.hero)) + '</div><div class="rows" data-sk="rows">' + rowsHtml + '</div></div>';
  };

  let heroLayer = 0, heroUri = '', heroTimer = null;
  function updateHeroBg() {
    if (S.tab !== 'games') return;
    const g = gameById(S.hero);
    if (!g) return;
    const u = D.hero(g);
    if (u === heroUri) return;
    heroUri = u;
    const layers = $$('.hero-layer');
    heroLayer = 1 - heroLayer;
    layers[heroLayer].style.backgroundImage = 'url("' + u + '")';
    layers[heroLayer].classList.add('show');
    layers[1 - heroLayer].classList.remove('show');
  }
  function setHero(id) {
    if (S.hero === id) return;
    clearTimeout(heroTimer);
    heroTimer = setTimeout(() => {
      S.hero = id;
      const box = $('#hero-info');
      if (box) {
        patch(box, heroInfoHtml(gameById(id)));
        box.style.animation = 'none'; void box.offsetHeight; box.style.animation = '';
      }
      updateHeroBg();
    }, 90);
  }

  /* ==================================================================
     8. MAĞAZA SEKMESİ
     ================================================================== */
  const GENRES = ['Aksiyon', 'RPG', 'Platform', 'Yarış', 'Nişancı', 'Dövüş', 'Strateji', 'Diğer'];
  function genreGroup(g) {
    const m = { 'Aksiyon RPG': 'RPG', 'Run & Gun': 'Aksiyon', 'Gizlilik': 'Aksiyon', "Beat 'em up": 'Dövüş', 'Macera': 'Aksiyon', 'Arcade': 'Aksiyon' };
    const x = m[g.genre] || g.genre;
    return GENRES.indexOf(x) >= 0 ? x : 'Diğer';
  }
  function storeCta(g) {
    const st = gameState(g);
    if (st.s === 'installed') return '<div class="sc-cta ok">' + icon('play') + 'Yüklü • Oyna</div>';
    if (st.q) return '<div class="sc-cta dl">' + icon('download') + '<span data-progtext="' + g.id + '">' + progLabel(st.q) + '</span></div>';
    if (st.s === 'none') return '<div class="sc-cta own">' + icon('library') + 'Kütüphanede • Yükle</div>';
    return '<div class="sc-cta">' + icon('plus') + 'Kütüphaneye Ekle ve Yükle</div>';
  }

  VIEWS.store = () => {
    const st = S.store;
    let list = S.games.slice();
    if (st.platform !== 'all') list = list.filter((g) => g.platform === st.platform);
    if (st.genre !== 'all') list = list.filter((g) => genreGroup(g) === st.genre);
    if (st.sort === 'popular') list.sort((a, b) => b.pop - a.pop);
    else if (st.sort === 'new') list.sort((a, b) => (b.isNew - a.isNew) || (b.year - a.year));
    else list.sort((a, b) => a.title.localeCompare(b.title, 'tr'));
    const feat = S.games.filter((g) => !g.owned).sort((a, b) => b.pop - a.pop)[0] || S.games[0];
    const fp = plat(feat.platform);

    const chip = (grp, val, label, cur, cnt) =>
      '<button class="chip fx ' + (cur === val ? 'active' : '') + '" data-nid="s' + grp + '-' + val + '" data-act="store-f" data-arg="' + grp + ':' + val + '" data-legend="Filtrele">' + esc(label) + (cnt != null ? '<span class="cnt">' + cnt + '</span>' : '') + '</button>';

    return '<div class="view-inner" data-sk="store">' +
      '<div class="store-feature"><img src="' + D.hero(feat) + '" alt=""><div class="sf-info">' +
        '<div class="hero-badges"><span class="badge">Öne Çıkan</span><span class="badge soft">' + esc(fp.name) + '</span>' + corePill(fp.id) + '</div>' +
        '<h2>' + esc(feat.title) + '</h2><p>' + esc(feat.desc) + '</p><div class="hero-actions">' + primaryButton(feat, 'feat') +
        '<span class="meta">' + fmtSize(feat.sizeMB) + ' • Katalog: ExonCore Açık Kaynak Vitrini</span></div></div></div>' +
      '<div class="filter-bar">' +
        '<div class="filter-line"><span class="fl-label">Platform</span>' + chip('p', 'all', 'Tümü', st.platform) + D.PLATFORMS.map((p) => chip('p', p.id, p.name, st.platform, S.games.filter((g) => g.platform === p.id).length)).join('') + '</div>' +
        '<div class="filter-line"><span class="fl-label">Tür</span>' + chip('g', 'all', 'Tümü', st.genre) + GENRES.map((x) => chip('g', x, x, st.genre)).join('') + '</div>' +
        '<div class="filter-line"><span class="fl-label">Sırala</span>' + chip('s', 'popular', 'En Popüler', st.sort) + chip('s', 'new', 'Yeni Eklenenler', st.sort) + chip('s', 'az', 'A - Z', st.sort) + '</div>' +
      '</div>' +
      '<div class="section-title">' + list.length + ' oyun • ' + S.sources.filter((s) => s.status === 'active').length + ' etkin katalog kaynağı</div>' +
      (list.length ? '<div class="store-grid">' + list.map((g, i) => {
        const p = plat(g.platform);
        return '<button class="store-card fx" data-nid="sc-' + g.id + '" data-act="primary" data-arg="' + g.id + '" data-legend="' + primaryLabel(g) + '"' + (i === 0 ? ' data-autofocus' : '') + '>' +
          '<div class="sc-art"><img src="' + D.hero(g) + '" alt=""><span class="badge">' + esc(p.short) + '</span>' + (g.isNew ? '<span class="pill acc no-dot new">Yeni Kaynak</span>' : '') + '</div>' +
          '<div class="sc-body"><h4>' + esc(g.title) + '</h4><div class="sc-meta">' + esc(g.genre) + ' • ' + g.year + ' • ' + fmtSize(g.sizeMB) + '</div>' +
          '<div class="sc-pop">Popülerlik<div class="progress"><i style="width:' + g.pop + '%"></i></div>' + g.pop + '</div>' + storeCta(g) + '</div></button>';
      }).join('') + '</div>' : '<div class="empty">Bu filtrelere uyan oyun bulunamadı.</div>') +
      '</div>';
  };

  /* ==================================================================
     9. PLATFORMLAR SEKMESİ
     ================================================================== */
  VIEWS.platforms = () => {
    return '<div class="view-inner" data-sk="plat"><div class="page-head"><div><h1>Platformlar</h1><p>Sistem çekirdekleri ihtiyaç anında indirilir. Bir platformdaki ilk oyununuzu açtığınızda gerekli bileşen otomatik hazırlanır.</p></div>' +
      '<span class="pill ok">' + Object.values(S.cores).filter((c) => c.installed).length + ' / 8 çekirdek hazır</span></div>' +
      '<div class="plat-grid">' + D.PLATFORMS.map((p, i) => {
        const c = S.cores[p.id];
        const all = S.games.filter((g) => g.platform === p.id);
        const own = all.filter((g) => g.owned), inst = all.filter((g) => g.installed);
        return '<button class="plat-card fx" data-nid="pc-' + p.id + '" data-act="plat-open" data-arg="' + p.id + '" data-legend="Kütüphanede Göster"' + (i === 0 ? ' data-autofocus' : '') + '>' +
          '<div class="pc-art"><img src="' + D.platformArt(p) + '" alt=""></div><div class="pc-body"><h4>' + esc(p.name) + '</h4>' +
          '<div class="pc-row"><span>Dönem</span><span>' + p.years + '</span></div>' +
          '<div class="pc-row"><span>Kütüphanede</span><span>' + own.length + ' oyun • ' + inst.length + ' yüklü</span></div>' +
          '<div class="pc-row"><span>Sistem Çekirdeği</span>' + corePill(p.id) + '</div>' +
          '<div class="pc-row"><span>Bileşen Boyutu</span><span>' + fmtSize(c.sizeMB) + '</span></div></div></button>';
      }).join('') + '</div></div>';
  };

  /* ==================================================================
     10. KÜTÜPHANE SEKMESİ (Steam düzeni)
     ================================================================== */
  function libList() {
    const q = S.lib.q.trim().toLocaleLowerCase('tr');
    return ownedGames().filter((g) => {
      if (S.lib.platform && g.platform !== S.lib.platform) return false;
      if (S.lib.filter === 'installed' && !g.installed) return false;
      if (S.lib.filter === 'downloading' && !S.queue.some((x) => x.key === g.id)) return false;
      if (S.lib.filter === 'fav' && !g.fav) return false;
      if (q && g.title.toLocaleLowerCase('tr').indexOf(q) < 0) return false;
      return true;
    }).sort((a, b) => a.title.localeCompare(b.title, 'tr'));
  }

  function libListHtml(list) {
    if (!list.length) return '<div class="empty">Aramanıza uyan oyun yok.</div>';
    return D.PLATFORMS.map((p) => {
      const items = list.filter((g) => g.platform === p.id);
      if (!items.length) return '';
      const closed = !!S.lib.collapsed[p.id];
      return '<button class="grp-head fx ' + (closed ? 'closed' : '') + '" data-nid="grp-' + p.id + '" data-act="lib-group" data-arg="' + p.id + '" data-legend="' + (closed ? 'Grubu Aç' : 'Grubu Daralt') + '">' + icon('chevron-down', 'chev') + esc(p.name) + '<span class="cnt">' + items.length + '</span></button>' +
        (closed ? '' : items.map((g) => {
          const st = gameState(g);
          let s = '', cls = '';
          if (st.s === 'installed') { s = 'Yüklü'; cls = 'ok'; }
          else if (st.q) { s = st.q.status === 'downloading' ? '%' + qPct(st.q) : st.q.status === 'paused' ? 'Durdu' : 'Sırada'; cls = 'dl'; }
          return '<button class="li fx ' + (S.lib.sel === g.id ? 'sel' : '') + ' ' + (g.installed ? '' : 'not-installed') + '" data-nid="li-' + g.id + '" data-act="lib-open" data-arg="' + g.id + '" data-libsel="' + g.id + '" data-legend="Ayrıntılara Git">' +
            '<img src="' + D.cover(g) + '" alt=""><span class="li-t">' + esc(g.title) + '</span><span class="li-s ' + cls + '" data-libstate="' + (st.q ? g.id : '') + '">' + s + '</span></button>';
        }).join(''));
    }).join('');
  }

  function libActionbar(g) {
    const st = gameState(g);
    const p = plat(g.platform);
    const fav = '<button class="btn icon fx" data-nid="ld-fav" data-act="fav" data-arg="' + g.id + '" title="Favori" data-legend="' + (g.fav ? 'Favorilerden Çıkar' : 'Favorilere Ekle') + '" style="' + (g.fav ? 'color:var(--warn)' : '') + '">' + icon('star') + '</button>';
    const manage = '<button class="btn fx" data-nid="ld-manage" data-act="lib-manage" data-arg="' + g.id + '" data-legend="Yönetim Menüsü">' + icon('sliders-horizontal') + 'Yönet</button>';
    if (st.q) {
      const q = st.q;
      return primaryButton(g, 'ld') +
        '<div class="ld-dlinfo"><div class="row1"><span data-progtext="' + g.id + '">' + progLabel(q) + '</span><span data-eta="' + g.id + '">—</span></div>' +
        '<div class="progress warn stripe"><i data-prog="' + g.id + '" style="width:' + qPct(q) + '%"></i></div>' +
        '<div class="row1"><span data-speed="' + g.id + '">' + fmtSpeed(q.speed) + '</span><span data-bytes="' + g.id + '">' + fmtSize(q.done) + ' / ' + fmtSize(q.sizeMB) + '</span></div></div>' +
        (q.status === 'paused'
          ? '<button class="btn fx" data-nid="ld-resume" data-act="dl" data-arg="resume:' + g.id + '">' + icon('play') + 'Devam Et</button>'
          : '<button class="btn fx" data-nid="ld-pause" data-act="dl" data-arg="pause:' + g.id + '">' + icon('pause') + 'Duraklat</button>') +
        '<button class="btn ghost fx" data-nid="ld-cancel" data-act="dl" data-arg="remove:' + g.id + '">' + icon('x') + 'İptal</button><span class="spacer"></span>' + fav;
    }
    if (st.s === 'installed') {
      return primaryButton(g, 'ld') + '<div class="ld-quick"><div>Oynama Süresi<b>' + fmtPlay(g.playMin) + '</b></div><div>Son Oynanma<b>' + fmtAgo(g.lastTs) + '</b></div></div><span class="spacer"></span>' + fav + manage;
    }
    return primaryButton(g, 'ld') + '<div class="ld-quick"><div>İndirme Boyutu<b>' + fmtSize(g.sizeMB) + '</b></div><div>Sistem Çekirdeği<b>' + (S.cores[p.id].installed ? 'Hazır' : 'Otomatik İndirilecek (' + fmtSize(S.cores[p.id].sizeMB) + ')') + '</b></div></div><span class="spacer"></span>' + fav + manage;
  }

  function libDetailHtml(g) {
    if (!g) return '<div class="empty" style="padding-top:8rem">Bu filtreye uyan oyun bulunamadı.<br><span class="meta">Filtreleri değiştirin veya Mağaza\'dan oyun ekleyin.</span></div>';
    const p = plat(g.platform), c = S.cores[p.id];
    const saves = g.saves.slice().sort((a, b) => b.ts - a.ts);
    return '<div class="ld-banner"><img src="' + D.hero(g) + '" alt=""><div class="ld-banner-info"><div class="hero-badges"><span class="badge">' + esc(p.short) + '</span><span class="badge soft">' + esc(p.name) + '</span>' + corePill(p.id) + (g.isNew ? '<span class="pill acc no-dot">Yeni Kaynaktan</span>' : '') + '</div><h1>' + esc(g.title) + '</h1></div></div>' +
      '<div class="ld-actionbar" id="ld-actionbar">' + libActionbar(g) + '</div>' +
      '<div class="ld-body"><div class="panel"><div class="section-title">Oyun Bilgisi</div><div class="stats">' +
        '<div class="stat"><div class="k">Platform</div><div class="v">' + esc(p.name) + '</div></div>' +
        '<div class="stat"><div class="k">Gereken Çekirdek</div><div class="v">' + (c.installed ? '<span class="pill ok">Çekirdek Hazır</span>' : coreQueued(p.id) ? '<span class="pill warn">İndiriliyor</span>' : '<span class="pill warn">Otomatik İndirilecek</span>') + '<span class="meta">' + fmtSize(c.sizeMB) + '</span></div></div>' +
        '<div class="stat"><div class="k">Toplam Oynama</div><div class="v">' + fmtPlay(g.playMin) + '</div></div>' +
        '<div class="stat"><div class="k">Son Oynanma</div><div class="v">' + fmtAgo(g.lastTs) + '</div></div>' +
        '<div class="stat"><div class="k">Dosya Boyutu</div><div class="v">' + fmtSize(g.sizeMB) + (g.installed ? '<span class="pill ok no-dot">Yüklü</span>' : '') + '</div></div>' +
        '<div class="stat"><div class="k">Tür / Yıl</div><div class="v">' + esc(g.genre) + ' • ' + g.year + '</div></div>' +
      '</div><div class="ld-desc">' + esc(g.desc) + '</div>' +
      '<div class="path-line">' + icon('folder') + '<span class="mono">/roms/' + p.dir + '/' + esc(g.file) + '</span></div></div>' +
      '<div class="panel"><div class="section-title">Kayıtlar (Save State)</div>' +
        '<div class="meta" style="margin-bottom:.9rem">' + (saves.length ? saves.length + ' hızlı kayıt • Son: ' + fmtAgo(saves[0].ts) : 'Henüz kayıt yok') + ' • Otomatik kayıt ' + (S.settings.autosave === 'on' ? 'açık' : 'kapalı') + '</div>' +
        (saves.length ? '<div class="saves">' + saves.map((s) => '<div class="save"><img src="' + D.saveThumb(g, s.slot) + '" alt=""><div><b>Slot ' + s.slot + '</b><span>' + fmtAgo(s.ts) + '</span></div></div>').join('') + '</div>'
          : '<div class="empty" style="padding:1.5rem .5rem">Oyun içindeyken Hızlı Menü üzerinden tek tuşla kayıt alabilirsiniz.</div>') +
      '</div></div>';
  }

  function libStripHtml() {
    if (!S.queue.length) return '';
    const a = activeItem();
    const n = S.queue.length;
    if (!a) return '<span class="ls-title">' + icon('pause') + ' ' + n + ' indirme duraklatıldı</span><span class="spacer" style="flex:1"></span><button class="btn sm fx" data-nid="ls-open" data-act="drawer">' + icon('list-ordered') + 'Kuyruğu Aç (' + n + ')</button>';
    return '<span class="ls-title">' + icon('download') + ' ' + esc(a.title) + '</span><div class="progress warn"><i data-prog="' + a.key + '" style="width:' + qPct(a) + '%"></i></div>' +
      '<span class="ls-sub" data-progtext="' + a.key + '">' + progLabel(a) + '</span><span class="ls-sub" data-speed="' + a.key + '">' + fmtSpeed(a.speed) + '</span><span class="ls-sub" data-eta="' + a.key + '">—</span>' +
      (n > 1 ? '<span class="ls-sub">+' + (n - 1) + ' sırada</span>' : '') +
      '<span style="flex:1"></span><button class="btn sm fx" data-nid="ls-open" data-act="drawer" data-legend="İndirme Kuyruğunu Aç">' + icon('list-ordered') + 'Kuyruğu Aç (' + n + ')</button>';
  }

  VIEWS.library = () => {
    const list = libList();
    if (!S.lib.sel || !list.some((g) => g.id === S.lib.sel)) S.lib.sel = list.length ? list[0].id : null;
    const own = ownedGames();
    const f = (val, label, cnt) => '<button class="chip fx ' + (S.lib.filter === val ? 'active' : '') + '" data-nid="lf-' + val + '" data-act="lib-filter" data-arg="' + val + '" data-legend="Filtrele"><span>' + label + '</span><span class="cnt">' + cnt + '</span></button>';
    const strip = libStripHtml();
    return '<div class="lib"><aside class="lib-side"><div class="lib-side-top">' +
        '<label class="search">' + icon('search') + '<input class="fx" data-nid="lib-search" data-input="lib-search" placeholder="Kütüphanede ara" value="' + esc(S.lib.q) + '" data-legend="Aramayı Düzenle" autocomplete="off" spellcheck="false"></label>' +
        '<div class="lib-filters">' + f('all', 'Tümü', own.length) + f('installed', 'Yüklü Olanlar', own.filter((g) => g.installed).length) +
        f('downloading', 'İndirilenler', S.queue.filter((q) => q.type === 'game').length) + f('fav', 'Favoriler', own.filter((g) => g.fav).length) + '</div>' +
        (S.lib.platform ? '<div class="plat-filter"><button class="chip active fx" data-nid="lf-plat" data-act="lib-clear-plat" data-legend="Platform Filtresini Kaldır">Platform: ' + esc(plat(S.lib.platform).name) + ' ' + icon('x') + '</button></div>' : '') +
      '</div><div id="lib-list" data-sk="lib-list">' + libListHtml(list) + '</div></aside>' +
      '<section id="lib-detail" data-sk="lib-detail">' + libDetailHtml(gameById(S.lib.sel)) + '</section>' +
      '<div class="lib-strip" id="lib-strip"' + (strip ? '' : ' style="display:none"') + '>' + strip + '</div></div>';
  };

  let libTimer = null;
  function selectLib(id, immediate) {
    if (S.lib.sel === id) return;
    clearTimeout(libTimer);
    const run = () => {
      S.lib.sel = id;
      $$('#lib-list .li').forEach((el) => el.classList.toggle('sel', el.dataset.libsel === id));
      const det = $('#lib-detail');
      if (det) { patch(det, libDetailHtml(gameById(id))); det.scrollTop = 0; }
    };
    if (immediate) run(); else libTimer = setTimeout(run, 110);
  }

  /* ==================================================================
     11. KONTROLCÜLER SEKMESİ (7 Slot, SVG Şema, Canlı Atama & Gamepad API)
     ================================================================== */
  function slotStatusPill(s) {
    if (S.ctrl.assign && S.ctrl.assign.slotId === s.id) return '<span class="pill acc">Tuş Atanıyor</span>';
    if (s.status === 'connected') return '<span class="pill ok">Bağlı</span>';
    return '<span class="pill">Beklemede</span>';
  }

  function modeSegHtml(s) {
    if (s.kind === 'remote') {
      return '<div class="seg"><button class="active fx" data-nid="cm-remote" data-act="noop">' + icon('tv') + 'TV Kumandası (D-Pad) Modu</button></div>';
    }
    return '<div class="seg">' +
      '<button class="' + (s.mode === 'modern' ? 'active ' : '') + 'fx" data-nid="cm-modern" data-act="ctrl-mode" data-arg="modern" data-legend="Modern Gamepad Moduna Geç">' + icon('gamepad-2') + 'Modern Gamepad Modu</button>' +
      '<button class="' + (s.mode === 'arcade' ? 'active ' : '') + 'fx" data-nid="cm-arcade" data-act="ctrl-mode" data-arg="arcade" data-legend="Klasik Atari / Arcade Moduna Geç">' + icon('joystick') + 'Klasik Atari / Arcade Modu</button>' +
    '</div>';
  }

  function ctrlMapHtml(s) {
    const mode = D.MODES[s.mode];
    const bind = s.bindings[s.mode];
    return mode.buttons.map((b) => {
      const code = bind[b.id];
      const assigning = S.ctrl.assign && S.ctrl.assign.slotId === s.id && S.ctrl.assign.btnId === b.id;
      return '<button class="map-row fx ' + (assigning ? 'assigning' : '') + '" data-nid="mr-' + b.id + '" data-btn="' + b.id + '" data-act="ctrl-assign" data-arg="' + b.id + '" data-legend="Tuş Ata">' +
        '<span class="mb">' + esc(b.short) + '</span>' +
        '<span class="mf"><b>' + esc(b.fn) + '</b><span>' + esc(b.label) + '</span></span>' +
        '<span class="kbd-code">' + (assigning ? 'Tuş Bekleniyor...' : esc(D.formatCode(code))) + '</span>' +
      '</button>';
    }).join('');
  }

  VIEWS.controllers = () => {
    const s = curSlot();
    const pads = S.ctrl.slots.filter((x) => x.kind === 'gamepad');
    const rems = S.ctrl.slots.filter((x) => x.kind === 'remote');
    const slotBtn = (x) =>
      '<button class="slot fx ' + (x.id === s.id ? 'sel' : '') + '" data-nid="slot-' + x.id + '" data-act="ctrl-slot" data-arg="' + x.id + '" data-legend="Slotu Seç"' + (x.id === s.id ? ' data-autofocus' : '') + '>' +
        '<div class="s-ic">' + icon(x.kind === 'remote' ? 'tv' : (x.mode === 'arcade' ? 'joystick' : 'gamepad-2')) + '</div>' +
        '<div style="min-width:0"><b>' + esc(x.name) + '</b><span class="s-dev">' + esc(x.device) + '</span>' + slotStatusPill(x) + '</div>' +
      '</button>';

    const ro = S.ctrl.readout;
    const roText = S.ctrl.assign
      ? 'Tuş bekleniyor: <b style="color:var(--t1)">' + esc(D.MODES[s.mode].buttons.find((b) => b.id === S.ctrl.assign.btnId).fn) + '</b> — Klavyeden veya bağlı gamepad\'den bir tuşa basın (İptal: Esc)'
      : ro ? 'Algılanan giriş: <span class="kbd-code">' + esc(ro.code) + '</span> → <b style="color:var(--t1)">' + esc(ro.fn) + '</b>'
      : 'Canlı test hazır: Atanan herhangi bir tuşa bastığınızda şema üzerinde anlık yanıp söner.';

    return '<div class="ctrl">' +
      '<aside class="ctrl-slots" data-sk="ctrl-slots">' +
        '<div class="slot-group">Oyuncu Gamepad Slotları (1–5)</div>' + pads.map(slotBtn).join('') +
        '<div class="slot-group">TV / TV Box Kumandaları (1–2)</div>' + rems.map(slotBtn).join('') +
      '</aside>' +
      '<section class="ctrl-main" data-sk="ctrl-main">' +
        '<div class="ctrl-head"><div><h2>' + esc(s.name) + '</h2><div class="meta">' + esc(s.device) + '</div></div>' + slotStatusPill(s) + '<span class="spacer"></span>' + modeSegHtml(s) + '</div>' +
        '<div class="ctrl-body">' +
          '<div class="panel ctrl-diagram">' +
            '<div class="section-title" style="display:flex;justify-content:space-between;align-items:center"><span>Etkileşimli Şema — Atamak için tuşa tıklayın</span><span class="meta">' + esc(D.MODES[s.mode].name) + '</span></div>' +
            '<div class="svg-wrap" id="ctrl-svg">' + SVG.forMode(s.mode) + '</div>' +
            '<div class="live-readout ' + (ro || S.ctrl.assign ? 'on' : '') + '" id="ctrl-readout"><span class="dot"></span><span>' + roText + '</span></div>' +
            '<div class="ctrl-actions">' +
              '<button class="btn ' + (S.ctrl.test ? 'primary' : '') + ' fx" data-nid="ca-test" data-act="ctrl-test" data-legend="Canlı Giriş Testini Aç/Kapat">' + icon('zap') + (S.ctrl.test ? 'Test Modu Aktif (Esc)' : 'Canlı Giriş Testi') + '</button>' +
              '<button class="btn fx" data-nid="ca-seq" data-act="ctrl-seq" data-legend="Tüm Tuşları Sırayla Ata">' + icon('list-ordered') + 'Sırayla Tümünü Ata</button>' +
              '<button class="btn ghost fx" data-nid="ca-reset" data-act="ctrl-reset" data-legend="Varsayılanlara Sıfırla">' + icon('rotate-ccw') + 'Varsayılana Sıfırla</button>' +
              '<button class="btn ghost fx" data-nid="ca-conn" data-act="ctrl-toggle-conn" data-legend="Bağlantı Durumunu Simüle Et">' + icon(s.status === 'connected' ? 'power' : 'plus') + (s.status === 'connected' ? 'Bağlantıyı Kes (Simüle)' : 'Bağla (Simüle)') + '</button>' +
            '</div>' +
            '<div class="ctrl-note">' + icon('info') + '<span>Gerçek bir USB veya Bluetooth oyun kolu bağlıysa tarayıcı Gamepad API üzerinden doğrudan algılanır ve tuş ataması yapılabilir.</span></div>' +
          '</div>' +
          '<div class="panel ctrl-map" id="ctrl-map" data-sk="ctrl-map">' + ctrlMapHtml(s) + '</div>' +
        '</div>' +
      '</section>' +
    '</div>';
  };

  AFTER.controllers = () => {
    syncCtrlSvg();
  };

  function syncCtrlSvg() {
    const s = curSlot();
    const bind = s.bindings[s.mode];
    $$('#ctrl-svg .cbtn').forEach((g) => {
      const id = g.dataset.button;
      const isAssigning = !!(S.ctrl.assign && S.ctrl.assign.slotId === s.id && S.ctrl.assign.btnId === id);
      g.classList.toggle('assigning', isAssigning);
      g.classList.toggle('unbound', !bind[id]);
    });
  }

  function startAssign(btnId, seq) {
    const s = curSlot();
    S.ctrl.assign = { slotId: s.id, btnId: btnId, seq: !!seq };
    S.ctrl.test = false;
    const b = D.MODES[s.mode].buttons.find((x) => x.id === btnId);
    render();
    toast('Tuş bekleniyor: ' + (b ? b.fn : btnId), 'info', 'Klavye veya gamepad tuşuna basın • İptal: Esc');
  }

  function finishAssign(rawCode) {
    if (!S.ctrl.assign) return;
    const s = slotById(S.ctrl.assign.slotId);
    const btnId = S.ctrl.assign.btnId;
    const seq = S.ctrl.assign.seq;
    const mode = D.MODES[s.mode];
    const bind = s.bindings[s.mode];

    // Aynı slotta başka bir tuşa atanmışsa çakışmayı temizle
    Object.keys(bind).forEach((k) => { if (k !== btnId && bind[k] === rawCode) bind[k] = null; });
    bind[btnId] = rawCode;
    if (s.status !== 'connected') {
      s.status = 'connected';
      if (rawCode.indexOf('GP:') === 0) s.device = 'Bağlı Oyun Kolu (Gamepad API)';
      else s.device = s.kind === 'remote' ? 'TV Kumandası / Klavye' : 'Klavye Girişi';
    }
    persistSlots();

    const b = mode.buttons.find((x) => x.id === btnId);
    S.ctrl.readout = { code: D.formatCode(rawCode), fn: b ? b.fn : btnId };

    if (seq) {
      const idx = mode.buttons.findIndex((x) => x.id === btnId);
      if (idx >= 0 && idx + 1 < mode.buttons.length) {
        S.ctrl.assign = { slotId: s.id, btnId: mode.buttons[idx + 1].id, seq: true };
        render();
        flashBtn(btnId);
        return;
      }
      S.ctrl.assign = null;
      toast(s.name + ' tüm tuşlar atandı', 'ok');
      render();
      return;
    }

    S.ctrl.assign = null;
    toast('Tuş atandı: ' + (b ? b.fn : btnId), 'ok', D.formatCode(rawCode));
    render('mr-' + btnId);
    flashBtn(btnId);
  }

  function cancelAssign() {
    if (!S.ctrl.assign) return;
    const id = S.ctrl.assign.btnId;
    S.ctrl.assign = null;
    render('mr-' + id);
  }

  const hitTimers = {};
  function flashBtn(btnId, code) {
    // Ana kontrolcü ekranı veya kurulum sihirbazı SVG şeması üzerinde yak
    const scopes = ['#ctrl-svg', '#wz-svg'];
    scopes.forEach((sc) => {
      const g = $(sc + ' .cbtn[data-button="' + btnId + '"]');
      if (g) {
        g.classList.add('hit');
        clearTimeout(hitTimers[sc + btnId]);
        hitTimers[sc + btnId] = setTimeout(() => g.classList.remove('hit'), 260);
      }
    });
    const row = $('#ctrl-map .map-row[data-btn="' + btnId + '"]');
    if (row) {
      row.classList.add('hit');
      clearTimeout(hitTimers['row' + btnId]);
      hitTimers['row' + btnId] = setTimeout(() => row.classList.remove('hit'), 260);
    }
    if (code) {
      const s = S.wizard ? slotById('p1') : curSlot();
      const b = D.MODES[s.mode].buttons.find((x) => x.id === btnId);
      const ro = S.wizard ? $('#wz-readout') : $('#ctrl-readout');
      if (ro && !S.ctrl.assign) {
        ro.classList.add('on');
        ro.innerHTML = '<span class="dot"></span><span>Algılanan giriş: <span class="kbd-code">' + esc(D.formatCode(code)) + '</span> → <b style="color:var(--t1)">' + esc(b ? b.fn : btnId) + '</b></span>';
      }
    }
  }

  function matchInputToVisual(rawCode) {
    const s = S.wizard ? slotById('p1') : curSlot();
    const bind = s.bindings[s.mode];
    const hitIds = Object.keys(bind).filter((k) => bind[k] === rawCode);
    if (hitIds.length) {
      hitIds.forEach((id) => flashBtn(id, rawCode));
      return true;
    }
    return false;
  }

  /* Gerçek Gamepad API tarayıcı döngüsü */
  const gpPrev = {};
  function pollGamepads() {
    if (navigator.getGamepads) {
      const pads = navigator.getGamepads();
      for (let i = 0; i < pads.length; i++) {
        const gp = pads[i];
        if (!gp) continue;
        // İlk gerçek kol bağlandığında boş bir slota yansıt
        if (!gpPrev['_seen_' + gp.index]) {
          gpPrev['_seen_' + gp.index] = true;
          const target = S.ctrl.slots.find((x) => x.kind === 'gamepad' && x.status === 'waiting') || slotById('p1');
          target.status = 'connected';
          target.device = gp.id.length > 34 ? gp.id.slice(0, 34) + '…' : gp.id;
          toast('Oyun kolu algılandı', 'ok', target.name + ' • ' + target.device);
          updateTopbarDyn();
          if (S.tab === 'controllers' || S.wizard) render();
        }
        const key = 'gp' + gp.index;
        const prev = gpPrev[key] || { btns: [], axes: [] };
        for (let b = 0; b < gp.buttons.length; b++) {
          const pressed = gp.buttons[b].pressed || gp.buttons[b].value > 0.5;
          if (pressed && !prev.btns[b]) {
            const code = 'GP:B' + b;
            if (S.ctrl.assign) finishAssign(code);
            else if (S.tab === 'controllers' || (S.wizard && S.wizard.step === 2)) matchInputToVisual(code);
            else handleGamepadNav(b);
          }
          prev.btns[b] = pressed;
        }
        for (let a = 0; a < Math.min(4, gp.axes.length); a++) {
          const v = gp.axes[a];
          const dir = v > 0.65 ? '+' : v < -0.65 ? '-' : '';
          if (dir && prev.axes[a] !== dir) {
            const code = 'GP:A' + a + dir;
            if (S.ctrl.assign) finishAssign(code);
            else if (S.tab === 'controllers' || (S.wizard && S.wizard.step === 2)) matchInputToVisual(code);
          }
          prev.axes[a] = dir;
        }
        gpPrev[key] = prev;
      }
    }
    requestAnimationFrame(pollGamepads);
  }

  function handleGamepadNav(btn) {
    if (btn === 12) moveFocus('up');
    else if (btn === 13) moveFocus('down');
    else if (btn === 14) moveFocus('left');
    else if (btn === 15) moveFocus('right');
    else if (btn === 0) activateFocus();
    else if (btn === 1) handleEscape();
    else if (btn === 4) cycleTab(-1);
    else if (btn === 5) cycleTab(1);
  }

  /* ==================================================================
     12. AYARLAR SEKMESİ & DİNAMİK ROM URL / KATALOG YÖNETİCİSİ
     ================================================================== */
  const SET_SECTIONS = [
    { id: 'general', label: 'Genel ve Arayüz', icon: 'sliders-horizontal' },
    { id: 'sources', label: 'ROM Kaynakları ve Katalog', icon: 'globe' },
    { id: 'cores', label: 'Sistem Çekirdekleri', icon: 'cpu' },
    { id: 'display', label: 'Görüntü ve Performans', icon: 'monitor-play' },
    { id: 'storage', label: 'Depolama', icon: 'hard-drive' },
    { id: 'about', label: 'Sistem ve Mimari', icon: 'layers' }
  ];

  function segOpt(key, opts) {
    return '<div class="seg">' + opts.map((o) =>
      '<button class="' + (S.settings[key] === o[0] ? 'active ' : '') + 'fx" data-nid="opt-' + key + '-' + o[0] + '" data-act="set-opt" data-arg="' + key + ':' + o[0] + '" data-legend="Seç">' + esc(o[1]) + '</button>'
    ).join('') + '</div>';
  }

  function setGeneralHtml() {
    return '<h2>Genel ve Arayüz</h2><p class="lead">Konsol kabuğu ölçeği, dil ve ilk kurulum tercihleri.</p>' +
      '<div class="opt"><div class="o-t"><b>Arayüz Ölçeği</b><span>Koltuktan TV mesafesi için 10-Foot TV ölçeğini veya PC ekranı için Standart Masaüstü ölçeğini seçin.</span></div>' + segOpt('scale', [['desktop', 'Standart Masaüstü'], ['tv', '10-Foot TV Ölçeği']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Cihaz Profili</b><span>Kontrol ipuçları ve varsayılan etkileşim düzeni seçilen cihaza göre uyarlanır.</span></div>' + segOpt('device', [['pc', 'Windows PC'], ['tv', 'Android TV / Box'], ['mobile', 'Telefon / Tablet']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Arayüz Dili</b><span>Menüler ve sistem bildirimleri için görüntüleme dili.</span></div>' + segOpt('lang', [['tr', 'Türkçe'], ['en', 'English']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Sistem Bildirimleri</b><span>İndirme tamamlandığında veya kontrolcü bağlandığında köşe bildirimlerini göster.</span></div>' + segOpt('notify', [['on', 'Açık'], ['off', 'Kapalı']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Otomatik Hızlı Kayıt</b><span>Oyundan çıkarken son ilerlemenizi otomatik olarak kaydeder.</span></div>' + segOpt('autosave', [['on', 'Açık'], ['off', 'Kapalı']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>İlk Kurulum Sihirbazı</b><span>Dil, cihaz profili, kontrolcü testi ve ilk katalog bağlantısı adımlarını yeniden açın.</span></div>' +
        '<button class="btn fx" data-nid="set-relaunch-wz" data-act="wizard-open" data-legend="Kurulum Sihirbazını Başlat">' + icon('rotate-ccw') + 'Kurulum Sihirbazını Tekrar Çalıştır</button></div>';
  }

  function setSourcesHtml() {
    const sc = S.scan;
    const srcList = S.sources.map((src) =>
      '<div class="panel src">' +
        '<div class="s-ic">' + icon(src.status === 'active' ? 'database' : 'triangle-alert') + '</div>' +
        '<div style="min-width:0"><b>' + esc(src.name) + ' <span class="pill ' + (src.status === 'active' ? 'ok' : 'err') + '">' + (src.status === 'active' ? 'Etkin' : 'Erişilemiyor') + '</span></b>' +
        '<div class="url">' + esc(src.url) + '</div>' +
        '<div class="meta" style="margin-top:.2rem">' + esc(src.type) + ' • ' + src.count + ' oyun • Son eşitleme: ' + esc(src.sync) + '</div></div>' +
        '<div class="acts">' +
          '<button class="btn sm fx" data-nid="src-sync-' + src.id + '" data-act="src-rescan" data-arg="' + src.id + '">' + icon('refresh-cw') + 'Tara</button>' +
          (src.id !== 'src-default' ? '<button class="btn sm ghost fx" data-nid="src-del-' + src.id + '" data-act="src-del" data-arg="' + src.id + '">' + icon('trash-2') + '</button>' : '') +
        '</div></div>'
    ).join('');

    const logHtml = sc.log.length
      ? sc.log.map((l) => '<div class="ln ' + (l.cls || '') + '"><span class="ts">' + l.ts + '</span><span class="msg">' + esc(l.msg) + '</span></div>').join('')
      : '<div class="placeholder">Bir katalog URL\'si girip "Ekle ve Tara" butonuna basın veya aşağıdaki hazır test senaryolarından birini çalıştırın.</div>';

    const tblHtml = sc.results.length ? '<div class="panel" style="overflow:hidden"><table class="tbl"><thead><tr><th>Ham Dosya Adı (No-Intro)</th><th>Temiz Başlık</th><th>Platform</th><th>Hedef Dizin</th><th>Durum</th></tr></thead><tbody>' +
      sc.results.map((r) => '<tr><td class="raw">' + esc(r.raw) + '</td><td class="clean">' + esc(r.clean || '—') + '</td><td>' + esc(r.plat || '—') + '</td><td class="path">' + esc(r.path || '—') + '</td><td>' +
        (r.skip ? '<span class="pill">Atlandı</span>' : '<span class="pill ok">Kataloğa Eklendi</span>') + '</td></tr>').join('') +
      '</tbody></table></div>' : '';

    const errHtml = sc.error ? '<div class="err-card"><div class="e-ic">' + icon('triangle-alert') + '</div><div><b>' + esc(sc.error.title) + '</b><p>' + esc(sc.error.desc) + '</p>' +
      '<ul><li>URL\'nin herkese açık bir Archive.org koleksiyonuna veya geçerli JSON katalog dosyasına işaret ettiğini doğrulayın.</li><li>Kurumsal ağ veya güvenlik duvarı erişimi kısıtlıyor olabilir.</li></ul>' +
      '<div class="acts"><button class="btn sm fx" data-nid="err-retry" data-act="scen" data-arg="broken">' + icon('refresh-cw') + 'Tekrar Dene</button>' +
      '<button class="btn sm ghost fx" data-nid="err-clear" data-act="scan-clear">' + icon('x') + 'Kapat</button></div></div></div>' : '';

    return '<h2>ROM Kaynakları ve Katalog URL Sistemi</h2><p class="lead">Archive.org koleksiyon URL\'leri veya uyumlu JSON katalog bağlantıları ekleyin. Dosya adları otomatik temizlenir, kapaklar eşleştirilir ve platform dizinleri hazırlanır.</p>' +
      '<div class="set-block" style="margin-top:0"><div class="section-title">Yeni Kaynak Ekle</div>' +
        '<div class="add-src"><label class="field ' + (sc.invalid ? 'invalid' : '') + '">' + icon('link') +
          '<input class="fx" data-nid="src-url" data-input="src-url" placeholder="https://archive.org/details/... veya https://.../catalog.json" value="' + esc(sc.url) + '" autocomplete="off" spellcheck="false" data-legend="URL Gir">' +
        '</label><button class="btn primary fx" data-nid="src-add" data-act="src-add" ' + (sc.running ? 'disabled' : '') + ' data-legend="URL Ekle ve Tara">' + icon(sc.running ? 'loader-circle' : 'plus') + (sc.running ? 'Taranıyor...' : 'Ekle ve Tara') + '</button></div>' +
      '</div>' +
      '<div class="set-block"><div class="section-title">Hazır Test Senaryoları</div><div class="scen-grid">' +
        '<button class="scen fx" data-nid="scen-ok" data-act="scen" data-arg="ok" data-legend="Geçerli Katalog Taramasını Çalıştır">' +
          '<span class="sn">SENARYO 01</span><b>' + icon('circle-check') + 'Geçerli Archive.org / JSON Taraması</b>' +
          '<span>No-Intro etiketlerini temizler, kapakları eşleştirir, /roms/{platform}/ dizin önizlemesini çıkarır ve 8 yeni oyunu kataloğa ekler.</span></button>' +
        '<button class="scen fx" data-nid="scen-broken" data-act="scen" data-arg="broken" data-legend="Bozuk Link Hata Yönetimi">' +
          '<span class="sn">SENARYO 02</span><b>' + icon('circle-x') + 'Bozuk / Erişilemeyen Link Hatası</b>' +
          '<span>HTTP 404 / zaman aşımı durumunu, kullanıcı dostu hata kartını ve yeniden deneme akışını simüle eder.</span></button>' +
        '<button class="scen fx" data-nid="scen-resume" data-act="scen" data-arg="resume" data-legend="Bağlantı Kopması ve Devam Etme Testi">' +
          '<span class="sn">SENARYO 03</span><b>' + icon('wifi-off') + 'Bağlantı Kopması ve Kaldığı Yerden Devam</b>' +
          '<span>Aktif bir indirmeyi başlatır, bağlantıyı 3 saniye keser, ardından otomatik bağlanıp kaldığı yüzdeden sürdürür.</span></button>' +
      '</div></div>' +
      '<div class="set-block"><div class="section-title">Tarama Günlüğü ve Eşleştirme Önizlemesi</div><div class="scan-grid">' +
        errHtml + '<div class="scan-log" id="scan-log">' + logHtml + '</div>' + tblHtml +
      '</div></div>' +
      '<div class="set-block"><div class="section-title">Kayıtlı Katalog Kaynakları (' + S.sources.length + ')</div><div class="src-list">' + srcList + '</div></div>';
  }

  function setCoresHtml() {
    return '<h2>Sistem Çekirdekleri</h2><p class="lead">Uygulama boyutunu küçük tutmak için sistem çekirdekleri ihtiyaç anında indirilir. İsterseniz buradan önceden indirip kaldırabilirsiniz.</p>' +
      '<div class="opt" style="padding-top:0"><div class="o-t"><b>İhtiyaç Anında Otomatik İndirme</b><span>Yüklü olmayan bir platformun oyununu başlattığınızda gerekli çekirdek arka planda otomatik hazırlanır.</span></div>' + segOpt('autoCore', [['on', 'Açık'], ['off', 'Yalnızca Manuel']]) + '</div>' +
      '<div class="panel set-block">' + D.PLATFORMS.map((p) => {
        const c = S.cores[p.id];
        const q = coreQueued(p.id);
        return '<div class="core-row"><div class="core-ic" style="width:2.4rem;height:2.4rem;border-radius:var(--r)">' + icon('cpu') + '</div>' +
          '<div><b>' + esc(p.name) + '</b><span class="meta">Motor: ' + esc(c.engine) + ' • Boyut: ' + fmtSize(c.sizeMB) + '</span></div>' +
          corePill(p.id) +
          (c.installed
            ? '<button class="btn sm ghost fx" data-nid="core-rm-' + p.id + '" data-act="core-rm" data-arg="' + p.id + '">Kaldır</button>'
            : q ? '<button class="btn sm fx" data-nid="core-q-' + p.id + '" data-act="drawer">Kuyrukta</button>'
            : '<button class="btn sm fx" data-nid="core-dl-' + p.id + '" data-act="core-dl" data-arg="' + p.id + '">' + icon('download') + 'İndir</button>') +
        '</div>';
      }).join('') + '</div>';
  }

  function setDisplayHtml() {
    return '<h2>Görüntü ve Performans</h2><p class="lead">Karmaşık teknik ayarlar yerine sade konsol ön ayarları.</p>' +
      '<div class="opt"><div class="o-t"><b>Görüntü Stili</b><span>Klasik oyunların ekranda nasıl görüneceğini belirler.</span></div>' + segOpt('video', [['original', 'Orijinal Keskin'], ['crt', 'Klasik CRT Tarama'], ['smooth', 'Yumuşatılmış']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>En-Boy Oranı</b><span>Orijinal 4:3 çerçeve veya geniş ekran doldurma.</span></div>' + segOpt('aspect', [['original', 'Orijinal (4:3)'], ['wide', 'Geniş (16:9)'], ['fill', 'Tam Ekran']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Performans Profili</b><span>Taşınabilir cihazlarda pil ömrü ile yüksek kare hızı arasında denge kurar.</span></div>' + segOpt('perf', [['balanced', 'Dengeli'], ['perf', 'Yüksek Performans'], ['battery', 'Pil Tasarrufu']]) + '</div>' +
      '<div class="opt"><div class="o-t"><b>Geri Sarma (Rewind)</b><span>Hızlı Menü üzerinden son birkaç saniyeyi geri almanıza olanak tanır.</span></div>' + segOpt('rewind', [['on', 'Açık'], ['off', 'Kapalı']]) + '</div>';
  }

  function setStorageHtml() {
    const gamesMB = S.games.filter((g) => g.installed).reduce((a, g) => a + g.sizeMB, 0);
    const coresMB = Object.values(S.cores).filter((c) => c.installed).reduce((a, c) => a + c.sizeMB, 0);
    const savesMB = 14.6;
    const totalGB = 128;
    const usedMB = gamesMB + coresMB + savesMB;
    const pct = (v) => Math.max(0.8, (v / (totalGB * 1024)) * 100).toFixed(2);

    return '<h2>Depolama</h2><p class="lead">Yüklü oyunlar, sistem çekirdekleri ve kayıt dosyalarının disk kullanımı.</p>' +
      '<div class="panel" style="padding:1.25rem">' +
        '<div style="display:flex;justify-content:space-between;align-items:baseline"><b>Toplam Kullanım: ' + fmtSize(usedMB) + ' / ' + totalGB + ' GB</b><span class="meta">Boş alan: ' + (totalGB - usedMB / 1024).toFixed(1) + ' GB</span></div>' +
        '<div class="storage-bar"><i style="width:' + pct(gamesMB) + '%;background:var(--accent)"></i><i style="width:' + pct(coresMB) + '%;background:var(--ok)"></i><i style="width:' + pct(savesMB) + '%;background:var(--warn)"></i></div>' +
        '<div class="storage-legend"><span style="--c:var(--accent)">Oyunlar (' + fmtSize(gamesMB) + ')</span><span style="--c:var(--ok)">Çekirdekler (' + fmtSize(coresMB) + ')</span><span style="--c:var(--warn)">Kayıtlar (' + fmtSize(savesMB) + ')</span></div>' +
      '</div>' +
      '<div class="panel set-block" style="padding:1.25rem"><div class="section-title">Varsayılan Klasör Yapısı</div>' +
        '<div class="mono meta" style="line-height:1.9">/roms/{atari, nes, snes, gba, genesis, ps1, psp, arcade}/<br>/cores/libretro-on-demand/<br>/saves/states/</div>' +
      '</div>';
  }

  function setAboutHtml() {
    return '<h2>Sistem ve Mimari Vizyonu</h2><p class="lead">Bu etkileşimli prototip, nihai native ExonCore platformunun kullanıcı arayüzü ve akış modelini temsil eder.</p>' +
      '<div class="panel" style="padding:1.25rem"><div class="section-title">Nihai Native Uygulama Katmanları</div><div class="arch">' +
        '<div class="arch-layer"><b>Arayüz Kabuğu</b><span>Flutter (Android, Android TV / Google TV, Windows PC) — 60/120 Hz konsol kabuğu, 10-Foot TV desteği</span></div>' +
        '<div class="arch-layer"><b>Çekirdek Köprüsü</b><span>C/C++ FFI üzerinden modüler libretro çekirdek yükleyici (ihtiyaç anında indirme ve izole çalıştırma)</span></div>' +
        '<div class="arch-layer"><b>Yüksek Performans 3B</b><span>PSP ve ağır 3B sistemler için dahili PPSSPP çekirdeği veya harici native engine köprüsü</span></div>' +
        '<div class="arch-layer"><b>Giriş ve Kontrolcü</b><span>Android InputDevice / Windows XInput &amp; DirectInput — 5 gamepad + 2 TV kumandası, canlı eşleme</span></div>' +
      '</div></div>';
  }

  VIEWS.settings = () => {
    const sec = S.set.section;
    const body = sec === 'sources' ? setSourcesHtml() : sec === 'cores' ? setCoresHtml() : sec === 'display' ? setDisplayHtml() : sec === 'storage' ? setStorageHtml() : sec === 'about' ? setAboutHtml() : setGeneralHtml();
    return '<div class="set">' +
      '<aside class="set-menu">' + SET_SECTIONS.map((x) =>
        '<button class="sm-item fx ' + (sec === x.id ? 'active' : '') + '" data-nid="sm-' + x.id + '" data-act="set-sec" data-arg="' + x.id + '" data-legend="Bölümü Aç"' + (sec === x.id ? ' data-autofocus' : '') + '>' + icon(x.icon) + '<span>' + x.label + '</span></button>'
      ).join('') + '</aside>' +
      '<section class="set-content" data-sk="set-content">' + body + '</section>' +
    '</div>';
  };

  /* ---------------- Katalog Tarayıcı & 3 Test Senaryosu ---------------- */
  let scanTimers = [];
  function clearScanTimers() { scanTimers.forEach(clearTimeout); scanTimers = []; }
  function logStamp() { const d = new Date(); return [d.getHours(), d.getMinutes(), d.getSeconds()].map((n) => String(n).padStart(2, '0')).join(':'); }
  function pushLog(msg, cls) {
    S.scan.log.push({ ts: logStamp(), msg: msg, cls: cls || '' });
    const box = $('#scan-log');
    if (box) {
      if (box.querySelector('.placeholder')) box.innerHTML = '';
      const ln = document.createElement('div');
      ln.className = 'ln ' + (cls || '');
      ln.innerHTML = '<span class="ts">' + logStamp() + '</span><span class="msg">' + esc(msg) + '</span>';
      box.appendChild(ln);
      box.scrollTop = box.scrollHeight;
    }
    const wbox = $('#wz-scan-log');
    if (wbox) {
      const ln = document.createElement('div');
      ln.className = 'ln ' + (cls || '');
      ln.innerHTML = '<span class="ts">' + logStamp() + '</span><span class="msg">' + esc(msg) + '</span>';
      wbox.appendChild(ln);
      wbox.scrollTop = wbox.scrollHeight;
    }
  }

  function runValidScan(url, name, fromWizard) {
    clearScanTimers();
    S.scan.running = true;
    S.scan.error = null;
    S.scan.invalid = false;
    S.scan.url = url;
    S.scan.log = [];
    S.scan.results = [];
    if (!fromWizard) render();

    const steps = [
      [150, 'Bağlanılıyor: ' + url, 'acc'],
      [550, 'HTTP 200 OK • Koleksiyon üst verisi alındı (' + D.SCAN_FILES.length + ' dosya)', 'ok'],
      [950, 'No-Intro / GoodTools etiket temizleyici ve platform eşleştirici başlatıldı...', '']
    ];
    let t = 1250;
    let added = 0;
    D.SCAN_FILES.forEach((item) => {
      const delay = t;
      t += 260;
      steps.push([delay, () => {
        if (item.skip) {
          S.scan.results.push({ raw: item.raw, skip: true });
          pushLog('ATLANDI  ' + item.raw + ' — ' + item.skip, 'warn');
          return;
        }
        const pid = D.detectPlatform(item.raw);
        const p = plat(pid);
        const clean = D.cleanRomName(item.raw);
        const id = 'scan-' + clean.toLowerCase().replace(/[^a-z0-9]+/g, '-');
        const path = '/roms/' + p.dir + '/' + item.raw;
        S.scan.results.push({ raw: item.raw, clean: clean, plat: p.short, path: path, skip: false });
        if (!gameById(id)) {
          S.games.unshift(hydrateGame({
            id: id, title: clean, platform: pid, genre: item.genre, year: item.year, sizeMB: item.sizeMB,
            owned: false, installed: false, fav: false, playMin: 0, last: null, saves: [],
            pop: 78 + (added % 15), hue: item.hue, sat: 36, pattern: item.pattern, file: item.raw, isNew: true,
            desc: 'Eklenen katalog kaynağından otomatik eşleştirildi. Hedef dizin: ' + path
          }));
          added++;
        }
        pushLog('EŞLEŞTİ  ' + clean + '  [' + p.short + '] → ' + path, 'ok');
      }]);
    });

    steps.push([t + 200, () => {
      S.scan.running = false;
      const existing = S.sources.find((x) => x.url === url);
      if (existing) { existing.status = 'active'; existing.sync = 'Az önce'; existing.count = S.scan.results.filter((r) => !r.skip).length; }
      else S.sources.push({ id: 'src-' + Date.now(), name: name || 'Özel Katalog Kaynağı', url: url, type: url.indexOf('archive.org') >= 0 ? 'Archive.org' : 'JSON Katalog', status: 'active', count: S.scan.results.filter((r) => !r.skip).length, sync: 'Az önce' });
      pushLog('TAMAMLANDI • ' + S.scan.results.filter((r) => !r.skip).length + ' oyun eşleştirildi, kapaklar üretildi ve Mağaza\'ya eklendi.', 'acc');
      toast('Katalog taraması tamamlandı', 'ok', (added || S.scan.results.filter((r) => !r.skip).length) + ' oyun Mağaza vitrininde hazır');
      if (fromWizard) renderWizard(); else render();
    }]);

    steps.forEach((st) => {
      scanTimers.push(setTimeout(() => {
        if (typeof st[1] === 'function') st[1]();
        else pushLog(st[1], st[2]);
      }, st[0]));
    });
  }

  function runBrokenScenario() {
    clearScanTimers();
    const url = D.SCENARIOS.broken.url;
    S.scan.running = true; S.scan.error = null; S.scan.results = []; S.scan.log = []; S.scan.url = url;
    render();
    scanTimers.push(setTimeout(() => pushLog('Bağlanılıyor: ' + url, 'acc'), 150));
    scanTimers.push(setTimeout(() => pushLog('TLS el sıkışması tamamlandı, metadata.json isteniyor...', ''), 600));
    scanTimers.push(setTimeout(() => pushLog('HATA: HTTP 404 Not Found — Koleksiyon bulunamadı veya kaldırılmış.', 'err'), 1150));
    scanTimers.push(setTimeout(() => {
      S.scan.running = false;
      S.scan.error = { title: 'Katalog kaynağına erişilemedi (HTTP 404)', desc: url + ' adresi yanıt vermedi veya koleksiyon erişime kapatılmış.' };
      toast('Katalog bağlantısı başarısız', 'err', 'HTTP 404 • Kaynak bulunamadı');
      render();
    }, 1350));
  }

  function runResumeScenario() {
    clearScanTimers();
    S.scan.error = null; S.scan.log = [];
    // Henüz yüklü olmayan büyükçe bir oyun seç (PS1/PSP)
    const target = S.games.find((g) => !g.installed && g.sizeMB >= 400 && !S.queue.some((q) => q.key === g.id)) || S.games.find((g) => !g.installed);
    if (target) {
      // Çekirdeği hızlı test için hazır varsay ki doğrudan oyun indirilsin
      S.cores[target.platform].installed = true;
      enqueueGame(target);
    }
    pushLog('İndirme devam ettirme (Resume) senaryosu başlatıldı.', 'acc');
    toast('Bağlantı kesintisi simülasyonu başladı', 'info', '2 saniye içinde ağ kesilecek ve otomatik devam edecek');
    openDrawer();

    scanTimers.push(setTimeout(() => {
      S.net = 'offline';
      renderTopbar();
      pushLog('UYARI: Ağ bağlantısı koptu! Aktif indirme duraklatıldı, parça verisi korundu.', 'warn');
      toast('Ağ bağlantısı kesildi', 'warn', 'İndirme mevcut ilerlemede bekletiliyor...');
      renderDrawer();
    }, 2000));

    scanTimers.push(setTimeout(() => {
      S.net = 'online';
      renderTopbar();
      const a = activeItem();
      pushLog('Ağ yeniden kuruldu • HTTP Range isteğiyle kaldığı yerden (%' + (a ? qPct(a) : 0) + ') devam ediliyor.', 'ok');
      toast('Bağlantı yeniden sağlandı', 'ok', a ? a.title + ' %' + qPct(a) + ' konumundan devam ediyor' : 'İndirmeler sürdürülüyor');
      renderDrawer();
    }, 5200));
  }

  function addCustomUrl() {
    const raw = (S.scan.url || '').trim();
    if (!/^https?:\/\/.+\..+/i.test(raw)) {
      S.scan.invalid = true;
      toast('Geçersiz URL biçimi', 'err', 'https://archive.org/details/... veya geçerli bir JSON URL girin');
      render('src-url');
      return;
    }
    if (/404|broken|hata|kaldirilmis/i.test(raw)) { D.SCENARIOS.broken.url = raw; runBrokenScenario(); return; }
    const host = raw.replace(/^https?:\/\//i, '').split('/')[0];
    runValidScan(raw, host + ' Kataloğu', false);
  }

  /* ==================================================================
     13. İHTİYAÇ ANINDA ÇEKİRDEK HAZIRLAMA & OYUN İÇİ SİMÜLASYON
     ================================================================== */
  function prepCore(g, onReady) {
    const p = plat(g.platform), c = S.cores[p.id];
    S.prep = { game: g };
    const el = $('#core-prep');
    el.innerHTML = '<div class="prep-box"><div class="spinner"></div>' +
      '<h3>Sistem Çekirdeği Hazırlanıyor...</h3>' +
      '<p>' + esc(p.name) + ' için gerekli bileşen (' + fmtSize(c.sizeMB) + ') otomatik indiriliyor. Bu işlem yalnızca ilk açılışta yapılır.</p>' +
      '<div class="progress stripe"><i id="prep-bar" style="width:12%"></i></div>' +
      '<div class="prep-steps"><span class="on" id="ps-1">1. Bileşen indiriliyor</span><span id="ps-2">2. Doğrulanıyor</span><span id="ps-3">3. Başlatılıyor</span></div></div>';
    el.classList.add('open');
    renderLegend();

    setTimeout(() => { const b = $('#prep-bar'); if (b) b.style.width = '58%'; const s1 = $('#ps-1'), s2 = $('#ps-2'); if (s1) s1.className = 'done'; if (s2) s2.className = 'on'; }, 550);
    setTimeout(() => { const b = $('#prep-bar'); if (b) b.style.width = '100%'; const s2 = $('#ps-2'), s3 = $('#ps-3'); if (s2) s2.className = 'done'; if (s3) s3.className = 'on'; }, 1150);
    setTimeout(() => {
      c.installed = true;
      S.prep = null;
      el.classList.remove('open');
      el.innerHTML = '';
      toast(p.name + ' sistem çekirdeği hazır', 'ok');
      render();
      onReady();
    }, 1600);
  }

  let gameRaf = null, gameIdle = null;
  function launchGame(g) {
    if (S.drawer) closeDrawer();
    const p = plat(g.platform);
    S.game = { g: g, menu: false, prevNid: navNid(), started: Date.now(), keys: {}, px: 60, py: 170, vy: 0, bullets: [], stars: [], t: 0 };
    for (let i = 0; i < 42; i++) S.game.stars.push({ x: Math.random() * 320, y: Math.random() * 200, v: 0.3 + Math.random() * 1.4 });
    g.lastTs = Date.now();

    const ov = $('#game-overlay');
    const vs = S.settings.video === 'crt' ? 'vs-crt' : S.settings.video === 'smooth' ? 'vs-smooth' : '';
    const ar = S.settings.aspect === 'wide' ? 'ar-wide' : S.settings.aspect === 'fill' ? 'ar-fill' : '';
    ov.innerHTML =
      '<div class="g-stage"><div class="g-screen ' + vs + ' ' + ar + '" id="g-screen"><canvas id="g-canvas" width="320" height="240"></canvas><div class="crt"></div></div></div>' +
      '<div class="g-top"><span class="badge">' + esc(p.short) + '</span><span class="badge soft">' + esc(g.title) + '</span><span class="pill ok">60 FPS</span></div>' +
      '<div class="g-hint"><kbd>Esc</kbd>Hızlı Menü / Çık</div>' +
      '<div class="g-boot"><div class="gb-in">' + LOGO + '<div>EXONCORE • ' + esc(p.name) + '</div><b>' + esc(g.title) + '</b></div></div>' +
      '<div class="qm-wrap" id="qm-wrap"><div id="qm"></div></div>';
    ov.classList.add('open');
    ov.classList.remove('idle');
    refreshIcons();
    renderLegend();
    resetGameIdle();
    runGameLoop();
  }

  function resetGameIdle() {
    clearTimeout(gameIdle);
    const ov = $('#game-overlay');
    if (ov) ov.classList.remove('idle');
    gameIdle = setTimeout(() => { if (S.game && !S.game.menu && ov) ov.classList.add('idle'); }, 3500);
  }

  function runGameLoop() {
    const cv = $('#g-canvas');
    if (!cv || !S.game) return;
    const ctx = cv.getContext('2d');
    const hue = S.game.g.hue;
    function frame() {
      if (!S.game) return;
      const st = S.game;
      if (!st.menu) {
        st.t += 1;
        // Basit etkileşimli retro sahne
        if (st.keys.left) st.px = Math.max(16, st.px - 2.4);
        if (st.keys.right) st.px = Math.min(304, st.px + 2.4);
        st.py += st.vy; st.vy += 0.38;
        if (st.py >= 176) { st.py = 176; st.vy = 0; }
        st.bullets.forEach((b) => { b.x += 5; });
        st.bullets = st.bullets.filter((b) => b.x < 330);
      }
      ctx.fillStyle = 'hsl(' + hue + ',26%,9%)';
      ctx.fillRect(0, 0, 320, 240);
      // Yıldızlar
      ctx.fillStyle = 'rgba(243,244,246,.35)';
      st.stars.forEach((s) => {
        if (!st.menu) { s.x -= s.v; if (s.x < 0) s.x = 320; }
        ctx.fillRect(Math.floor(s.x), Math.floor(s.y), 2, 2);
      });
      // Dağ silüeti
      ctx.fillStyle = 'hsl(' + hue + ',28%,15%)';
      for (let x = 0; x < 320; x += 20) {
        const h = 24 + Math.sin((x + st.t * 0.4) * 0.04) * 14;
        ctx.fillRect(x, 190 - h, 20, h);
      }
      // Zemin
      ctx.fillStyle = 'hsl(' + hue + ',22%,22%)';
      ctx.fillRect(0, 190, 320, 50);
      ctx.fillStyle = '#3B82F6';
      ctx.fillRect(0, 190, 320, 2);
      // Oyuncu
      ctx.fillStyle = '#F3F4F6';
      ctx.fillRect(Math.floor(st.px - 6), Math.floor(st.py - 14), 12, 14);
      ctx.fillStyle = '#3B82F6';
      ctx.fillRect(Math.floor(st.px - 3), Math.floor(st.py - 11), 8, 4);
      // Mermiler
      ctx.fillStyle = '#F59E0B';
      st.bullets.forEach((b) => ctx.fillRect(Math.floor(b.x), Math.floor(b.y), 6, 2));
      // HUD
      ctx.fillStyle = 'rgba(243,244,246,.7)';
      ctx.font = 'bold 8px monospace';
      ctx.fillText(st.g.title.toUpperCase(), 10, 16);
      ctx.fillText('SCORE ' + String(Math.floor(st.t / 3) * 10).padStart(6, '0'), 230, 16);
      gameRaf = requestAnimationFrame(frame);
    }
    gameRaf = requestAnimationFrame(frame);
  }

  function openQuickMenu() {
    if (!S.game) return;
    S.game.menu = true;
    const g = S.game.g, p = plat(g.platform);
    const vNames = { original: 'Orijinal Keskin', crt: 'Klasik CRT', smooth: 'Yumuşatılmış' };
    const aNames = { original: '4:3 Orijinal', wide: '16:9 Geniş', fill: 'Tam Ekran' };
    $('#qm').innerHTML =
      '<div class="qm-head"><img src="' + D.cover(g) + '" alt=""><div><b>' + esc(g.title) + '</b><span>' + esc(p.name) + '</span></div></div>' +
      '<div class="qm-label">Hızlı Menü</div>' +
      '<button class="qm-item fx" data-nid="qm-resume" data-act="qm" data-arg="resume" data-autofocus>' + icon('play') + 'Oyuna Devam Et</button>' +
      '<button class="qm-item fx" data-nid="qm-save" data-act="qm" data-arg="save">' + icon('save') + 'Hızlı Kaydet<span class="qv">Slot ' + (g.saves.length + 1) + '</span></button>' +
      '<button class="qm-item fx" data-nid="qm-load" data-act="qm" data-arg="load">' + icon('rotate-ccw') + 'Son Kaydı Yükle<span class="qv">' + (g.saves.length ? 'Slot ' + g.saves[0].slot : 'Yok') + '</span></button>' +
      '<button class="qm-item fx" data-nid="qm-video" data-act="qm" data-arg="video">' + icon('image') + 'Görüntü Stili<span class="qv">' + vNames[S.settings.video] + '</span></button>' +
      '<button class="qm-item fx" data-nid="qm-aspect" data-act="qm" data-arg="aspect">' + icon('monitor') + 'En-Boy Oranı<span class="qv">' + aNames[S.settings.aspect] + '</span></button>' +
      '<button class="qm-item fx" data-nid="qm-shot" data-act="qm" data-arg="shot">' + icon('camera') + 'Ekran Görüntüsü Al</button>' +
      '<button class="qm-item danger fx" data-nid="qm-exit" data-act="qm" data-arg="exit">' + icon('log-out') + 'Oyundan Çık ve Kabuğa Dön</button>' +
      '<div class="qm-foot"><span>' + esc(p.short) + ' • 60 FPS</span><span>Esc: Çık</span></div>';
    $('#qm-wrap').classList.add('open');
    refreshIcons();
    restoreFocus('qm-resume');
    renderLegend();
  }

  function closeQuickMenu() {
    if (!S.game) return;
    S.game.menu = false;
    $('#qm-wrap').classList.remove('open');
    navEl = null;
    resetGameIdle();
    renderLegend();
  }

  function exitGame() {
    if (!S.game) return;
    cancelAnimationFrame(gameRaf);
    clearTimeout(gameIdle);
    const g = S.game.g;
    const prev = S.game.prevNid;
    const mins = Math.max(1, Math.round((Date.now() - S.game.started) / 60000));
    g.playMin += mins;
    g.lastTs = Date.now();
    S.game = null;
    const ov = $('#game-overlay');
    ov.classList.remove('open');
    ov.innerHTML = '';
    render(prev);
  }

  function qmAction(act) {
    if (!S.game) return;
    const g = S.game.g;
    if (act === 'resume') closeQuickMenu();
    else if (act === 'save') {
      const slot = Math.min(3, g.saves.length + 1);
      g.saves.unshift({ slot: slot, ts: Date.now() });
      g.saves = g.saves.slice(0, 3);
      toast('Hızlı kayıt alındı', 'ok', g.title + ' • Slot ' + slot);
      openQuickMenu();
    } else if (act === 'load') {
      if (!g.saves.length) { toast('Kayıt bulunamadı', 'warn'); return; }
      toast('Kayıt yüklendi', 'ok', 'Slot ' + g.saves[0].slot);
      closeQuickMenu();
    } else if (act === 'video') {
      const ord = ['original', 'crt', 'smooth'];
      S.settings.video = ord[(ord.indexOf(S.settings.video) + 1) % ord.length];
      ls('settings', S.settings);
      const scr = $('#g-screen');
      if (scr) { scr.classList.remove('vs-crt', 'vs-smooth'); if (S.settings.video === 'crt') scr.classList.add('vs-crt'); if (S.settings.video === 'smooth') scr.classList.add('vs-smooth'); }
      openQuickMenu();
    } else if (act === 'aspect') {
      const ord = ['original', 'wide', 'fill'];
      S.settings.aspect = ord[(ord.indexOf(S.settings.aspect) + 1) % ord.length];
      ls('settings', S.settings);
      const scr = $('#g-screen');
      if (scr) { scr.classList.remove('ar-wide', 'ar-fill'); if (S.settings.aspect === 'wide') scr.classList.add('ar-wide'); if (S.settings.aspect === 'fill') scr.classList.add('ar-fill'); }
      openQuickMenu();
    } else if (act === 'shot') {
      toast('Ekran görüntüsü kaydedildi', 'ok', '/screenshots/' + g.id + '.png');
      closeQuickMenu();
    } else if (act === 'exit') {
      exitGame();
    }
  }

  /* ==================================================================
     14. İLK KURULUM SİHİRBAZI (4 ADIM, HER ADIMDA ATLANABİLİR)
     ================================================================== */
  const WZ_STEPS = [
    { n: 'ADIM 01 / 04', title: 'ExonCore\'a Hoş Geldiniz', desc: 'Arayüz dilini ve ekran mesafenize uygun ölçeği seçin. Bu tercihleri dilediğiniz zaman Ayarlar altından değiştirebilirsiniz.' },
    { n: 'ADIM 02 / 04', title: 'Cihaz Profili Seçimi', desc: 'ExonCore; telefon, Android TV / TV Box ve Windows PC üzerinde doğal olarak çalışır. Kullandığınız cihaz tipini seçin.' },
    { n: 'ADIM 03 / 04', title: 'Hızlı Kontrolcü Algılama ve Test', desc: 'Bağlı oyun kolları ve kumandalar otomatik algılanır. Aşağıdaki şema üzerinde klavye veya oyun kolu tuşlarına basarak girişleri hemen test edebilirsiniz.' },
    { n: 'ADIM 04 / 04', title: 'İlk ROM Kaynağı / Katalog URL', desc: 'İsteğe bağlı olarak bir Archive.org koleksiyonu veya uyumlu JSON katalog bağlantısı ekleyebilirsiniz. Dilerseniz şimdilik atlayıp varsayılan vitrinle başlayabilirsiniz.' }
  ];

  function wzBodyHtml(step) {
    if (step === 0) {
      return '<div class="wz-label">Arayüz Dili</div>' +
        '<div class="opt-grid c2" style="margin-bottom:1.75rem">' +
          '<button class="ocard sm fx ' + (S.settings.lang === 'tr' ? 'active' : '') + '" data-nid="wz-lang-tr" data-act="wz-opt" data-arg="lang:tr" data-autofocus><div class="oc-ic">' + icon('globe') + '</div><div><b>Türkçe</b><span>Varsayılan sistem dili</span></div></button>' +
          '<button class="ocard sm fx ' + (S.settings.lang === 'en' ? 'active' : '') + '" data-nid="wz-lang-en" data-act="wz-opt" data-arg="lang:en"><div class="oc-ic">' + icon('globe') + '</div><div><b>English</b><span>Secondary interface language</span></div></button>' +
        '</div>' +
        '<div class="wz-label">Arayüz Ölçeği</div>' +
        '<div class="opt-grid c2">' +
          '<button class="ocard fx ' + (S.settings.scale === 'desktop' ? 'active' : '') + '" data-nid="wz-sc-desk" data-act="wz-opt" data-arg="scale:desktop"><div class="scale-prev desk"><div class="sp-bar"></div><div class="sp-row"><i></i><i></i><i></i><i></i><i></i><i></i></div></div><b>Standart Masaüstü</b><span>PC monitörleri ve yakın izleme mesafesi için kompakt, yüksek bilgi yoğunluklu görünüm.</span></button>' +
          '<button class="ocard fx ' + (S.settings.scale === 'tv' ? 'active' : '') + '" data-nid="wz-sc-tv" data-act="wz-opt" data-arg="scale:tv"><div class="scale-prev tv"><div class="sp-bar"></div><div class="sp-row"><i></i><i></i><i></i></div></div><b>10-Foot TV Ölçeği</b><span>Koltuktan televizyon ve TV Box kumandasıyla rahat okunabilen büyütülmüş konsol tipografisi.</span></button>' +
        '</div>';
    }
    if (step === 1) {
      const dev = (id, ic, t, d, af) =>
        '<button class="ocard fx ' + (S.settings.device === id ? 'active' : '') + '" data-nid="wz-dev-' + id + '" data-act="wz-opt" data-arg="device:' + id + '"' + (af ? ' data-autofocus' : '') + '><div class="oc-ic">' + icon(ic) + '</div><b>' + t + '</b><span>' + d + '</span></button>';
      return '<div class="wz-label">Birincil Cihaz Tipi</div><div class="opt-grid c3">' +
        dev('pc', 'monitor', 'Windows PC', 'Klavye, fare ve USB/Bluetooth oyun kolu desteği; yüksek çözünürlüklü masaüstü kabuğu.', true) +
        dev('tv', 'tv', 'Android TV / TV Box', '10-Foot arayüz, TV kumandası D-Pad gezintisi ve çok oyunculu Bluetooth kol desteği.') +
        dev('mobile', 'smartphone', 'Telefon / Dokunmatik', 'Taşınabilir ekran yerleşimi, dokunmatik katman veya takılabilir mobil oyun kolları.') +
      '</div>';
    }
    if (step === 2) {
      const p1 = slotById('p1');
      const conn = S.ctrl.slots.filter((x) => x.status === 'connected');
      return '<div class="wz-test">' +
        '<div><div class="wz-label">Algılanan Giriş Aygıtları (' + conn.length + ')</div><div class="detect">' +
          conn.map((x) => '<div class="detect-row"><div class="oc-ic">' + icon(x.kind === 'remote' ? 'tv' : 'gamepad-2') + '</div><div><b>' + esc(x.name) + '</b><span class="meta">' + esc(x.device) + '</span></div><span class="pill ok">Bağlı</span></div>').join('') +
        '</div><div class="live-readout" id="wz-readout" style="margin-top:1rem"><span class="dot"></span><span>Klavyeden ok tuşları, Z, X, A, S veya bağlı oyun kolu tuşlarına basarak canlı test edin.</span></div></div>' +
        '<div class="panel wz-svg"><div class="section-title">Canlı Giriş Şeması (' + esc(p1.name) + ')</div><div id="wz-svg">' + SVG.forMode(p1.mode) + '</div></div>' +
      '</div>';
    }
    const log = S.scan.log.map((l) => '<div class="ln ' + (l.cls || '') + '"><span class="ts">' + l.ts + '</span><span class="msg">' + esc(l.msg) + '</span></div>').join('');
    return '<div class="wz-label">Katalog URL Adresi (İsteğe Bağlı)</div>' +
      '<div class="add-src" style="margin-bottom:1rem"><label class="field">' + icon('link') +
        '<input class="fx" data-nid="wz-url" data-input="src-url" placeholder="https://archive.org/details/..." value="' + esc(S.scan.url) + '" autocomplete="off" spellcheck="false" data-autofocus>' +
      '</label><button class="btn primary fx" data-nid="wz-load-sample" data-act="wz-sample" ' + (S.scan.running ? 'disabled' : '') + '>' + icon('download') + (S.scan.running ? 'Taranıyor...' : 'Örnek Katalog Yükle') + '</button></div>' +
      '<p class="meta" style="margin-bottom:.75rem">Örnek katalog yüklendiğinde No-Intro dosya adları temizlenir ve 8 yeni homebrew oyun Mağaza\'ya eklenir. Bu adımı atlayıp daha sonra Ayarlar &gt; ROM Kaynakları bölümünden de ekleyebilirsiniz.</p>' +
      '<div class="scan-log wz-mini-log" id="wz-scan-log">' + (log || '<div class="placeholder">Henüz bir katalog taranmadı. "Örnek Katalog Yükle" veya "Kurulumu Tamamla" ile devam edebilirsiniz.</div>') + '</div>';
  }

  function renderWizard() {
    const el = $('#wizard');
    if (!S.wizard) { el.classList.remove('open'); el.innerHTML = ''; return; }
    const step = S.wizard.step;
    const info = WZ_STEPS[step];
    const dots = WZ_STEPS.map((st, i) => '<div class="wz-step ' + (i < step ? 'done' : i === step ? 'on' : '') + '"><i></i><span>' + (i + 1) + '. ' + ['Dil ve Ölçek', 'Cihaz Profili', 'Kontrolcü', 'ROM Kaynağı'][i] + '</span></div>').join('');

    el.innerHTML =
      '<div class="wz-top"><div class="logo">' + LOGO + '<div class="logo-word">EXON<span>CORE</span></div></div>' +
        '<div class="wz-steps">' + dots + '</div>' +
        '<button class="btn ghost fx" data-nid="wz-skip" data-act="wz-skip" data-legend="Kurulumu Atla">Kurulumu Atla ' + icon('x') + '</button></div>' +
      '<div class="wz-main"><div class="wz-intro"><div class="wz-n">' + info.n + '</div><h1>' + info.title + '</h1><p>' + info.desc + '</p></div>' +
        '<div class="wz-content">' + wzBodyHtml(step) + '</div></div>' +
      '<div class="wz-foot">' +
        (step > 0 ? '<button class="btn fx" data-nid="wz-prev" data-act="wz-prev" data-legend="Önceki Adım">Geri</button>' : '<span class="meta">İstediğiniz zaman Kurulumu Atla ile ana ekrana geçebilirsiniz.</span>') +
        '<span class="spacer"></span>' +
        '<button class="btn ghost fx" data-nid="wz-skip2" data-act="wz-skip">Atla</button>' +
        (step < 3
          ? '<button class="btn primary fx" data-nid="wz-next" data-act="wz-next" data-legend="Sonraki Adım">Devam Et ' + icon('chevron-right') + '</button>'
          : '<button class="btn primary fx" data-nid="wz-done" data-act="wz-done" data-legend="Kurulumu Tamamla">' + icon('check') + 'Kurulumu Tamamla</button>') +
      '</div>';
    el.classList.add('open');
    refreshIcons();
    restoreFocus(null);
    renderLegend();
  }

  function openWizard() {
    S.wizard = { step: 0 };
    renderWizard();
  }
  function closeWizard(skipped) {
    S.wizard = null;
    ls('onboarded', true);
    renderWizard();
    render(null);
    if (skipped) toast('Kurulum atlandı', 'info', 'Ayarlar altından istediğiniz zaman tekrar çalıştırabilirsiniz');
    else toast('ExonCore kullanıma hazır', 'ok');
  }

  /* ==================================================================
     15. 2B D-PAD GEZİNTİ MOTORU, ETKİLEŞİM VE BAŞLATMA
     ================================================================== */
  let navEl = null;
  function navNid() { return navEl && navEl.dataset ? navEl.dataset.nid : null; }

  function activeScope() {
    if (S.wizard) return $('#wizard');
    if (S.modal) return $('#modal-root');
    if (S.game && S.game.menu) return $('#qm');
    if (S.drawer) return $('#drawer');
    return $('#app');
  }

  function focusables() {
    const scope = activeScope();
    if (!scope) return [];
    return $$('.fx', scope).filter((el) => {
      if (el.disabled) return false;
      const r = el.getBoundingClientRect();
      return r.width > 0 && r.height > 0;
    });
  }

  function setFocus(el, opts) {
    if (navEl && navEl !== el) navEl.classList.remove('focused');
    navEl = el || null;
    if (!navEl) { renderLegend(); return; }
    navEl.classList.add('focused');
    if (!opts || opts.scroll !== false) {
      try { navEl.scrollIntoView({ block: 'nearest', inline: 'nearest', behavior: 'smooth' }); } catch (e) { /* */ }
    }
    if (navEl.dataset.hero) setHero(navEl.dataset.hero);
    if (navEl.dataset.libsel) selectLib(navEl.dataset.libsel, false);
    renderLegend();
  }

  function restoreFocus(nid, opts) {
    const scope = activeScope();
    if (!scope) return;
    let target = nid ? $('[data-nid="' + nid + '"]', scope) : null;
    if (!target) target = $('[data-autofocus]', scope);
    if (!target) {
      const list = focusables();
      target = list.find((el) => !el.closest('#topbar')) || list[0];
    }
    setFocus(target, opts);
  }

  function moveFocus(dir) {
    const list = focusables();
    if (!list.length) return;
    if (!navEl || !navEl.isConnected || list.indexOf(navEl) < 0) { restoreFocus(null); return; }

    const cr = navEl.getBoundingClientRect();
    const cx = cr.left + cr.width / 2, cy = cr.top + cr.height / 2;
    let best = null, bestScore = Infinity;

    for (let i = 0; i < list.length; i++) {
      const el = list[i];
      if (el === navEl) continue;
      const r = el.getBoundingClientRect();
      const x = r.left + r.width / 2, y = r.top + r.height / 2;
      const dx = x - cx, dy = y - cy;
      let primary = 0, perp = 0;
      if (dir === 'right') { if (dx <= 4) continue; primary = dx; perp = Math.abs(dy); }
      else if (dir === 'left') { if (dx >= -4) continue; primary = -dx; perp = Math.abs(dy); }
      else if (dir === 'down') { if (dy <= 4) continue; primary = dy; perp = Math.abs(dx); }
      else if (dir === 'up') { if (dy >= -4) continue; primary = -dy; perp = Math.abs(dx); }

      // Yatay satırlarda öncelikli hizalama için dikey sapmayı cezalandır
      const weight = (dir === 'left' || dir === 'right') ? 3.2 : 2.2;
      const score = primary + perp * weight;
      if (score < bestScore) { bestScore = score; best = el; }
    }
    if (best) setFocus(best);
  }

  function activateFocus() {
    if (!navEl || !navEl.isConnected) { restoreFocus(null); return; }
    if (navEl.tagName === 'INPUT') { navEl.focus(); renderLegend(); return; }
    navEl.click();
  }

  function switchTab(id, focusDefault) {
    if (S.tab === id) return;
    if (S.ctrl.assign) S.ctrl.assign = null;
    S.ctrl.test = false;
    S.tab = id;
    render(focusDefault ? null : undefined);
  }

  function cycleTab(delta) {
    if (S.wizard || S.modal || S.drawer || S.game || S.prep || S.ctrl.assign) return;
    const idx = TABS.findIndex((t) => t.id === S.tab);
    const next = TABS[(idx + delta + TABS.length) % TABS.length];
    switchTab(next.id, true);
  }

  function applyScale() {
    document.documentElement.classList.toggle('scale-tv', S.settings.scale === 'tv');
  }

  function handleEscape() {
    const ae = document.activeElement;
    if (ae && ae.tagName === 'INPUT') { ae.blur(); renderLegend(); return; }
    if (S.prep) return;
    if (S.ctrl.assign) { cancelAssign(); return; }
    if (S.ctrl.test) { S.ctrl.test = false; render('ca-test'); return; }
    if (S.game) {
      if (S.game.menu) exitGame(); else openQuickMenu();
      return;
    }
    if (S.modal) { closeModal(); return; }
    if (S.drawer) { closeDrawer(); return; }
    if (S.wizard) {
      if (S.wizard.step > 0) { S.wizard.step--; renderWizard(); }
      return;
    }
    if (S.tab !== 'games') switchTab('games', true);
  }

  /* ---------------- Merkezi Aksiyon Dağıtıcısı ---------------- */
  function dispatch(act, arg, el) {
    switch (act) {
      case 'tab': switchTab(arg, true); break;
      case 'primary': primary(arg); break;
      case 'play': play(gameById(arg)); break;
      case 'install': enqueueGame(gameById(arg)); break;
      case 'fav': toggleFav(arg); break;
      case 'drawer': if (S.drawer) closeDrawer(); else openDrawer(); break;
      case 'drawer-close': closeDrawer(); break;
      case 'dl': { const p = arg.split(':'); dlAction(p[0], p.slice(1).join(':')); break; }
      case 'modal-fn': if (S.modal && S.modal._fns[+arg]) S.modal._fns[+arg](); break;

      case 'lib-goto':
        S.lib.sel = arg; S.lib.filter = 'all'; S.lib.platform = null; S.lib.q = '';
        switchTab('library', false); restoreFocus('ld-primary'); break;
      case 'lib-filter': S.lib.filter = arg; render(); break;
      case 'lib-clear-plat': S.lib.platform = null; render(); break;
      case 'lib-group': S.lib.collapsed[arg] = !S.lib.collapsed[arg]; render('grp-' + arg); break;
      case 'lib-open': selectLib(arg, true); restoreFocus('ld-primary'); break;
      case 'lib-manage': manageGame(arg); break;

      case 'store-f': {
        const p = arg.split(':');
        if (p[0] === 'p') S.store.platform = p[1];
        else if (p[0] === 'g') S.store.genre = p[1];
        else if (p[0] === 's') S.store.sort = p[1];
        render(); break;
      }

      case 'plat-open':
        S.lib.platform = arg; S.lib.filter = 'all'; S.lib.q = ''; S.lib.sel = null;
        switchTab('library', true); break;

      case 'ctrl-slot': S.ctrl.sel = arg; S.ctrl.assign = null; S.ctrl.readout = null; render('slot-' + arg); break;
      case 'ctrl-mode': curSlot().mode = arg; S.ctrl.assign = null; persistSlots(); render('cm-' + arg); break;
      case 'ctrl-assign': startAssign(arg, false); break;
      case 'ctrl-test': S.ctrl.test = !S.ctrl.test; S.ctrl.assign = null; render('ca-test'); break;
      case 'ctrl-seq': { const btns = D.MODES[curSlot().mode].buttons; startAssign(btns[0].id, true); break; }
      case 'ctrl-reset': {
        const s = curSlot();
        s.bindings = D.slotBindings(s.id === 'p1' || s.kind === 'remote' ? 'keyboard' : 'pad');
        persistSlots(); toast(s.name + ' varsayılan tuşlara sıfırlandı', 'info'); render(); break;
      }
      case 'ctrl-toggle-conn': {
        const s = curSlot();
        if (s.status === 'connected') { s.status = 'waiting'; s.device = 'Bağlı cihaz yok'; toast(s.name + ' bağlantısı kesildi', 'info'); }
        else { s.status = 'connected'; s.device = s.kind === 'remote' ? 'TV Box Kumandası (Simüle)' : 'Kablosuz Gamepad (Simüle)'; toast(s.name + ' bağlandı', 'ok'); }
        render(); break;
      }

      case 'set-sec': S.set.section = arg; render('sm-' + arg); break;
      case 'set-opt': {
        const p = arg.split(':');
        S.settings[p[0]] = p[1];
        ls('settings', S.settings);
        if (p[0] === 'scale') applyScale();
        render('opt-' + p[0] + '-' + p[1]); break;
      }
      case 'src-add': addCustomUrl(); break;
      case 'src-rescan': {
        const src = S.sources.find((x) => x.id === arg);
        if (src) runValidScan(src.url, src.name, false); break;
      }
      case 'src-del':
        S.sources = S.sources.filter((x) => x.id !== arg);
        toast('Katalog kaynağı kaldırıldı', 'info'); render(); break;
      case 'scen':
        if (arg === 'ok') runValidScan(D.SCENARIOS.ok.url, D.SCENARIOS.ok.name, false);
        else if (arg === 'broken') runBrokenScenario();
        else if (arg === 'resume') runResumeScenario();
        break;
      case 'scan-clear': S.scan.error = null; render(); break;

      case 'core-dl':
        if (!coreQueued(arg) && !S.cores[arg].installed) {
          S.queue.push(makeItem('core', arg));
          toast(plat(arg).name + ' çekirdeği kuyruğa eklendi', 'dl');
          structural();
        }
        break;
      case 'core-rm':
        S.cores[arg].installed = false;
        toast(plat(arg).name + ' çekirdeği kaldırıldı', 'info', 'Oyunu açtığınızda otomatik yeniden indirilir');
        render(); break;

      case 'qm': qmAction(arg); break;

      case 'wizard-open': openWizard(); break;
      case 'wz-opt': {
        const p = arg.split(':');
        S.settings[p[0]] = p[1];
        if (p[0] === 'device' && p[1] === 'tv') S.settings.scale = 'tv';
        if (p[0] === 'device' && p[1] === 'pc') S.settings.scale = 'desktop';
        ls('settings', S.settings);
        applyScale();
        renderWizard();
        break;
      }
      case 'wz-sample': runValidScan(D.SCENARIOS.ok.url, D.SCENARIOS.ok.name, true); break;
      case 'wz-prev': if (S.wizard && S.wizard.step > 0) { S.wizard.step--; renderWizard(); } break;
      case 'wz-next': if (S.wizard && S.wizard.step < 3) { S.wizard.step++; renderWizard(); } break;
      case 'wz-skip': closeWizard(true); break;
      case 'wz-done': closeWizard(false); break;
      case 'noop': break;
    }
  }

  /* ---------------- Global Olay Dinleyicileri ---------------- */
  document.addEventListener('click', (e) => {
    // SVG kontrolcü tuşuna tıklama -> tuş atama
    const cbtn = e.target.closest('#ctrl-svg .cbtn');
    if (cbtn) { startAssign(cbtn.dataset.button, false); return; }

    // Çekmece veya modal arka plan tıklaması
    if (e.target.id === 'drawer-scrim') { closeDrawer(); return; }
    if (e.target.id === 'modal-root') { closeModal(); return; }

    const btn = e.target.closest('[data-act]');
    if (btn) {
      if (btn.classList.contains('fx')) setFocus(btn, { scroll: false });
      dispatch(btn.dataset.act, btn.dataset.arg || '', btn);
    }
  });

  document.addEventListener('mouseover', (e) => {
    if (S.game || S.prep) return;
    const card = e.target.closest('[data-hero]');
    if (card && S.tab === 'games') setHero(card.dataset.hero);
  });

  document.addEventListener('input', (e) => {
    const kind = e.target.dataset && e.target.dataset.input;
    if (kind === 'lib-search') {
      S.lib.q = e.target.value;
      const list = libList();
      if (!list.some((g) => g.id === S.lib.sel)) S.lib.sel = list.length ? list[0].id : null;
      patch('#lib-list', libListHtml(list));
      patch('#lib-detail', libDetailHtml(gameById(S.lib.sel)));
    } else if (kind === 'src-url') {
      S.scan.url = e.target.value;
      S.scan.invalid = false;
    }
  });

  document.addEventListener('focusin', (e) => {
    if (e.target && e.target.tagName === 'INPUT') renderLegend();
  });
  document.addEventListener('focusout', (e) => {
    if (e.target && e.target.tagName === 'INPUT') setTimeout(renderLegend, 0);
  });

  document.addEventListener('keydown', (e) => {
    // 1. Tuş atama modu aktifse her tuşu yakala (Esc hariç)
    if (S.ctrl.assign) {
      e.preventDefault();
      if (e.code === 'Escape') cancelAssign();
      else finishAssign(e.code);
      return;
    }

    // 2. Oyun içi simülasyon aktifse
    if (S.game && !S.game.menu) {
      resetGameIdle();
      if (e.code === 'Escape') { e.preventDefault(); openQuickMenu(); return; }
      const s = slotById('p1'), bind = s.bindings[s.mode], roles = D.MODES[s.mode].roles;
      if (e.code === 'ArrowLeft' || e.code === bind.left) { e.preventDefault(); S.game.keys.left = true; }
      if (e.code === 'ArrowRight' || e.code === bind.right) { e.preventDefault(); S.game.keys.right = true; }
      if (e.code === bind[roles.jump] || e.code === 'Space' || e.code === 'ArrowUp') {
        e.preventDefault(); if (S.game.py >= 175) S.game.vy = -7.2;
      }
      if (e.code === bind[roles.fire]) {
        e.preventDefault(); S.game.bullets.push({ x: S.game.px + 8, y: S.game.py - 8 });
      }
      if (roles.menu && e.code === bind[roles.menu]) { e.preventDefault(); openQuickMenu(); }
      return;
    }

    // 3. Metin kutusuna yazılırken yön/harf tuşlarını engelleme
    const ae = document.activeElement;
    if (ae && ae.tagName === 'INPUT') {
      if (e.code === 'Escape') { e.preventDefault(); ae.blur(); renderLegend(); }
      else if (e.code === 'Enter' && ae.dataset.input === 'src-url') { e.preventDefault(); if (S.wizard) runValidScan(S.scan.url || D.SCENARIOS.ok.url, 'Özel Katalog', true); else addCustomUrl(); }
      return;
    }

    // 4. Kontrolcüler sekmesi canlı test veya kurulum sihirbazı 3. adım: basılan tuşu şemada yak
    if (S.tab === 'controllers' || (S.wizard && S.wizard.step === 2)) {
      const matched = matchInputToVisual(e.code);
      if (S.ctrl.test) {
        if (e.code === 'Escape') { e.preventDefault(); handleEscape(); return; }
        if (matched) e.preventDefault();
        return;
      }
    }

    // 5. Global konsol D-Pad gezintisi
    if (e.code === 'ArrowUp') { e.preventDefault(); moveFocus('up'); }
    else if (e.code === 'ArrowDown') { e.preventDefault(); moveFocus('down'); }
    else if (e.code === 'ArrowLeft') { e.preventDefault(); moveFocus('left'); }
    else if (e.code === 'ArrowRight') { e.preventDefault(); moveFocus('right'); }
    else if (e.code === 'Enter') { e.preventDefault(); activateFocus(); }
    else if (e.code === 'Escape') { e.preventDefault(); handleEscape(); }
    else if (e.code === 'KeyQ') { e.preventDefault(); cycleTab(-1); }
    else if (e.code === 'KeyE') { e.preventDefault(); cycleTab(1); }
  });

  document.addEventListener('keyup', (e) => {
    if (!S.game) return;
    const s = slotById('p1'), bind = s.bindings[s.mode];
    if (e.code === 'ArrowLeft' || e.code === bind.left) S.game.keys.left = false;
    if (e.code === 'ArrowRight' || e.code === bind.right) S.game.keys.right = false;
  });

  /* ---------------- Başlatma ---------------- */
  function init() {
    applyScale();
    render(null);
    renderDrawer();
    setInterval(tick, 250);
    setInterval(() => { const c = $('#tb-clock'); if (c) c.textContent = clock(); }, 15000);
    requestAnimationFrame(pollGamepads);

    if (!ls('onboarded')) openWizard();
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
