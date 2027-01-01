'use strict';
/* PLAY THE LOGIC - core: screens, save, sound, results, achievements, leaderboard */
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const h = (html) => { const t = document.createElement('template'); t.innerHTML = html.trim(); return t.content.firstElementChild; };
const D = window.PTL_DATA;
const NAMES = ['IDLE', 'HIT1', 'HIT2', 'ALERT', 'A_LOW'], CODES = ['000', '001', '011', '010', '110'];
const ST_OF_CODE = { 0: 0, 1: 1, 3: 2, 2: 3, 6: 4 };
// honest number formatting: always the byte, and 3 decimals so 153 never reads as "0.60"
const f3 = (k) => (k / 256).toFixed(3);
const byteTxt = (k) => `${k}/256 = ${f3(k)}`;
const bin8 = (k) => (k >>> 0).toString(2).padStart(8, '0');
const WORLDS = [];

// ---------------- save
const SAVE_KEY = 'ptl_save_v1';
let SV = { stars: {}, best: {}, ach: {}, mute: false, board: [] };
try { SV = Object.assign(SV, JSON.parse(localStorage.getItem(SAVE_KEY) || '{}')); } catch (e) { }
const save = () => { try { localStorage.setItem(SAVE_KEY, JSON.stringify(SV)); } catch (e) { } };
const totalScore = () => Object.values(SV.best).reduce((s, x) => s + x, 0);
const totalStars = () => Object.values(SV.stars).reduce((s, x) => s + x, 0);
const maxStars = () => WORLDS.reduce((s, w) => s + w.levels.length * 3, 0);

// ---------------- sound (synthesised, no files)
let AC = null;
function sfx(kind) {
  if (SV.mute) return;
  try {
    AC = AC || new (window.AudioContext || window.webkitAudioContext)(); if (AC.state === 'suspended') AC.resume();
    const t = AC.currentTime;
    const tone = (f, d, type = 'square', v = 0.07, at = 0, f2 = null) => {
      const o = AC.createOscillator(), g = AC.createGain(); o.type = type; o.frequency.setValueAtTime(f, t + at);
      if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + at + d);
      g.gain.setValueAtTime(v, t + at); g.gain.exponentialRampToValueAtTime(0.0001, t + at + d); o.connect(g); g.connect(AC.destination); o.start(t + at); o.stop(t + at + d + 0.02);
    };
    ({
      tap: () => tone(660, 0.05, 'square', 0.04),
      flip: () => tone(880, 0.04, 'square', 0.05),
      place: () => { tone(320, 0.06, 'triangle', 0.09); tone(640, 0.08, 'triangle', 0.06, 0.05); },
      clock: () => { tone(1200, 0.03, 'square', 0.05); tone(600, 0.06, 'square', 0.04, 0.03); },
      ok: () => { tone(523, 0.08, 'square', 0.06); tone(784, 0.12, 'square', 0.06, 0.07); },
      bad: () => tone(180, 0.22, 'sawtooth', 0.07, 0, 90),
      alarm: () => { for (let i = 0; i < 3; i++) tone(880, 0.12, 'sawtooth', 0.05, i * 0.16, 660); },
      zap: () => tone(2400, 0.25, 'sawtooth', 0.06, 0, 120),
      win: () => [523, 659, 784, 1046].forEach((f, i) => tone(f, 0.16, 'square', 0.06, i * 0.09)),
      star: () => tone(1318, 0.1, 'triangle', 0.08),
    }[kind] || (() => { }))();
  } catch (e) { }
}

