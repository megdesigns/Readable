/* Readable for iPhone. Books, your place and everything you keep stay on this phone
   (localStorage + IndexedDB, same keys as the website). The only thing sent anywhere is a
   passage you ask to hear, which the app relays to the voice server. */
(() => {
  'use strict';
  const $ = (s, el = document) => el.querySelector(s);
  const $$ = (s, el = document) => [...el.querySelectorAll(s)];
  const esc = (t) => String(t ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const icon = (id, cls = 'ic') => `<svg class="${cls}" aria-hidden="true"><use href="#i-${id}"/></svg>`;
  const native = (msg) => { try { window.webkit?.messageHandlers?.native?.postMessage(msg); } catch (e) {} };
  const haptic = (style = 'light') => native({ type: 'haptic', style });
  const store = {
    get(k, d) { try { return JSON.parse(localStorage.getItem('readable:' + k)) ?? d; } catch (e) { return d; } },
    set(k, v) { try { localStorage.setItem('readable:' + k, JSON.stringify(v)); return true; } catch (e) { return false; } },
  };
  const slugOf = (id) => String(id).toLowerCase().replace(/[^a-z0-9]+/g, '-');
  const day = (t) => new Date(t).toLocaleDateString(undefined, { month: 'short', day: 'numeric' });

  // ---------- Text: start at the Introduction / Chapter 1, then cut into passages ----------
  // Skip the title page, contents, acknowledgements, preface: begin at the Introduction or
  // Chapter 1, whichever comes first. Works on plain-text lines and on PDF pages (one long
  // line per page), where a heading can sit after a page number or a running header.
  function fromChapterOne(text) {
    const HEAD = /(I ?N ?T ?R ?O ?D ?U ?C ?T ?I ?O ?N|Introduction|CHAPTER\s+(?:1|ONE|I)|Chapter\s+(?:1|One|I))(?![a-z0-9])/g;
    const ENTRY = /\b(?:chapter|section|part|secret\s*#)|\s\d{1,3}\s+(?=[A-Z])|(?:^|\s)\d{1,2}\s?[.|]\s?[A-Z]|\b[xvi]{1,5}\s*$/gim;
    const limit = text.length * 0.4;
    const lineStart = (at) => text.lastIndexOf('\n', at - 1) + 1;
    const lineEnd = (at) => { const n = text.indexOf('\n', at); return n < 0 ? text.length : n; };
    // A heading starts a line, or follows a page number, a sentence end, or repeats of itself.
    function standsAlone(at, len) {
      const before = text.slice(lineStart(at), at);
      const title = before.trim().length < 120 && titleLike(before.replace(/[=*_~#-]{3,}/g, ' '));
      if (before.trim() && !title && !/(?:^|\s)(?:-?\d{1,3}-?|[xvi]{1,6})\s*$|[.!?:”"’)]\s*$|(introduction|chapter)\s*$/i.test(before)) return false;
      const after = text.slice(at + len, at + len + 3);
      return !/^\s*[a-z,;(]/.test(after) || /^\s*\n/.test(after);
    }
    // "Introduction 10" / "Introduction xiii": a running header, so the section began earlier.
    const runningHeader = (at, len) => /^\s*(?:\d{1,3}|[xvi]{1,6})\s*(?:\n|$|[A-Z]?[a-z])/.test(text.slice(at + len, at + len + 12))
      && !/^\s*\d{1,3}\s*\n\s*(?:chapter|[A-Z][A-Z ]{3,})/i.test(text.slice(at + len, at + len + 40));
    // A contents page lists several entries close together.
    const entries = (from, to) => (text.slice(from, to).match(ENTRY) || []).length;
    // ...or, as lines, a run of short titles.
    const looksLikeContents = (at) => entries(at, at + 300) >= 3
      || (lineEnd(at) - at > 300 && !/[a-z][.!?]\s/.test(text.slice(at, at + 200)) && titleLike(text.slice(at, at + 200).replace(/\b\w\b/g, '')))
      || text.slice(lineEnd(at) + 1, lineEnd(at) + 400).split('\n').filter((l) => l.trim()).slice(0, 4)
        .every((l, _, all) => all.length === 4 && l.trim().length < 70 && contentsLine(l));
    // Mostly capitalised words, not counting the small ones a title leaves lower case.
    function titleLike(s) {
      const words = s.trim().split(/\s+/).filter((w) => w && !/^(of|the|and|to|a|an|in|for|on|with|is|by|as|at|or|from|into|your|you)$/.test(w));
      return words.length > 0 && words.filter((w) => /^[^a-z]*[A-Z0-9]/.test(w)).length / words.length >= 0.6;
    }
    function contentsLine(s) {
      const line = s.trim();
      if (!line) return true;
      if (line.length > 120) return (line.match(ENTRY) || []).length >= Math.max(3, line.length / 120) && (line.match(/[a-z][.!?]\s/g) || []).length < line.length / 400;
      return /\d\s*$/.test(line) || /^(\d|chapter|section|part|secret|contents)/i.test(line) || titleLike(line);
    }
    function contentsEnd(at) {
      let end = lineEnd(at);
      while (end < text.length) {
        const next = lineEnd(end + 1);
        // One subtitle in sentence case ("Get to know the Holy Spirit") does not end the contents.
        if (!contentsLine(text.slice(end + 1, next)) && !(next - end < 70 && contentsLine(text.slice(next + 1, lineEnd(next + 1))) && text.slice(next + 1, lineEnd(next + 1)).trim())) break;
        end = next;
      }
      return end + 1;
    }
    let afterContents = -1, firstEntry = false;
    HEAD.lastIndex = 0;
    for (let m; (m = HEAD.exec(text)) && m.index < limit;) {
      const at = m.index, len = m[0].length;
      if (!standsAlone(at, len)) continue;
      if (looksLikeContents(at)) {
        if (afterContents < 0) {
          const contentsWord = text.slice(Math.max(0, at - 80), at).search(/contents[^a-z]*$/i);
          firstEntry = contentsWord >= 0 || !/contents/i.test(text.slice(Math.max(0, at - 400), at));
        }
        afterContents = contentsEnd(at);
        HEAD.lastIndex = Math.max(HEAD.lastIndex, afterContents);
        continue;
      }
      if (runningHeader(at, len)) {
        // The section was already under way: it began where the contents ended.
        if (afterContents >= 0 && firstEntry) return text.slice(afterContents);
        continue;
      }
      // The contents named this section first and only a page or two sits between: start there.
      const start = afterContents >= 0 && firstEntry && at - afterContents < 3000 && /[a-z]{3,}[.!?,]/.test(text.slice(afterContents, at))
        ? afterContents : lineStart(at) === at || !text.slice(lineStart(at), at).trim() ? lineStart(at) : at;
      return text.slice(start);
    }
    return afterContents > 0 ? text.slice(afterContents) : text;
  }

  function chunkify(text) {
    const out = []; let chapter = '';
    let buf = '';
    const flush = () => { if (buf.trim().length > 20) out.push({ text: buf.trim(), chapter }); buf = ''; };
    const lines = text.split('\n');
    // A short title-case line followed by a capitalised one is a heading, not a wrapped sentence.
    const isHeading = (line, i) => line.length < 60 && !/[.!?,;:]$/.test(line)
      && line.split(/\s+/).filter((w) => /^[^a-z]*[A-Z0-9]/.test(w)).length / line.split(/\s+/).length >= 0.6
      && /^[^a-z]*[A-Z“"‘']/.test((lines.slice(i + 1).find((l) => l.trim()) || 'A').trim());
    lines.forEach((raw, index) => {
      const line = raw.trim();
      if (!line) return;
      if (isHeading(line, index)) { flush(); buf = line; flush(); return; }
      if (/^[=\-*_~#\s]{3,}$/.test(line)) return;
      const h = line.match(/^#{1,3}\s+(.*)/);
      if (h) { flush(); chapter = h[1]; return; }
      if (line.length <= 70 && !/[.!?,;:”"]$/.test(line) && line === line.toUpperCase() && /[A-Z]/.test(line)) { flush(); chapter = line.replace(/\b(\w)(\w*)/g, (m, a, b) => a + b.toLowerCase()); return; }
      line.split(/(?<=[.!?…”"])\s+/).forEach((sentence) => {
        if (buf && (buf + ' ' + sentence).length > 420) flush();
        buf += (buf ? ' ' : '') + sentence;
        if (buf.length >= 200) flush();
      });
      // A line cut off mid-sentence (hard-wrapped text, PDFs) carries on into the next one.
      if (/[.!?…”"’:)]$/.test(line) || buf.length > 420) flush();
    });
    flush();
    return out;
  }

  // ---------- Book storage (IndexedDB, shared with the website's format) ----------
  const db = (() => {
    let conn;
    const open = () => conn || (conn = new Promise((res, rej) => {
      const r = indexedDB.open('readable', 1);
      r.onupgradeneeded = () => r.result.createObjectStore('books', { keyPath: 'id' });
      r.onsuccess = () => res(r.result); r.onerror = () => rej(r.error);
    }));
    const tx = (mode, fn) => open().then((d) => new Promise((res, rej) => {
      const t = d.transaction('books', mode); const q = fn(t.objectStore('books'));
      t.oncomplete = () => res(q.result); t.onerror = () => rej(t.error); t.onabort = () => rej(t.error);
    }));
    return { put: (b) => tx('readwrite', (o) => o.put(b)), get: (id) => tx('readonly', (o) => o.get(id)), all: () => tx('readonly', (o) => o.getAll()), del: (id) => tx('readwrite', (o) => o.delete(id)) };
  })();

  let books = [];                       // {id, title, author, cover, at, openedAt, n} (text not kept in memory)
  const chunkCache = new Map();
  const prettyTitle = (name) => {
    let t = String(name).replace(/\.(pdf|txt|md)$/i, '').replace(/[_]+/g, ' ').trim();
    if (!/\s/.test(t) && /-/.test(t)) t = t.replace(/-+/g, ' ');
    if (t === t.toLowerCase()) t = t.replace(/\b([a-z])/g, (m) => m.toUpperCase()).replace(/\b(A|An|The|Of|And|To|In|For|On|With)\b(?!$)/g, (m, w, i) => i ? w.toLowerCase() : w);
    return t || 'Untitled';
  };
  const statusOf = (b) => {
    const pos = store.get('pos:' + slugOf(b.id), null);
    if (pos == null && !b.openedAt) return 'new';
    if (b.n && pos >= b.n - 1) return 'finished';
    return 'reading';
  };
  const progressOf = (b) => b.n ? Math.round(((store.get('pos:' + slugOf(b.id), 0) + 1) / b.n) * 100) : 0;
  const metaOf = (b) => b.author || 'Added by you';

  async function loadBooks() {
    try {
      const all = await db.all();
      books = all.map(({ text, ...rest }) => ({ ...rest, title: rest.title, n: rest.n || 0 }))
        .sort((a, b) => (b.openedAt || b.at || 0) - (a.openedAt || a.at || 0));
    } catch (e) { books = []; }
    document.body.classList.toggle('no-books', !books.length);
  }
  async function chunksFor(id) {
    if (chunkCache.has(id)) return chunkCache.get(id);
    const rec = await db.get(id);
    if (!rec) throw new Error('missing');
    const c = chunkify(fromChapterOne(rec.text));
    chunkCache.set(id, c);
    if (rec.n !== c.length) { rec.n = c.length; db.put(rec).catch(() => {}); const b = books.find((x) => x.id === id); if (b) b.n = c.length; }
    return c;
  }
  async function updateBook(id, patch) {
    const rec = await db.get(id); if (!rec) return;
    Object.assign(rec, patch); await db.put(rec);
    const b = books.find((x) => x.id === id); if (b) Object.assign(b, patch);
  }

  // ---------- Adding books ----------
  const fileInput = $('#fileInput');
  let adding = false;
  function chooseFile() { if (!adding) fileInput.click(); }
  fileInput.addEventListener('change', () => { const f = fileInput.files[0]; fileInput.value = ''; if (f) addFile(f); });

  async function addFile(file) {
    adding = true; $('#dropzone').classList.add('is-busy'); toast('Adding your book…', 6000);
    try {
      const name = file.name || 'Your file';
      const isPdf = file.type === 'application/pdf' || /\.pdf$/i.test(name);
      let text = '', cover = '', author = '';
      if (isPdf) {
        await loadPdfReader();
        pdfjsLib.GlobalWorkerOptions.workerSrc = 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.worker.min.js';
        const pdf = await pdfjsLib.getDocument({ data: await file.arrayBuffer() }).promise;
        try { const meta = await pdf.getMetadata(); author = (meta.info?.Author || '').trim(); } catch (e) {}
        try { cover = await renderCover(await pdf.getPage(1)); } catch (e) {}
        const pages = [];
        for (let p = 1; p <= pdf.numPages; p++) {
          const content = await (await pdf.getPage(p)).getTextContent();
          const t = content.items.map((it) => it.str).join(' ').replace(/\s+/g, ' ').trim();
          if (t) pages.push(t);
        }
        text = pages.join('\n\n');
      } else {
        text = await file.text();
      }
      if (!text.trim()) throw new Error('No readable text was found. Scanned PDFs need text recognition first.');
      await saveBook(prettyTitle(name), text, { cover, author: author.length < 60 ? author : '' });
    } catch (err) {
      toast(err.message || 'Could not add that file.', 4000);
    } finally {
      adding = false; $('#dropzone').classList.remove('is-busy');
    }
  }
  // The PDF reader is only fetched the first time someone adds a PDF, so the app opens instantly.
  let pdfReady;
  function loadPdfReader() {
    if (window.pdfjsLib) return Promise.resolve();
    return pdfReady || (pdfReady = new Promise((res, rej) => {
      const s = document.createElement('script');
      s.src = 'https://cdnjs.cloudflare.com/ajax/libs/pdf.js/3.11.174/pdf.min.js';
      s.onload = res;
      s.onerror = () => { pdfReady = null; rej(new Error('Adding a PDF needs an internet connection.')); };
      document.head.appendChild(s);
    }));
  }
  async function renderCover(page) {
    const v = page.getViewport({ scale: 1 });
    const scale = 360 / v.width;
    const vp = page.getViewport({ scale });
    const canvas = document.createElement('canvas');
    canvas.width = Math.round(vp.width); canvas.height = Math.round(vp.height);
    await page.render({ canvasContext: canvas.getContext('2d'), viewport: vp }).promise;
    return canvas.toDataURL('image/jpeg', 0.8);
  }
  async function saveBook(title, text, extra = {}) {
    const raw = `# ${title}\n\n${text}`;
    const id = 'up:' + title.toLowerCase().replace(/[^a-z0-9]+/g, '-') + '-' + raw.length;
    const existing = await db.get(id).catch(() => null);
    const rec = { ...(existing || {}), id, title, text: raw, at: existing?.at || Date.now(), ...extra };
    await db.put(rec);
    await loadBooks();
    toast('Added to your library');
    haptic('success');
    openBook(id);
  }

  // ---------- Keepsakes: liked, bookmarked, highlights, notes ----------
  const KINDS = {
    highlight: { key: 'highlights', label: 'Highlights', one: 'Highlight', you: 'You highlighted', dot: '--dot-highlight' },
    note: { key: 'readerNotes', label: 'Notes', one: 'Note', you: 'You noted', dot: '--dot-note' },
    liked: { key: 'likedItems', label: 'Liked', one: 'Liked', you: 'You liked', dot: '--dot-liked' },
    saved: { key: 'savedItems', label: 'Bookmarks', one: 'Bookmark', you: 'You bookmarked', dot: '--dot-bookmark' },
  };
  const listOf = (kind) => store.get(KINDS[kind].key, []);
  const allKept = () => Object.keys(KINDS).flatMap((k) => listOf(k).map((x) => ({ ...x, kind: k }))).sort((a, b) => (b.at || 0) - (a.at || 0));
  const keptText = (x) => x.kind === 'highlight' ? x.excerpt : x.kind === 'note' ? x.note : x.text;
  const keptMeta = (x) => [x.title, x.chapter, day(x.at)].filter(Boolean).join(' · ');

  // ---------- Navigation ----------
  let view = 'home';
  function go(next, opts = {}) {
    if (next === 'reader' && !current.id) return;
    hideSelection(); const fs = $('#formatSheet'); if (fs.open) fs.close();
    view = next; document.body.dataset.view = next;
    if (next === 'home') renderHome();
    if (next === 'library') renderLibrary();
    if (next === 'saved') { if (opts.layout) savedLayout = opts.layout; renderSaved(); }
    if (next !== 'reader') $(`#view-${next}`).scrollTop = 0;
    paintDock();
  }
  document.addEventListener('click', (e) => {
    const g = e.target.closest('[data-go]'); if (g) { go(g.dataset.go, { layout: g.dataset.layout }); return; }
    if (e.target.closest('[data-add]')) { chooseFile(); return; }
    if (e.target.closest('[data-paste]')) { openPaste(); return; }
    const c = e.target.closest('[data-close]'); if (c) c.closest('dialog')?.close();
  });
  $('#libraryBtn').addEventListener('click', () => go('library'));
  $('#dockContinue').addEventListener('click', () => {
    if (current.id) return go('reader');
    const last = store.get('currentBookId', '') || books[0]?.id;
    if (last && books.some((b) => b.id === last)) openBook(last); else chooseFile();
  });
  function paintDock() {
    const can = current.id || books.length;
    $('#dockContinue').hidden = !can;
    $('#dockHome').setAttribute('aria-current', view === 'home' ? 'page' : 'false');
  }

  // ---------- Themes (backgrounds) and text format ----------
  // Two dark, two light to start. Add a theme here and in app.css to grow the set.
  const THEMES = {
    night: { label: 'Night', dark: true, bg: '#000', ink: '#fff' },
    midnight: { label: 'Midnight', dark: true, bg: '#0b1424', ink: '#e8eef9' },
    sky: { label: 'Sky', dark: false, bg: '#eaf3fc', ink: '#0f2440' },
    paper: { label: 'Paper', dark: false, bg: '#f7f0dc', ink: '#2b2416' },
  };
  const FONTS = {
    sans: { label: 'Sans', css: '-apple-system,BlinkMacSystemFont,"SF Pro Text",sans-serif' },
    serif: { label: 'Serif', css: '"New York",ui-serif,Georgia,serif' },
  };
  const SPACINGS = { tight: { label: 'Tight', lh: 1.3 }, normal: { label: 'Normal', lh: 1.42 }, loose: { label: 'Loose', lh: 1.65 } };
  const fmt = {
    theme: store.get('theme', localStorage.getItem('speedReaderTheme') === 'light' ? 'paper' : 'night'),
    size: store.get('textSize', 24), font: store.get('font', 'sans'), bold: store.get('bold', true), spacing: store.get('spacing', 'normal'),
  };
  if (!THEMES[fmt.theme]) fmt.theme = 'night';
  if (!SPACINGS[fmt.spacing]) fmt.spacing = 'normal';
  function applyTheme(name) {
    const t = THEMES[name]; fmt.theme = name; store.set('theme', name);
    store.set(t.dark ? 'lastDark' : 'lastLight', name);
    document.body.dataset.theme = name;
    document.body.classList.toggle('light', !t.dark);
    $('#themeBtn use').setAttribute('href', t.dark ? '#i-sun' : '#i-moon');
    $('#themeBtn').setAttribute('aria-label', t.dark ? 'Switch to a light background' : 'Switch to a dark background');
    native({ type: 'theme', value: t.dark ? 'dark' : 'light' });
    paintFormat();
  }
  function applyFormat() {
    const root = document.documentElement.style;
    root.setProperty('--passage-size', fmt.size + 'px');
    root.setProperty('--passage-font', FONTS[fmt.font].css);
    root.setProperty('--passage-weight', fmt.bold ? '600' : '400');
    root.setProperty('--passage-lh', SPACINGS[fmt.spacing].lh);
    paintFormat();
  }
  const radios = (items, current, attr) => Object.entries(items).map(([k, v]) =>
    `<button type="button" role="radio" aria-checked="${current === k}" data-${attr}="${k}"${v.css ? ` style="font-family:${v.css.replace(/"/g, "'")}"` : ''}>${v.label}</button>`).join('');
  function paintFormat() {
    $('#themes').innerHTML = Object.entries(THEMES).map(([k, t]) =>
      `<button class="swatch" type="button" role="radio" aria-checked="${fmt.theme === k}" data-theme-pick="${k}" style="--t-bg:${t.bg};--t-ink:${t.ink}"><i aria-hidden="true">Aa</i>${t.label}</button>`).join('');
    $('#fonts').innerHTML = radios(FONTS, fmt.font, 'font');
    $('#weights').innerHTML = radios({ regular: { label: 'Regular' }, bold: { label: 'Bold' } }, fmt.bold ? 'bold' : 'regular', 'weight');
    $('#spacings').innerHTML = radios(SPACINGS, fmt.spacing, 'spacing');
    $('#sizeValue').textContent = fmt.size;
    $('#sizeDown').disabled = fmt.size <= 18; $('#sizeUp').disabled = fmt.size >= 36;
  }
  // Change the look without losing your place
  const keepPlace = (fn) => { const i = readerVisible() ? currentIndex() : -1; fn(); if (i >= 0) requestAnimationFrame(() => { setFeedHeight(); feed.scrollTop = feed.children[i]?.offsetTop || 0; }); };
  $('#themeBtn').addEventListener('click', () => { applyTheme(THEMES[fmt.theme].dark ? store.get('lastLight', 'paper') : store.get('lastDark', 'night')); haptic(); });
  const formatSheet = $('#formatSheet');
  // Non-modal, so the page behind stays clear and shows each change live.
  $('#sizeBtn').addEventListener('click', (e) => { e.stopPropagation(); paintFormat(); if (formatSheet.open) formatSheet.close(); else { formatSheet.show(); formatSheet.focus(); } });
  document.addEventListener('click', (e) => { if (formatSheet.open && e.target.isConnected && !e.target.closest('#formatSheet, #sizeBtn')) formatSheet.close(); });
  formatSheet.addEventListener('keydown', (e) => { if (e.key === 'Escape') formatSheet.close(); });
  $('#themes').addEventListener('click', (e) => { const b = e.target.closest('[data-theme-pick]'); if (b) { applyTheme(b.dataset.themePick); haptic(); } });
  $('#fonts').addEventListener('click', (e) => { const b = e.target.closest('[data-font]'); if (b) keepPlace(() => { fmt.font = b.dataset.font; store.set('font', fmt.font); applyFormat(); haptic(); }); });
  $('#weights').addEventListener('click', (e) => { const b = e.target.closest('[data-weight]'); if (b) keepPlace(() => { fmt.bold = b.dataset.weight === 'bold'; store.set('bold', fmt.bold); applyFormat(); haptic(); }); });
  $('#spacings').addEventListener('click', (e) => { const b = e.target.closest('[data-spacing]'); if (b) keepPlace(() => { fmt.spacing = b.dataset.spacing; store.set('spacing', fmt.spacing); applyFormat(); haptic(); }); });
  const step = (d) => keepPlace(() => { fmt.size = Math.min(36, Math.max(18, fmt.size + d)); store.set('textSize', fmt.size); applyFormat(); haptic(); });
  $('#sizeDown').addEventListener('click', () => step(-2));
  $('#sizeUp').addEventListener('click', () => step(2));

  // ---------- Toast ----------
  let toastTimer;
  function toast(msg, ms = 1800) {
    const t = $('#toast'); t.textContent = msg; t.classList.add('show');
    clearTimeout(toastTimer); toastTimer = setTimeout(() => t.classList.remove('show'), ms);
  }

  // ---------- Covers and cards ----------
  const STATUS_DOT = { reading: 'var(--dot-reading)', new: 'var(--dot-new)', finished: 'var(--dot-finished)' };
  const STATUS_LABEL = { reading: 'Reading', new: 'New', finished: 'Finished' };
  function coverHTML(b) {
    const st = statusOf(b);
    const dot = `<span class="cover__state" style="background:${STATUS_DOT[st]}" title="${STATUS_LABEL[st]}"></span>`;
    return b.cover
      ? `<span class="cover"><img src="${b.cover}" alt="" loading="lazy" />${dot}</span>`
      : `<span class="cover cover--text" aria-hidden="true">${esc(b.title)}</span>`;
  }
  const bookLabel = (b) => `${b.title}, ${metaOf(b)}, ${STATUS_LABEL[statusOf(b)]}${statusOf(b) === 'reading' ? ', ' + progressOf(b) + '% read' : ''}`;
  function bookCard(b) {
    return `<button class="book" type="button" data-book="${esc(b.id)}" aria-label="${esc(bookLabel(b))}">${coverHTML(b)}<span class="book__title">${esc(b.title)}</span><span class="book__meta">${esc(metaOf(b))}</span></button>`;
  }
  function keptCard(x, { home = false } = {}) {
    const k = KINDS[x.kind];
    const body = x.kind === 'highlight'
      ? `<div class="card__body card__quote">${esc(x.excerpt)}</div>`
      : x.kind === 'note'
        ? `<div class="card__body">${esc(x.note)}</div>${x.quote ? `<div class="card__note-quote card__quote">${esc(x.quote.length > 140 ? x.quote.slice(0, 140) + '…' : x.quote)}</div>` : ''}`
        : `<div class="card__body">${esc(x.text.length > 220 ? x.text.slice(0, 220) + '…' : x.text)}</div>`;
    return `<article class="card" data-kept="${esc(x.id)}" data-kind="${x.kind}">
      <button class="card__open" type="button" aria-label="Open passage in ${esc(x.title)}"></button>
      <div class="card__head"><h3 class="card__title">${home ? k.you : k.one}</h3></div>
      ${body}
      <div class="card__foot"><span class="card__meta">${esc(keptMeta(x))}</span></div>
      <button class="card__more" type="button" aria-label="More options">${icon('more')}</button>
    </article>`;
  }

  // ---------- Home ----------
  function renderHome() {
    const has = books.length > 0;
    $('#homeEmpty').hidden = has; $('#homeActive').hidden = !has;
    if (!has) return;
    $('#recents').innerHTML = books.slice(0, 10).map(bookCard).join('');
    const kept = allKept().slice(0, 3);
    $('#homeSaved').innerHTML = kept.length ? kept.map((x) => keptCard(x, { home: true })).join('')
      : `<div class="card"><div class="card__title">Nothing saved yet</div><div class="card__body" style="color:var(--muted)">Like, bookmark, highlight or note a passage and it will show up here.</div></div>`;
  }

  // ---------- Library ----------
  let libFilter = 'all', libLayout = store.get('libLayout', 'grid'), libSort = 'recent';
  function renderLibrary() {
    const q = $('#librarySearch').value.trim().toLowerCase();
    const counts = { all: books.length, reading: 0, new: 0, finished: 0 };
    books.forEach((b) => counts[statusOf(b)]++);
    $('#libraryChips').innerHTML = [['all', 'All'], ['reading', 'Reading'], ['new', 'New'], ['finished', 'Finished']].map(([k, l]) =>
      `<button class="chip" type="button" data-filter="${k}" aria-pressed="${libFilter === k}">${k !== 'all' ? `<i style="--dot:${STATUS_DOT[k]}"></i>` : ''}${l} <b>${counts[k]}</b></button>`).join('');
    let list = books.filter((b) => (libFilter === 'all' || statusOf(b) === libFilter) && (!q || (b.title + ' ' + (b.author || '')).toLowerCase().includes(q)));
    if (libSort === 'title') list = list.slice().sort((a, b) => a.title.localeCompare(b.title));
    const shelf = $('#shelf');
    $('#libraryLayout use').setAttribute('href', libLayout === 'grid' ? '#i-list' : '#i-grid');
    $('#libraryLayout').setAttribute('aria-label', libLayout === 'grid' ? 'Show as list' : 'Show as grid');
    $('#librarySort').setAttribute('aria-label', libSort === 'title' ? 'Sort: by title' : 'Sort: recent first');
    if (!list.length) {
      shelf.className = '';
      shelf.innerHTML = books.length ? `<div class="empty"><strong>No books match</strong>Try another search or filter.</div>`
        : `<div class="empty"><strong>No books yet</strong>Upload a PDF or text file, or paste some text to start reading.</div>`;
      return;
    }
    if (libLayout === 'grid') {
      shelf.className = 'shelf-grid';
      shelf.innerHTML = list.map(bookCard).join('');
    } else {
      shelf.className = 'shelf-list';
      shelf.innerHTML = list.map((b) => `<div class="row"><button class="row" style="border:0;padding:0" type="button" data-book="${esc(b.id)}" aria-label="${esc(bookLabel(b))}">${coverHTML(b)}<span class="row__text"><span class="row__title">${esc(b.title)}</span><span class="row__meta" style="display:block">${esc(metaOf(b))}${statusOf(b) === 'reading' ? ' · ' + progressOf(b) + '%' : ''}</span></span></button><button class="row__more" type="button" data-book-more="${esc(b.id)}" aria-label="Options for ${esc(b.title)}">${icon('more')}</button></div>`).join('');
    }
  }
  $('#librarySearch').addEventListener('input', renderLibrary);
  $('#libraryChips').addEventListener('click', (e) => { const c = e.target.closest('[data-filter]'); if (c) { libFilter = c.dataset.filter; renderLibrary(); } });
  $('#libraryLayout').addEventListener('click', () => { libLayout = libLayout === 'grid' ? 'list' : 'grid'; store.set('libLayout', libLayout); renderLibrary(); });
  $('#librarySort').addEventListener('click', () => { libSort = libSort === 'recent' ? 'title' : 'recent'; renderLibrary(); toast(libSort === 'title' ? 'Sorted by title' : 'Sorted by most recent'); });

  // Tap a book to read it; hold (or use •••) for options
  let holdTimer, held = false;
  document.addEventListener('click', (e) => {
    const more = e.target.closest('[data-book-more]'); if (more) { bookActions(more.dataset.bookMore); return; }
    const b = e.target.closest('[data-book]'); if (b && !held) openBook(b.dataset.book);
    held = false;
  });
  document.addEventListener('touchstart', (e) => {
    const b = e.target.closest('[data-book]'); if (!b) return;
    held = false; holdTimer = setTimeout(() => { held = true; haptic('medium'); bookActions(b.dataset.book); }, 550);
  }, { passive: true });
  ['touchend', 'touchmove', 'touchcancel'].forEach((t) => document.addEventListener(t, () => clearTimeout(holdTimer), { passive: true }));
  document.addEventListener('contextmenu', (e) => { if (e.target.closest('[data-book]')) e.preventDefault(); });

  function bookActions(id) {
    const b = books.find((x) => x.id === id); if (!b) return;
    actions(b.title, [
      { label: 'Read', run: () => openBook(id) },
      { label: 'Start from the beginning', run: () => { store.set('pos:' + slugOf(id), 0); openBook(id); } },
      { label: 'Remove from library', danger: true, run: () => actions(`Remove “${b.title}”? Anything you saved from it stays in Saved.`, [
        { label: 'Remove book', danger: true, run: () => removeBook(id) }]) },
    ]);
  }
  async function removeBook(id) {
    await db.del(id).catch(() => {});
    try { localStorage.removeItem('readable:pos:' + slugOf(id)); } catch (e) {}
    chunkCache.delete(id);
    if (current.id === id) closeBook();
    if (store.get('currentBookId', '') === id) store.set('currentBookId', '');
    await loadBooks(); renderLibrary(); paintDock(); toast('Book removed');
  }

  // ---------- Saved ----------
  let savedFilter = 'all', savedLayout = 'list', savedSort = 'new';
  function renderSaved() {
    const q = $('#savedSearch').value.trim().toLowerCase();
    const all = allKept();
    const counts = { all: all.length }; Object.keys(KINDS).forEach((k) => counts[k] = all.filter((x) => x.kind === k).length);
    $('#savedChips').innerHTML = [['all', 'All'], ...Object.entries(KINDS).map(([k, v]) => [k, v.label])].map(([k, l]) =>
      `<button class="chip" type="button" data-filter="${k}" aria-pressed="${savedFilter === k}">${k !== 'all' ? `<i style="--dot:var(${KINDS[k].dot})"></i>` : ''}${l} <b>${counts[k]}</b></button>`).join('');
    let list = all.filter((x) => (savedFilter === 'all' || x.kind === savedFilter)
      && (!q || [x.title, x.chapter, x.text, x.excerpt, x.quote, x.note].some((v) => String(v || '').toLowerCase().includes(q))));
    if (savedSort === 'old') list = list.reverse();
    const el = $('#savedList');
    el.className = 'cards' + (savedLayout === 'grid' ? ' cards--grid' : '');
    $('#savedLayout use').setAttribute('href', savedLayout === 'grid' ? '#i-list' : '#i-grid');
    $('#savedLayout').setAttribute('aria-label', savedLayout === 'grid' ? 'Show as list' : 'Show as grid');
    $('#savedSort').setAttribute('aria-label', savedSort === 'old' ? 'Sort: oldest first' : 'Sort: newest first');
    el.innerHTML = list.length ? list.map((x) => keptCard(x)).join('')
      : all.length ? `<div class="empty"><strong>No matches</strong>Try another search or filter.</div>`
        : `<div class="empty"><strong>Nothing saved yet</strong>While reading, tap Like or Bookmark, or press and hold words to highlight them or add a note.</div>`;
  }
  $('#savedSearch').addEventListener('input', renderSaved);
  $('#savedChips').addEventListener('click', (e) => { const c = e.target.closest('[data-filter]'); if (c) { savedFilter = c.dataset.filter; renderSaved(); } });
  $('#savedLayout').addEventListener('click', () => { savedLayout = savedLayout === 'grid' ? 'list' : 'grid'; renderSaved(); });
  $('#savedSort').addEventListener('click', () => { savedSort = savedSort === 'new' ? 'old' : 'new'; renderSaved(); toast(savedSort === 'old' ? 'Oldest first' : 'Newest first'); });

  document.addEventListener('click', async (e) => {
    const card = e.target.closest('[data-kept]'); if (!card) return;
    const x = allKept().find((k) => k.id === card.dataset.kept && k.kind === card.dataset.kind); if (!x) return;
    const open = async () => {
      const book = books.find((b) => slugOf(b.id) === x.slug);
      if (!book) return toast('That book is no longer on this phone.', 2600);
      store.set('pos:' + x.slug, x.i); openBook(book.id);
    };
    if (e.target.closest('.card__more')) {
      actions(keptText(x)?.slice(0, 90) + (keptText(x)?.length > 90 ? '…' : ''), [
        { label: 'Open passage', run: open },
        ...(x.kind === 'note' ? [{ label: 'Edit note', run: () => openNote(x, x) }] : []),
        { label: 'Copy', run: () => { copy(x.kind === 'note' ? `${x.note}\n\n“${x.quote || x.text}”` : keptText(x)); } },
        { label: 'Remove', danger: true, run: () => { removeKept(x); } },
      ]);
    } else if (e.target.closest('.card__open')) open();
  });
  function removeKept(x) {
    store.set(KINDS[x.kind].key, listOf(x.kind).filter((k) => k.id !== x.id));
    if (x.slug === current.slug) paintSlide(x.i);
    if (view === 'saved') renderSaved(); if (view === 'home') renderHome();
    toast('Removed');
  }
  function copy(text) {
    navigator.clipboard?.writeText(text).then(() => toast('Copied')).catch(() => toast('Could not copy'));
  }

  // ---------- Action sheet ----------
  const sheet = $('#actionSheet');
  function actions(title, items) {
    if (sheet.open) sheet.close();
    $('#actionTitle').textContent = title || '';
    $('#actionList').innerHTML = items.map((it, i) => `<button type="button" data-i="${i}" class="${it.danger ? 'danger' : ''}">${esc(it.label)}</button>`).join('');
    $('#actionList').onclick = (e) => { const b = e.target.closest('[data-i]'); if (!b) return; sheet.close(); items[+b.dataset.i].run(); };
    sheet.showModal(); sheet.focus();
  }
  $$('dialog.sheet').forEach((d) => d.addEventListener('click', (e) => { if (e.target === d) d.close(); }));

  // ---------- Reader ----------
  const feed = $('#feed');
  const current = { id: '', slug: '', title: '', chunks: [] };
  const passageItem = (i) => ({ id: current.slug + ':' + i, slug: current.slug, title: current.title, chapter: current.chunks[i].chapter, i, n: current.chunks.length, text: current.chunks[i].text, at: Date.now() });

  async function openBook(id) {
    let chunks;
    try { chunks = await chunksFor(id); } catch (e) { toast('Could not open this book. Try adding it again.', 3000); return; }
    if (current.id !== id) stopListening();
    const b = books.find((x) => x.id === id);
    Object.assign(current, { id, slug: slugOf(id), title: b?.title || 'Your book', chunks });
    store.set('currentBookId', id);
    updateBook(id, { openedAt: Date.now() }).then(() => books.sort((a, c) => (c.openedAt || c.at || 0) - (a.openedAt || a.at || 0)));
    $('#readingLabel b').textContent = current.title;
    go('reader');
    renderFeed();
  }
  function closeBook() {
    stopListening();
    Object.assign(current, { id: '', slug: '', title: '', chunks: [] });
    feed.innerHTML = '';
    if (view === 'reader') go('home');
  }

  function highlightedHTML(i) {
    const src = current.chunks[i].text;
    const ranges = listOf('highlight').filter((x) => x.slug === current.slug && x.i === i).sort((a, b) => a.start - b.start);
    let html = '', at = 0;
    for (const r of ranges) {
      const s = Math.max(at, r.start), e = Math.min(src.length, r.end);
      if (e <= s) continue;
      html += esc(src.slice(at, s)) + '<mark>' + esc(src.slice(s, e)) + '</mark>'; at = e;
    }
    return html + esc(src.slice(at));
  }
  const railBtn = (act, ic, label, on, aria) => `<button type="button" data-act="${act}" class="${on ? 'on' : ''}" aria-pressed="${!!on}" aria-label="${aria}">${icon(ic)}<span aria-hidden="true">${label}</span></button>`;
  function slideHTML(i) {
    const id = current.slug + ':' + i;
    const liked = listOf('liked').some((x) => x.id === id), saved = listOf('saved').some((x) => x.id === id);
    const playing = listening && speakingAt === i;
    return `<article class="slide" data-i="${i}" aria-label="Passage ${i + 1} of ${current.chunks.length}">
      <div class="slide__body">
        <p class="passage">${highlightedHTML(i)}</p>
        <div class="rail">
          ${railBtn('like', 'heart', 'Like', liked, liked ? 'Unlike' : 'Like')}
          ${railBtn('saved', 'bookmark', 'Bookmark', saved, saved ? 'Remove bookmark' : 'Bookmark')}
          ${railBtn('listen', playing ? 'pause' : 'play', playing ? 'Pause' : 'Listen', playing, playing ? 'Pause reading aloud' : 'Listen from here')}
          ${railBtn('restart', 'restart', 'Restart', false, 'Restart book')}
        </div>
      </div>
    </article>`;
  }
  const setFeedHeight = () => feed.style.setProperty('--fh', feed.clientHeight + 'px');
  addEventListener('resize', setFeedHeight);
  function renderFeed() {
    setFeedHeight();
    feed.innerHTML = current.chunks.map((_, i) => slideHTML(i)).join('');
    const at = Math.min(store.get('pos:' + current.slug, 0), current.chunks.length - 1);
    requestAnimationFrame(() => { setFeedHeight(); feed.scrollTop = at > 0 ? feed.children[at].offsetTop : 0; paintPos(); });
  }
  function paintSlide(i) {
    const el = feed.querySelector(`.slide[data-i="${i}"]`); if (!el) return;
    el.outerHTML = slideHTML(i);
  }
  function currentIndex() {
    const y = feed.scrollTop + feed.clientHeight * 0.4, s = feed.children;
    let lo = 0, hi = s.length - 1;
    while (lo < hi) { const m = (lo + hi + 1) >> 1; if (s[m].offsetTop <= y) lo = m; else hi = m - 1; }
    return lo;
  }
  let showPercent = false;
  function paintPos() {
    if (!current.chunks.length) return;
    if (!readerVisible()) return;
    const i = currentIndex(), n = current.chunks.length, pct = Math.round(((i + 1) / n) * 100);
    const pill = $('#posPill');
    pill.textContent = (showPercent || listening) ? `${pct}%` : `${i + 1} of ${n}`;
    pill.setAttribute('aria-label', `Passage ${i + 1} of ${n}, ${pct} percent. Tap to switch.`);
  }
  $('#posPill').addEventListener('click', () => { showPercent = !showPercent; paintPos(); });
  let posTimer;
  feed.addEventListener('scroll', () => {
    paintPos(); hideSelection();
    clearTimeout(posTimer); posTimer = setTimeout(() => { if (current.slug && readerVisible()) store.set('pos:' + current.slug, currentIndex()); }, 250);
  }, { passive: true });
  const readerVisible = () => view === 'reader' && feed.clientHeight > 0 && feed.children.length;
  addEventListener('pagehide', () => { if (current.slug && readerVisible()) store.set('pos:' + current.slug, currentIndex()); });

  feed.addEventListener('click', (e) => {
    const b = e.target.closest('button[data-act]'); if (!b) return;
    const i = +b.closest('.slide').dataset.i, act = b.dataset.act;
    if (act === 'like' || act === 'saved') {
      const kind = act, id = current.slug + ':' + i, all = listOf(kind), on = all.some((x) => x.id === id);
      store.set(KINDS[kind].key, on ? all.filter((x) => x.id !== id) : [passageItem(i), ...all]);
      paintSlide(i); haptic(on ? 'light' : 'medium');
      if (!on) toast(kind === 'like' ? 'Liked' : 'Bookmarked');
    }
    if (act === 'listen') { if (listening && speakingAt === i) stopListening(); else { unlockAudio(); listenFrom(i); } }
    if (act === 'restart') {
      actions('Go back to the start of this book?', [{ label: 'Restart book', run: () => { store.set('pos:' + current.slug, 0); feed.scrollTo({ top: 0, behavior: 'smooth' }); } }]);
    }
  });

  // ---------- Press and hold: highlight or note ----------
  const pop = $('#selectionPop');
  let selected = null;
  function readSelection() {
    const sel = getSelection(); if (!sel || sel.isCollapsed || !sel.rangeCount) return null;
    const range = sel.getRangeAt(0);
    const start = range.startContainer.nodeType === 1 ? range.startContainer : range.startContainer.parentElement;
    const p = start?.closest('.passage'); if (!p || !p.contains(range.endContainer)) return null;
    const i = +p.closest('.slide').dataset.i;
    const before = document.createRange(); before.selectNodeContents(p); before.setEnd(range.startContainer, range.startOffset);
    const s = before.toString().length, e = s + range.toString().length;
    if (e - s < 2) return null;
    return { i, start: s, end: e, text: current.chunks[i].text.slice(s, e), rect: range.getBoundingClientRect() };
  }
  document.addEventListener('selectionchange', () => setTimeout(() => {
    if (view !== 'reader') return;
    selected = readSelection();
    if (!selected) return hideSelection();
    pop.hidden = false;
    const w = pop.offsetWidth, h = pop.offsetHeight, r = selected.rect;
    const left = Math.min(Math.max(12, r.left + r.width / 2 - w / 2), innerWidth - w - 12);
    const top = r.top - h - 10 > 60 ? r.top - h - 10 : r.bottom + 10;
    pop.style.left = left + 'px'; pop.style.top = top + 'px';
  }, 0));
  function hideSelection() { pop.hidden = true; }
  pop.addEventListener('mousedown', (e) => e.preventDefault());
  pop.addEventListener('touchstart', (e) => e.preventDefault(), { passive: false });
  const runSelection = (action) => {
    if (!selected) return;
    const { i, start, end, text } = selected;
    if (action === 'note') openNote({ ...passageItem(i), quote: text });
    else {
      const all = listOf('highlight');
      const overlap = all.filter((x) => x.slug === current.slug && x.i === i && x.end >= start && x.start <= end);
      const s = Math.min(start, ...overlap.map((x) => x.start)), e = Math.max(end, ...overlap.map((x) => x.end));
      const entry = { ...passageItem(i), id: overlap[0]?.id || `highlight:${Date.now()}:${Math.random().toString(36).slice(2)}`, start: s, end: e, excerpt: current.chunks[i].text.slice(s, e) };
      store.set('highlights', [entry, ...all.filter((x) => !overlap.includes(x))]);
      paintSlide(i); haptic('medium'); toast('Highlighted');
    }
    getSelection()?.removeAllRanges(); hideSelection(); selected = null;
  };
  pop.addEventListener('touchend', (e) => { const b = e.target.closest('[data-sel]'); if (b) { e.preventDefault(); runSelection(b.dataset.sel); } });
  pop.addEventListener('click', (e) => { const b = e.target.closest('[data-sel]'); if (b) runSelection(b.dataset.sel); });

  // ---------- Note sheet ----------
  const noteSheet = $('#noteSheet');
  let noteCtx = null, editing = null;
  function openNote(ctx, existing = null) {
    noteCtx = ctx; editing = existing;
    $('#noteTitle').textContent = existing ? 'Edit note' : 'Take a note';
    $('#noteSource').textContent = [ctx.title, ctx.chapter].filter(Boolean).join(' · ');
    $('#noteQuote').textContent = ctx.quote || ctx.text;
    $('#noteText').value = existing?.note || '';
    $('#noteSave').textContent = existing ? 'Save changes' : 'Save with this source';
    noteSheet.showModal();
    setTimeout(() => $('#noteText').focus(), 250);
  }
  $('#noteForm').addEventListener('submit', (e) => {
    e.preventDefault();
    const body = $('#noteText').value.trim(); if (!body || !noteCtx) return;
    const { kind, ...ctx } = noteCtx;
    const entry = { ...ctx, id: editing?.id || `note:${Date.now()}:${Math.random().toString(36).slice(2)}`, note: body, at: Date.now() };
    store.set('readerNotes', [entry, ...listOf('note').filter((x) => x.id !== editing?.id)]);
    noteSheet.close(); haptic('success'); toast(editing ? 'Note updated' : 'Note saved');
    if (view === 'saved') renderSaved(); if (view === 'home') renderHome();
    noteCtx = editing = null;
  });

  // ---------- Paste sheet ----------
  const pasteSheet = $('#pasteSheet');
  function openPaste() { $('#pasteName').value = ''; $('#pasteText').value = ''; $('#pasteSave').disabled = true; pasteSheet.showModal(); }
  $('#pasteText').addEventListener('input', () => { $('#pasteSave').disabled = $('#pasteText').value.trim().length < 40; });
  $('#pasteForm').addEventListener('submit', async (e) => {
    e.preventDefault();
    const text = $('#pasteText').value.trim(); if (text.length < 40) return;
    pasteSheet.close();
    await saveBook(prettyTitle($('#pasteName').value.trim() || text.split(/\s+/).slice(0, 6).join(' ')), text, { author: '' });
  });

  // ---------- Listening (Gemini voices via the app's relay) ----------
  const SPEAK = '/api/speak';
  const voiceSelect = $('#voiceSelect');
  const audio = new Audio();
  const clips = new Map();
  let listening = false, speakingAt = -1, turn = 0;
  voiceSelect.value = store.get('voice', 'Charon') || 'Charon';
  voiceSelect.addEventListener('change', () => { store.set('voice', voiceSelect.value); if (listening) listenFrom(speakingAt); });
  const SILENCE = (() => {
    const rate = 24000, n = Math.round(rate * 0.3), buf = new ArrayBuffer(44 + n * 2), v = new DataView(buf);
    const t = (at, s) => [...s].forEach((c, k) => v.setUint8(at + k, c.charCodeAt(0)));
    t(0, 'RIFF'); v.setUint32(4, 36 + n * 2, true); t(8, 'WAVE'); t(12, 'fmt ');
    v.setUint32(16, 16, true); v.setUint16(20, 1, true); v.setUint16(22, 1, true);
    v.setUint32(24, rate, true); v.setUint32(28, rate * 2, true); v.setUint16(32, 2, true); v.setUint16(34, 16, true);
    t(36, 'data'); v.setUint32(40, n * 2, true);
    return URL.createObjectURL(new Blob([buf], { type: 'audio/wav' }));
  })();
  function unlockAudio() { audio.src = SILENCE; audio.play().catch(() => {}); }
  function clipFor(i) {
    const key = `${voiceSelect.value}|${current.slug}|${i}`;
    if (!current.chunks[i]) return Promise.reject(new Error('The end.'));
    if (!clips.has(key)) {
      const p = fetch(`${SPEAK}?v=${encodeURIComponent(voiceSelect.value)}&t=${encodeURIComponent(current.chunks[i].text.slice(0, 1800))}`)
        .then(async (r) => { if (r.ok) return URL.createObjectURL(await r.blob()); throw new Error('The reading voice could not answer. Check your connection.'); });
      p.catch(() => clips.delete(key));
      clips.set(key, p);
      for (const [k, old] of clips) {
        const [v, s, n] = k.split('|');
        if (v !== voiceSelect.value || s !== current.slug || +n < i - 2) { old.then((u) => URL.revokeObjectURL(u)).catch(() => {}); clips.delete(k); }
      }
    }
    return clips.get(key);
  }
  function setListening(on) {
    listening = on;
    document.body.classList.toggle('is-listening', on);
    $('#readingLabel').firstChild.textContent = on ? 'Listening to: ' : 'Reading: ';
    paintPos();
  }
  async function listenFrom(i) {
    const mine = ++turn, prev = speakingAt;
    setListening(true); speakingAt = i;
    if (audio.src !== SILENCE) audio.pause();
    if (prev >= 0 && prev !== i) paintSlide(prev);
    paintSlide(i);
    const slide = feed.children[i];
    if (slide && currentIndex() !== i) feed.scrollTo({ top: slide.offsetTop, behavior: 'smooth' });
    let url;
    try { url = await clipFor(i); } catch (err) { if (mine === turn) { stopListening(); toast(err.message, 3200); } return; }
    if (mine !== turn) return;
    audio.src = url;
    audio.onended = () => { if (mine !== turn) return; if (i + 1 >= current.chunks.length) return stopListening(); listenFrom(i + 1); };
    audio.play().catch(() => { stopListening(); toast('Tap Listen again to start.'); });
    clipFor(i + 1).catch(() => {}); clipFor(i + 2).catch(() => {});
    if ('mediaSession' in navigator) {
      navigator.mediaSession.metadata = new MediaMetadata({ title: current.title, artist: `Readable · ${voiceSelect.value}` });
      navigator.mediaSession.setActionHandler('pause', () => stopListening());
      navigator.mediaSession.setActionHandler('nexttrack', () => listenFrom(Math.min(speakingAt + 1, current.chunks.length - 1)));
    }
  }
  function stopListening() {
    turn++; const was = speakingAt; speakingAt = -1;
    audio.pause(); setListening(false);
    if (was >= 0) paintSlide(was);
    $('#listenFill').style.width = '0';
  }
  audio.addEventListener('timeupdate', () => {
    if (!listening || !audio.duration || audio.src === SILENCE) return;
    $('#listenFill').style.width = (audio.currentTime / audio.duration * 100) + '%';
  });
  $('#stopListening').addEventListener('click', () => { stopListening(); haptic(); });

  // Hooks the debug build uses to load a test book and jump between screens.
  window.readableDebug = { add: (t, n) => addFile(new File([t], n, { type: 'text/plain' })), go, openBook };

  // ---------- Start ----------
  (async () => {
    applyTheme(fmt.theme); applyFormat();
    await loadBooks();
    renderHome(); paintDock();
  })();
})();