// ---------------- screens + top bar
const ICONS = {
  gate: '<svg viewBox="0 0 100 100"><path d="M18,22 H50 A28,28 0 0 1 50,78 H18 Z"/><path d="M4,36 H18 M4,64 H18 M78,50 H96"/></svg>',
  rush: '<svg viewBox="0 0 100 100"><rect x="8" y="30" width="18" height="40" rx="4"/><rect x="31" y="30" width="18" height="40" rx="4" style="fill:currentColor"/><rect x="54" y="30" width="18" height="40" rx="4"/><rect x="77" y="30" width="15" height="40" rx="4"/><path d="M40,14 L60,14 M40,86 L60,86"/></svg>',
  state: '<svg viewBox="0 0 100 100"><circle cx="20" cy="66" r="12"/><circle cx="50" cy="28" r="12"/><circle cx="80" cy="66" r="12"/><path d="M28,56 L42,38 M62,36 L74,54 M68,70 Q50,84 32,70"/></svg>',
  doctor: '<svg viewBox="0 0 100 100"><path d="M56,6 L28,54 H48 L40,94 L72,40 H52 Z"/><path d="M80,12 v16 M72,20 h16"/></svg>',
  arch: '<svg viewBox="0 0 100 100"><rect x="24" y="24" width="52" height="52" rx="6"/><rect x="38" y="38" width="24" height="24" rx="3"/><path d="M36,10 v14 M50,10 v14 M64,10 v14 M36,76 v14 M50,76 v14 M64,76 v14 M10,36 h14 M10,50 h14 M10,64 h14 M76,36 h14 M76,50 h14 M76,64 h14"/></svg>',
};
const BADGE = { real: ['real', 'VERIFIED CHIP SIMULATION'], sb: ['sb', 'SANDBOX CIRCUIT'], meas: ['meas', 'MEASURED DATA'], byte: ['sb', 'SCORE BYTE'] };
function setWorld(id) { if (id) document.body.dataset.world = id; else delete document.body.dataset.world; }
function show(id) { $$('.screen').forEach((s) => s.classList.toggle('on', s.id === id)); if (id === 'title') bgStart(); else bgStop(); }
function setTop(title) { $('#topT').textContent = title; $('#topS').textContent = '★ ' + totalStars() + '  ·  ' + totalScore().toLocaleString(); }
$('#mute').onclick = () => { SV.mute = !SV.mute; save(); $('#mute').textContent = SV.mute ? '♪ OFF' : '♪ ON'; if (!SV.mute) sfx('tap'); };
$('#mute').textContent = SV.mute ? '♪ OFF' : '♪ ON';
$('#home').onclick = () => { sfx('tap'); leaveLevel(); goTitle(); };
$('#aboutBtn').onclick = () => { sfx('tap'); $('#aboutO').classList.add('on'); };

// ---------------- title background: circuit traces with travelling pulses
const bgc = $('#bgc'), bgx = bgc.getContext('2d'); let bgRAF = null, traces = [];
function bgBuild() {
  const d = Math.min(2, window.devicePixelRatio || 1); bgc.width = innerWidth * d; bgc.height = innerHeight * d; bgx.setTransform(d, 0, 0, d, 0, 0);
  const G = 28, cols = Math.ceil(innerWidth / G), rows = Math.ceil(innerHeight / G); traces = [];
  for (let n = 0; n < Math.max(14, Math.round(cols * rows / 60)); n++) {
    let x = Math.floor(Math.random() * cols), y = Math.floor(Math.random() * rows); const pts = [[x * G, y * G]]; let dir = Math.floor(Math.random() * 4);
    for (let s = 0; s < 3 + Math.floor(Math.random() * 4); s++) { const L = 2 + Math.floor(Math.random() * 7); if (dir % 2) y += (dir === 1 ? 1 : -1) * L; else x += (dir === 0 ? 1 : -1) * L; pts.push([x * G, y * G]); dir = (dir + (Math.random() < 0.5 ? 1 : 3)) % 4; }
    let len = 0; for (let i = 1; i < pts.length; i++) len += Math.abs(pts[i][0] - pts[i - 1][0]) + Math.abs(pts[i][1] - pts[i - 1][1]);
    traces.push({ pts, len, t: Math.random() * len, v: 60 + Math.random() * 120, c: ['#b6f36a', '#7fd6e8', '#ffb020', '#c39bff', '#ff5d73'][n % 5] });
  }
}
function bgAt(tr, d) { let p = tr.pts; for (let i = 1; i < p.length; i++) { const L = Math.abs(p[i][0] - p[i - 1][0]) + Math.abs(p[i][1] - p[i - 1][1]); if (d <= L) { const f = L ? d / L : 0; return [p[i - 1][0] + (p[i][0] - p[i - 1][0]) * f, p[i - 1][1] + (p[i][1] - p[i - 1][1]) * f]; } d -= L; } return p[p.length - 1]; }
let bgLast = 0;
function bgLoop(now) {
  const dt = Math.min(0.05, (now - (bgLast || now)) / 1000); bgLast = now;
  bgx.clearRect(0, 0, innerWidth, innerHeight);
  for (const tr of traces) {
    bgx.strokeStyle = 'rgba(140,190,120,.10)'; bgx.lineWidth = 2; bgx.beginPath(); tr.pts.forEach(([x, y], i) => i ? bgx.lineTo(x, y) : bgx.moveTo(x, y)); bgx.stroke();
    bgx.fillStyle = 'rgba(140,190,120,.22)'; for (const [x, y] of [tr.pts[0], tr.pts[tr.pts.length - 1]]) { bgx.beginPath(); bgx.arc(x, y, 3.5, 0, 7); bgx.fill(); }
    tr.t += tr.v * dt; if (tr.t > tr.len + 80) tr.t = -20;
    for (let k = 0; k < 8; k++) { const d = tr.t - k * 6; if (d < 0 || d > tr.len) continue; const [x, y] = bgAt(tr, d); bgx.fillStyle = tr.c; bgx.globalAlpha = (1 - k / 8) * 0.85; bgx.beginPath(); bgx.arc(x, y, k ? 2.4 : 3.6, 0, 7); bgx.fill(); }
    bgx.globalAlpha = 1;
  }
  bgRAF = requestAnimationFrame(bgLoop);
}
function bgStart() { if (bgRAF) return; bgBuild(); bgLast = 0; bgRAF = requestAnimationFrame(bgLoop); }
function bgStop() { if (bgRAF) cancelAnimationFrame(bgRAF); bgRAF = null; }
addEventListener('resize', () => { if (bgRAF) bgBuild(); if ($('#map').classList.contains('on')) drawTrace(); });

// ---------------- toasts, pops, combos, fx
let toastT = null;
function toast(txt, icon = '★') { const t = $('#toast'); t.innerHTML = `<i>${icon}</i><span>${txt}</span>`; t.classList.remove('on'); void t.offsetWidth; t.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(() => t.classList.remove('on'), 2800); }
function popAt(el, txt, bad) { const r = el.getBoundingClientRect(); const p = h(`<div class="pop ${bad ? 'bad' : ''}">${txt}</div>`); p.style.left = (r.left + r.width / 2 - 40) + 'px'; p.style.top = (r.top + 10) + 'px'; document.body.appendChild(p); setTimeout(() => p.remove(), 950); }
function comboPop(n) { const p = h(`<div class="combo-pop">×${n}<small>COMBO</small></div>`); document.body.appendChild(p); setTimeout(() => p.remove(), 950); }
function shake(el) { el.classList.remove('shake'); void el.offsetWidth; el.classList.add('shake'); }
function glow(el) { el.classList.remove('flashg'); void el.offsetWidth; el.classList.add('flashg'); }
const fx = $('#fx'), fxc = fx.getContext('2d'); let parts = [];
function confetti(n = 140) {
  fx.width = innerWidth; fx.height = innerHeight;
  const cols = ['#b6f36a', '#f2c14e', '#7fd6e8', '#ff5d73', '#c39bff', '#eef3ea'];
  const start = !parts.length;
  for (let i = 0; i < n; i++) parts.push({ x: innerWidth / 2 + (Math.random() - 0.5) * 120, y: innerHeight * 0.3, vx: (Math.random() - 0.5) * 18, vy: -Math.random() * 15 - 5, s: 5 + Math.random() * 8, c: cols[i % cols.length], r: Math.random() * 6, life: 100 + Math.random() * 50 });
  if (start) requestAnimationFrame(fxLoop);
}
function fxLoop() {
  fxc.clearRect(0, 0, fx.width, fx.height);
  parts = parts.filter((p) => p.life-- > 0);
  for (const p of parts) { p.vy += 0.42; p.vx *= 0.99; p.x += p.vx; p.y += p.vy; p.r += 0.2; fxc.save(); fxc.translate(p.x, p.y); fxc.rotate(p.r); fxc.fillStyle = p.c; fxc.fillRect(-p.s / 2, -p.s / 4, p.s, p.s / 2); fxc.restore(); }
  if (parts.length) requestAnimationFrame(fxLoop); else fxc.clearRect(0, 0, fx.width, fx.height);
}

// ---------------- achievements
const ACH = {
  first: ['FIRST LIGHT', 'Make your first circuit work', '💡'], universal: ['UNIVERSAL GATE', 'Build NOT from a NAND or NOR gate', '⊼'],
  demorgan: ['DE MORGAN', 'Build OR from NAND gates only', '¬'], voter: ['MAJORITY RULES', 'Build the 2-of-3 voter used by TMR', '⅔'],
  comparator: ['VERIFIED EQUATION', 'Rebuild STEREON\'s HIT comparator', '≥'], sniper: ['THRESHOLD SNIPER', 'Send exactly 154: the smallest HIT byte', '◎'],
  combo5: ['ON FIRE', 'Reach a ×5 combo in Binary Rush', '🔥'], minimal: ['THREE AND DONE', 'Raise an ALERT in exactly 3 clock edges', '3'],
  middle: ['MIDDLE BAND', 'Keep an ALERT alive with 0.551 frames', '◈'], tour: ['STATE TOURIST', 'Visit all five states', '⟳'],
  detective: ['COSMIC DETECTIVE', 'Find the flipped flip-flop first try', '🔍'], unfoolable: ['UNFOOLABLE', 'Zap every bit of the parity chip and never fool it', '🛡'],
  survivor: ['STILL ALERT', 'Watch TMR keep the alert through an upset', '✔'], architect: ['CHIEF ARCHITECT', '3 stars on every architect mission', '▣'],
  stars30: ['STAR COLLECTOR', 'Collect 30 stars', '★'],
};
function ach(id) {
  if (SV.ach[id] || !ACH[id]) return; SV.ach[id] = Date.now(); save(); if (CUR) (CUR.newAch = CUR.newAch || []).push(id);
  setTimeout(() => { toast('ACHIEVEMENT · ' + ACH[id][0], ACH[id][2]); sfx('star'); }, 400);
}

// ---------------- level running + results
let CUR = null;
function leaveLevel() { if (CUR && CUR.cleanup) try { CUR.cleanup(); } catch (e) { } CUR = null; $('#ovl').classList.remove('on'); closePicker && closePicker(); }
function infoFor(w, L) { const x = (window.LEARN || {})[w.id + '.' + L.id]; return x && x.info; }
function startLevel(w, i, opts) {
  leaveLevel();
  const L = w.levels[i], st = $('#lvlStage'); st.innerHTML = ''; setWorld(w.id);
  setTop(w.name + ' · ' + (i + 1) + '/' + w.levels.length);
  $('#lvlGoal').innerHTML = '';
  CUR = { world: w, idx: i, level: L, t0: performance.now(), newAch: [], quick: !!(opts && opts.quick) };
  show('level');
  const api = {
    stage: st, quick: !!(opts && opts.quick),
    goal(title, sub, meta, badge) {
      const bd = badge ? (badge[1] ? badge : BADGE[badge[0]]) : null;
      $('#lvlGoal').innerHTML = `<div class="gt">${bd ? `<span class="badge ${bd[0]}">${bd[1]}</span>` : ''}<b>${title}</b><span class="gsub">${sub || ''}</span></div><div class="meta" id="gmeta">${meta || ''}</div>${infoFor(w, L) ? '<button class="info" id="ginfo" title="Engineering detail">i</button>' : ''}`;
      const ib = $('#ginfo'); if (ib) ib.onclick = () => { sfx('tap'); const o = $('#infoO'); o.innerHTML = `<div class="card" style="text-align:left"><h3 style="font-size:clamp(26px,5vmin,44px);text-align:center">ENGINEERING DETAIL</h3><div class="lesson">${infoFor(w, L)}</div><button class="btn fill" style="width:100%;margin-top:14px">BACK TO THE GAME</button></div>`; o.classList.add('on'); };
    },
    meta(html) { const m = $('#gmeta'); if (m) m.innerHTML = html; },
    win: (r) => finishLevel(w, i, r),
    elapsed: () => (performance.now() - CUR.t0) / 1000,
  };
  CUR.cleanup = L.start(api) || null;
}
function countUp(el, to, ms = 900) { const t0 = performance.now(); const step = (t) => { const f = Math.min(1, (t - t0) / ms), e = 1 - Math.pow(1 - f, 3); el.textContent = '+' + Math.round(to * e).toLocaleString(); if (f < 1) requestAnimationFrame(step); }; requestAnimationFrame(step); }
function finishLevel(w, i, r) {
  const L = w.levels[i], id = w.id + '.' + L.id;
  const prevStars = SV.stars[id] || 0, prevBest = SV.best[id] || 0;
  SV.stars[id] = Math.max(prevStars, r.stars); SV.best[id] = Math.max(prevBest, r.pts); save();
  if (totalStars() >= 30) ach('stars30');
  setTop(w.name + ' · ' + (i + 1) + '/' + w.levels.length);
  const o = $('#ovl'), last = i + 1 >= w.levels.length, lr = (window.LEARN || {})[id] || {};
  const newA = (CUR && CUR.newAch) || [];
  o.innerHTML = `<div class="card"><div class="burst"></div><h3>${r.title || (r.stars >= 3 ? 'PERFECT!' : r.stars === 2 ? 'GREAT!' : 'SOLVED!')}</h3>
    <div class="bigst">${[1, 2, 3].map((k) => `<span class="${k <= r.stars ? 'on' : ''}" style="animation-delay:${0.2 + k * 0.22}s">★</span>`).join('')}</div>
    <div class="pts"><span id="cntUp">+0</span><small>${r.pts > prevBest && prevBest ? 'NEW PERSONAL BEST' : 'POINTS'}</small></div>
    ${r.note ? `<div class="note">${r.note}</div>` : ''}
    ${newA.length ? `<div class="achrow">${newA.map((a) => `<span>${ACH[a][2]} ${ACH[a][0]}</span>`).join('')}</div>` : ''}
    ${lr.learn ? `<div class="learn"><small>WHAT YOU JUST LEARNED</small>${lr.learn}</div>` : ''}
    ${r.lesson ? `<details><summary>ENGINEERING DETAIL ▸</summary><div>${r.lesson}</div></details>` : ''}
    <div class="acts"><button class="btn" id="oMap">LEVELS</button><button class="btn sig" id="oRe">RETRY</button><button class="btn fill" id="oNx">${last ? 'WORLDS ▶' : 'NEXT ▶'}</button></div></div>`;
  o.classList.add('on'); sfx('win'); countUp($('#cntUp'), r.pts);
  for (let k = 1; k <= r.stars; k++) setTimeout(() => sfx('star'), 260 + k * 220);
  if (r.stars >= 3) setTimeout(() => confetti(), 900);
  $('#oMap').onclick = () => { sfx('tap'); leaveLevel(); openWorld(w); };
  $('#oRe').onclick = () => { sfx('tap'); startLevel(w, i); };
  $('#oNx').onclick = () => { sfx('tap'); if (last) { leaveLevel(); goMap(); } else startLevel(w, i + 1); };
}

// ---------------- title, map, world
const GSYM = { AND: 'M8,6 H34 A22,22 0 0 1 34,50 H8 Z', OR: 'M6,6 Q18,28 6,50 Q44,50 62,28 Q44,6 6,6 Z', XOR: 'M12,6 Q24,28 12,50 Q48,50 64,28 Q48,6 12,6 Z M2,6 Q14,28 2,50', NAND: 'M6,6 H30 A22,22 0 0 1 30,50 H6 Z', NOR: 'M4,6 Q16,28 4,50 Q40,50 56,28 Q40,6 4,6 Z', NOT: 'M8,8 L50,28 L8,48 Z' };
$('#gatesRow').innerHTML = Object.entries(GSYM).map(([t, d]) => `<svg viewBox="0 0 72 56" title="${t}"><path d="${d}"/>${t === 'NAND' || t === 'NOT' || t === 'NOR' ? `<circle cx="${t === 'NAND' ? 58 : t === 'NOR' ? 62 : 56}" cy="28" r="5"/>` : ''}</svg>`).join('');
function goTitle() {
  setWorld(null); setTop('PLAY THE LOGIC'); show('title');
  const nx = nextLevel(); $('#playSub').textContent = nx ? `next · ${nx.w.name} · ${nx.w.levels[nx.i].name}` : 'all levels cleared · go for 3 stars';
  $('#picks').innerHTML = PICKS.map((p, k) => `<button class="pick" data-k="${k}" style="--w:${p.c}"><small>${p.tag}</small><b>${p.n}</b><span>${p.d}</span></button>`).join('');
  $$('#picks .pick').forEach((b) => b.onclick = () => { const p = PICKS[+b.dataset.k]; const W = WORLDS.find((x) => x.id === p.w); sfx('ok'); startLevel(W, W.levels.findIndex((x) => x.id === p.l), { quick: p.quick }); });
  $('#tStars').innerHTML = `<span><b>★ ${totalStars()}</b> / ${maxStars()}</span><span><b>${totalScore().toLocaleString()}</b> points</span><span><b>${Object.keys(SV.ach).length}</b> / ${Object.keys(ACH).length} achievements</span>`;
}
const PICKS = [
  { w: 'gate', l: 'hit', quick: true, n: 'STEREON\'S HIT DETECTOR', d: 'Wire the real comparator equation with your own gates', tag: '★ BEST · 60 s', c: '#b6f36a' },
  { w: 'doctor', l: 'fool', n: 'TRY TO FOOL THE CHIP', d: 'Cosmic rays vs Gray, parity and TMR', tag: 'CHIP DOCTOR', c: '#ff5d73' },
  { w: 'state', l: 'alarm', n: 'RAISE THE ALARM', d: 'Clock the verified FSM into ALERT', tag: 'STATE MASTER', c: '#5fd3f0' },
];
function nextLevel() { for (const w of WORLDS) for (let i = 0; i < w.levels.length; i++) if (!SV.stars[w.id + '.' + w.levels[i].id]) return { w, i }; return null; }
$('#playBtn').onclick = () => { sfx('ok'); const nx = nextLevel(); if (nx) startLevel(nx.w, nx.i); else goMap(); };
$('#mapBtn').onclick = () => { sfx('tap'); goMap(); };
$('#lbBtn').onclick = () => { sfx('tap'); goBoard(); };
const wStars = (w) => w.levels.reduce((s, L) => s + (SV.stars[w.id + '.' + L.id] || 0), 0);
function goMap() {
  setWorld(null); setTop('CHOOSE A WORLD'); show('map');
  const g = $('#worlds'); g.innerHTML = '';
  WORLDS.forEach((w, k) => {
    const got = wStars(w), mx = w.levels.length * 3;
    const b = h(`<button class="world" data-w="${w.id}"><span class="num">${k + 1}</span><div class="ic">${ICONS[w.id]}</div><h2>${w.name}</h2><p>${w.desc}</p>
      <span class="tagw">${w.realTxt}</span><div class="prog"><div class="bar"><i style="width:${100 * got / mx}%"></i></div><b>★ ${got}/${mx}</b></div></button>`);
    b.style.setProperty('--w', w.color); b.style.setProperty('--w2', w.color2);
    b.onclick = () => { sfx('tap'); openWorld(w); }; g.appendChild(b);
  });
  requestAnimationFrame(drawTrace);
}
function drawTrace() {
  const sv = $('#trace'), wrap = $('.mapwrap').getBoundingClientRect(); const cs = $$('#worlds .world').map((e) => e.getBoundingClientRect());
  if (!cs.length) return;
  const pts = cs.map((r) => [r.left - wrap.left + r.width / 2, r.top - wrap.top + Math.min(70, r.height / 3)]);
  let d = `M${pts[0][0]},${pts[0][1]}`; for (let i = 1; i < pts.length; i++) { const [x0, y0] = pts[i - 1], [x1, y1] = pts[i]; const my = (y0 + y1) / 2; d += ` V${my} H${x1} V${y1}`; }
  let lit = 0; for (const w of WORLDS) { if (wStars(w) > 0) lit++; else break; }
  let d2 = `M${pts[0][0]},${pts[0][1]}`; for (let i = 1; i < Math.min(pts.length, lit + 1); i++) { const [x0, y0] = pts[i - 1], [x1, y1] = pts[i]; const my = (y0 + y1) / 2; d2 += ` V${my} H${x1} V${y1}`; }
  sv.innerHTML = `<path class="t0" d="${d}"/>${lit ? `<path class="t1" d="${d2}"/>` : ''}`;
}
function openWorld(w) {
  setWorld(w.id); setTop(w.name); show('world');
  $('#wHdr').innerHTML = `<div class="ic">${ICONS[w.id]}</div><div><h2>${w.name}</h2><p>${w.desc}</p></div>`;
  const g = $('#wLevels'); g.innerHTML = '';
  let firstOpen = -1;
  w.levels.forEach((L, i) => {
    const s = SV.stars[w.id + '.' + L.id] || 0, prev = i === 0 || SV.stars[w.id + '.' + w.levels[i - 1].id];
    const lock = !prev; if (!lock && !s && firstOpen < 0) firstOpen = i;
    const bd = L.real ? BADGE[L.real] : null;
    const b = h(`<button class="lvl ${lock ? 'lock' : ''} ${s ? 'done' : ''} ${firstOpen === i ? 'next' : ''}"><div class="pad">${lock ? '🔒' : i + 1}</div><b>${L.name}</b><span class="s">${L.sub}</span>
      ${bd ? `<span class="tagr ${bd[0] === 'real' ? 'v' : bd[0]}">${bd[1]}</span>` : ''}
      <div class="stars">${[1, 2, 3].map((k) => `<span class="${k <= s ? 'on' : ''}">★</span>`).join('')}</div></button>`);
    b.onclick = () => { if (lock) { sfx('bad'); shake(b); toast('Finish level ' + i + ' first', '🔒'); return; } sfx('tap'); startLevel(w, i); };
    g.appendChild(b);
  });
}
// ---------------- Hall of Fame
function goBoard() {
  setWorld(null); setTop('HALL OF FAME'); show('board');
  const b = (SV.board || []).slice().sort((x, y) => y.s - x.s);
  const P = [b[1], b[0], b[2]], cls = ['p2', 'p1', 'p3'], rank = [2, 1, 3];
  $('#podium').innerHTML = b.length ? P.map((r, k) => `<div class="pod ${cls[k]}">${r ? `<div class="who">${r.n}</div><div class="pts">${r.s.toLocaleString()} · ★${r.st}</div>` : '<div class="who" style="color:var(--dim)">—</div><div class="pts">&nbsp;</div>'}<div class="blk">${rank[k]}</div></div>`).join('') : '';
  $('#lbT').innerHTML = b.length > 3 ? b.slice(3, 10).map((r, i) => `<tr><td>${i + 4}</td><td>${r.n}</td><td>★ ${r.st}</td><td>${r.s.toLocaleString()}</td></tr>`).join('') : (b.length ? '' : '<tr><td colspan="4" class="empty">No champions yet. Play, then save your score below.</td></tr>');
  $('#lbMy').textContent = `${totalScore().toLocaleString()} · ★ ${totalStars()}`;
  $('#achs').innerHTML = Object.entries(ACH).map(([k, [n, d, ic]]) => `<div class="ach ${SV.ach[k] ? 'on' : ''}"><div class="md">${SV.ach[k] ? ic : '🔒'}</div><div><b>${n}</b><span>${d}</span></div></div>`).join('');
}
$('#lbSave').onclick = () => {
  const n = ($('#lbName').value || 'PLAYER').toUpperCase().slice(0, 12); if (!totalScore()) { toast('Score some points first!', '!'); return; }
  SV.board = (SV.board || []).concat({ n, s: totalScore(), st: totalStars(), t: Date.now() }); save(); sfx('win'); confetti(80); goBoard(); toast('SAVED · ' + n, '🏆');
};
let confirmNew = false;
$('#lbNew').onclick = () => {
  if (!confirmNew) { confirmNew = true; $('#lbNew').textContent = 'TAP AGAIN'; setTimeout(() => { confirmNew = false; $('#lbNew').textContent = 'NEXT PLAYER'; }, 3000); return; }
  SV.stars = {}; SV.best = {}; SV.ach = {}; SV.archStars = {}; save(); confirmNew = false; $('#lbNew').textContent = 'NEXT PLAYER'; $('#lbName').value = ''; goBoard(); toast('Ready for the next player (Hall of Fame kept)', '▶');
};
let confirmClr = false;
$('#lbClear').onclick = () => {
  if (!confirmClr) { confirmClr = true; $('#lbClear').textContent = 'TAP AGAIN: DELETE ALL SAVED NAMES'; setTimeout(() => { confirmClr = false; $('#lbClear').textContent = 'CLEAR HALL OF FAME'; }, 3000); return; }
  SV.board = []; save(); confirmClr = false; $('#lbClear').textContent = 'CLEAR HALL OF FAME'; goBoard(); toast('Hall of Fame cleared', '🗑');
};
$('#bBack').onclick = $('#mBack').onclick = () => { sfx('tap'); goTitle(); };
$('#wBack').onclick = () => { sfx('tap'); goMap(); };
var closePicker = closePicker || (() => { });
