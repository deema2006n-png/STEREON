'use strict';
/* BEAT STEREON · Drone Arcade
   OFFLINE SIMULATION: a labelled distance/speed model makes the score byte; the verified 42-gate netlist (SimCore) decides HIT, state and ALERT.
   REAL DEVICE: the phone plays the real drone recording (volume from virtual distance); the real STEREON decides (via the game server). */
const $ = (s, r = document) => r.querySelector(s), $$ = (s, r = document) => [...r.querySelectorAll(s)];
const h = (s) => { const t = document.createElement('template'); t.innerHTML = s.trim(); return t.content.firstElementChild; };
const NAMES = ['IDLE', 'HIT1', 'HIT2', 'ALERT', 'A_LOW'], CODES = ['000', '001', '011', '010', '110'], OF = { 0: 0, 1: 1, 3: 2, 2: 3, 6: 4 };
const R = 15, VMAX = 8, CLOCK_MS = 1000;
const Q = new URLSearchParams(location.search);
// ---------------- save + sound
const SK = 'bs_arcade_v1'; let SV = { stars: {}, best: {}, mute: false };
try { SV = Object.assign(SV, JSON.parse(localStorage.getItem(SK) || '{}')); } catch (e) { }
const save = () => { try { localStorage.setItem(SK, JSON.stringify(SV)); } catch (e) { } };
let AC = null, hum = null;
function ac() { try { AC = AC || new (window.AudioContext || window.webkitAudioContext)(); if (AC.state === 'suspended') AC.resume(); } catch (e) { } return AC; }
function sfx(kind) {
  if (SV.mute || !ac()) return; if (MODE === 'real' && G && G.run && !['pick', 'alarm', 'win', 'tick'].includes(kind)) return;
  const t = AC.currentTime, tone = (f, d, type = 'square', v = 0.06, at = 0, f2) => { const o = AC.createOscillator(), g = AC.createGain(); o.type = type; o.frequency.setValueAtTime(f, t + at); if (f2) o.frequency.exponentialRampToValueAtTime(f2, t + at + d); g.gain.setValueAtTime(v, t + at); g.gain.exponentialRampToValueAtTime(0.0001, t + at + d); o.connect(g); g.connect(AC.destination); o.start(t + at); o.stop(t + at + d + 0.02); };
  ({ tap: () => tone(700, 0.05, 'square', 0.04), pick: () => { tone(880, 0.07, 'square', 0.06); tone(1320, 0.12, 'square', 0.05, 0.06); }, ping: () => tone(1046, 0.08, 'sine', 0.05),
    hit: () => tone(330, 0.16, 'sawtooth', 0.06, 0, 220), esc: () => { tone(523, 0.08, 'triangle', 0.08); tone(784, 0.08, 'triangle', 0.08, 0.08); tone(1046, 0.14, 'triangle', 0.08, 0.16); },
    alarm: () => { for (let i = 0; i < 4; i++) tone(880, 0.14, 'sawtooth', 0.06, i * 0.18, 620); }, win: () => [523, 659, 784, 1046, 1318].forEach((f, i) => tone(f, 0.16, 'square', 0.06, i * 0.09)),
    tick: () => tone(1200, 0.05, 'square', 0.05), star: () => tone(1318, 0.12, 'triangle', 0.08) }[kind] || (() => { }))();
}
function humStart() {
  if (SV.mute || MODE !== 'sim' || !ac()) return; humStop();
  const o = AC.createOscillator(), o2 = AC.createOscillator(), f = AC.createBiquadFilter(), g = AC.createGain();
  o.type = 'sawtooth'; o2.type = 'sawtooth'; o.frequency.value = 120; o2.frequency.value = 123; f.type = 'lowpass'; f.frequency.value = 700; g.gain.value = 0.0;
  o.connect(f); o2.connect(f); f.connect(g); g.connect(AC.destination); o.start(); o2.start(); hum = { o, o2, f, g };
}
function humSet(spd, near) { if (!hum) return; const t = AC.currentTime; hum.o.frequency.setTargetAtTime(110 + 90 * spd, t, 0.05); hum.o2.frequency.setTargetAtTime(113 + 92 * spd, t, 0.05); hum.g.gain.setTargetAtTime(0.025 + 0.035 * spd + 0.02 * near, t, 0.08); }
function humStop() { if (hum) { try { hum.o.stop(); hum.o2.stop(); } catch (e) { } hum = null; } }
const muteBtns = () => { $('#mMute').textContent = SV.mute ? '♪ OFF' : '♪ ON'; $('#gMute').textContent = SV.mute ? '✕♪' : '♪'; };
$('#mMute').onclick = $('#gMute').onclick = () => { SV.mute = !SV.mute; save(); muteBtns(); if (SV.mute) { humStop(); if (RA.g) RA.g.gain.value = 0; } else { sfx('tap'); if (G && G.run && MODE === 'sim') humStart(); } };
muteBtns();
let toastT; function toast(t) { const e = $('#toast'); e.textContent = t; e.classList.remove('on'); void e.offsetWidth; e.classList.add('on'); clearTimeout(toastT); toastT = setTimeout(() => e.classList.remove('on'), 2400); }

// ---------------- loudness: the SAME volume law the real-device mode sends to the phone (Lina's booth calibration:
// full volume at 3 m, falls as 1/distance, behind a building -10 dB, QUIET -8 dB). OFFLINE SIMULATION maps it to a score (labelled model).
const ZONE = 3, SHADOW = 0.3, QUIETG = 0.4, QMAX = 2.5;
function volGain(r, spd, shadow, quiet) { return Math.min(1, CAL.r_full / Math.max(0.5, r)) * (shadow ? SHADOW : 1) * (quiet ? QUIETG : 1) * (0.85 + 0.15 * spd); }
const SIMM = { top: 0.88, slope: 0.05 };   // simulated microphone: score = 0.88 + 0.05 x dB  (hit threshold ~ -5.8 dB)
function simScore(gain, jitter) { const dB = 20 * Math.log10(Math.max(1e-4, gain)); return Math.max(0, Math.min(0.99, SIMM.top + SIMM.slope * dB + jitter)); }
function hitsBuilding(x, y, B) { for (const [bx, by, w, hh] of B) if (x > bx - 0.4 && x < bx + w + 0.4 && y > by - 0.4 && y < by + hh + 0.4) return true; return false; }
function segRect(x1, y1, x2, y2, [bx, by, w, hh]) {   // Lina's original line-of-sight test
  let t0 = 0, t1 = 1; const dx = x2 - x1, dy = y2 - y1;
  for (const [p, q] of [[-dx, x1 - bx], [dx, bx + w - x1], [-dy, y1 - by], [dy, by + hh - y1]]) {
    if (p === 0) { if (q < 0) return false; } else { const r = q / p; if (p < 0) { if (r > t1) return false; if (r > t0) t0 = r; } else { if (r < t0) return false; if (r < t1) t1 = r; } }
  }
  return true;
}
// ---------------- levels
const CITY = [[-8.4, 3.6, 4.8, 3], [3.6, 5.4, 3.6, 5.4], [-2.4, -7.8, 6, 2.4], [6, -6, 3, 4.2], [-11.4, -4.8, 3, 5.4]];   // Lina's buildings (x, y, w, h), scaled
const LEVELS = [
  { name: 'FIRST FLIGHT', T: 45, need: 4, B: [], p: [[9, 40], [9, 220]], tip: '<b>Drag</b> to fly. Hover in STEREON\'s <span class="r">red zone</span> for 4 s in total. Leave before the <b>3rd tick</b>, then come back.' },
  { name: 'CITY COVER', T: 50, need: 4, B: CITY, p: [[10, 150], [8, 330]], tip: 'Buildings block sound (<b>−10 dB</b>). Sneak in through their acoustic shadow.' },
  { name: 'WHISPER', T: 50, need: 6, B: CITY, p: [[7, 60], [11, 250]], tip: 'Hold <b>QUIET</b> (button or Shift): −8 dB and slower. Its battery is short, so use it in the zone.' },
  { name: 'RUSH HOUR', T: 55, need: 7, B: CITY, p: [[6, 0], [6, 120], [6, 240], [12, 60]], tip: 'Longer upload, bonus packets around the zone. <b>Break the chain</b> between visits.' },
  { name: 'GAUNTLET', T: 60, need: 9, B: [[-1.6, -5.2, 3.2, 1.6], [3.8, 1.2, 1.6, 3.2], [-5.4, 1.2, 1.6, 3.2]].concat(CITY.slice(0, 2)), p: [[4.5, 90], [4.5, 210], [4.5, 330], [10, 30], [10, 150]], tip: 'Everything you learned: shadows, QUIET and hit-and-run. <b>Score attack!</b>' },
];
// ---------------- menu
let MODE = Q.get('mode') === 'real' ? 'real' : 'sim', LV = Math.max(0, Math.min(LEVELS.length - 1, (+Q.get('level') || 1) - 1)), SERVER = false, CAL = { gain: 1, r_full: 3 }, DEV = null;
function drawMenu() {
  $('#mSim').classList.toggle('sel', MODE === 'sim'); $('#mReal').classList.toggle('sel', MODE === 'real');
  const L = $('#lvls'); L.innerHTML = '';
  LEVELS.forEach((lv, i) => {
    const s = SV.stars[MODE + i] || 0, open = i === 0 || SV.stars[MODE + (i - 1)] !== undefined || Q.has('expo');
    const b = h(`<button class="lv ${open ? '' : 'lock'} ${i === LV ? 'next' : ''}"><div class="n">${open ? i + 1 : '🔒'}</div><b>${lv.name}</b><div class="s">${[1, 2, 3].map((k) => `<span class="${k <= s ? 'on' : ''}">★</span>`).join('')}</div><div class="best">${SV.best[MODE + i] ? 'best ' + SV.best[MODE + i] : '&nbsp;'}</div></button>`);
    b.onclick = () => { if (!open) { sfx('hit'); toast('Fly level ' + i + ' first'); return; } LV = i; sfx('tap'); drawMenu(); };
    L.appendChild(b);
  });
  $('#goSub').textContent = `level ${LV + 1} · ${LEVELS[LV].name} · ${MODE === 'sim' ? 'offline simulation' : 'REAL STEREON'}`;
}
$('#mSim').onclick = () => { MODE = 'sim'; sfx('tap'); drawMenu(); };
$('#mReal').onclick = () => { if (!SERVER) return; MODE = 'real'; sfx('tap'); drawMenu(); };
$('#mBack').onclick = () => { if (history.length > 1 && document.referrer) history.back(); else location.href = SERVER ? '/' : 'index.html'; };
$('#go').onclick = () => startGame();
let PROBED = null;
async function probe() {
  if (!/^https?:/.test(location.protocol)) { $('#realSt').textContent = 'needs the STEREON laptop: open this game from its game server'; PROBED = { server: false, real: false }; return; }
  try {
    const j = await (await fetch('/api/state', { cache: 'no-store' })).json(); SERVER = true; CAL = j.cal || CAL; DEV = j.device;
    const ok = DEV && DEV.live, busy = j.busy && !(G && G.run); $('#mReal').disabled = !ok || busy;
    $('#realSt').innerHTML = !ok ? 'STEREON offline: check the dashboard' : busy ? '⏳ someone is flying against the real STEREON · one player at a time' : DEV.alert ? '⚠ STEREON is alerting · wait' : '● STEREON live · ' + (DEV.firmware || '');
    if (busy && MODE === 'real') { MODE = 'sim'; drawMenu(); }
    if (!ok && MODE === 'real') { MODE = 'sim'; drawMenu(); }
    PROBED = { server: true, real: ok && !busy };
  } catch (e) { $('#realSt').textContent = 'game server not found'; PROBED = { server: false, real: false }; }
  if ($('#menu').classList.contains('on')) setTimeout(probe, 1500);
}

// ---------------- menu background: radar sweep
const mb = $('#menuBg'), mx = mb.getContext('2d'); let mbRAF = null;
function menuBg(t) {
  const d = Math.min(2, devicePixelRatio || 1), W = innerWidth, H = innerHeight; if (mb.width !== W * d) { mb.width = W * d; mb.height = H * d; } mx.setTransform(d, 0, 0, d, 0, 0);
  mx.fillStyle = '#05080a'; mx.fillRect(0, 0, W, H); const cx = W / 2, cy = H * 0.55, RR = Math.hypot(W, H) * 0.6;
  mx.strokeStyle = 'rgba(127,214,232,.07)'; mx.lineWidth = 1; for (let r = 60; r < RR; r += 60) { mx.beginPath(); mx.arc(cx, cy, r, 0, 7); mx.stroke(); }
  const a = t / 1600; const gr = mx.createConicGradient ? mx.createConicGradient(a, cx, cy) : null;
  if (gr) { gr.addColorStop(0, 'rgba(127,214,232,.16)'); gr.addColorStop(0.08, 'rgba(127,214,232,0)'); gr.addColorStop(1, 'rgba(127,214,232,0)'); mx.fillStyle = gr; mx.beginPath(); mx.arc(cx, cy, RR, 0, 7); mx.fill(); }
  for (let i = 0; i < 5; i++) { const ang = i * 1.3 + 0.4, rr = 120 + i * 70, x = cx + Math.cos(ang) * rr, y = cy + Math.sin(ang) * rr * 0.7; const f = ((a - ang) % 6.283 + 6.283) % 6.283; mx.fillStyle = `rgba(182,243,106,${Math.max(0.08, 0.7 - f * 0.25)})`; mx.beginPath(); mx.arc(x, y, 4, 0, 7); mx.fill(); }
  mbRAF = requestAnimationFrame(menuBg);
}
function show(id) { $$('.scr').forEach((s) => s.classList.toggle('on', s.id === id)); if (id === 'menu') { if (!mbRAF) mbRAF = requestAnimationFrame(menuBg); probe(); } else { cancelAnimationFrame(mbRAF); mbRAF = null; } }

// ---------------- FSM panel
$('#sts').innerHTML = NAMES.map((n, i) => `<div><b>${n}</b><i>${CODES[i]}</i></div>`).join('');
$('#bits').innerHTML = '<i>0</i>'.repeat(8);
function fsmPaint(o) {   // o: {st, cf, k, v, alert, why, tick}
  $$('#sts div').forEach((e, i) => e.className = i === o.st ? 'on' + (i >= 3 ? ' a' : i ? ' w' : '') : '');
  $$('#bits i').forEach((e, i) => { const b = (o.k >> (7 - i)) & 1; e.textContent = b; e.className = b && o.v ? 'on' : ''; });
  $('#kv').textContent = o.v ? `${o.k} · ${(o.k / 256).toFixed(3)}` : '–';
  const hit = o.v && o.k >= 154, low = !o.v || o.k < 128, m = $('#mI'); m.style.width = (o.v ? 100 * o.k / 256 : 0) + '%'; m.className = hit ? 'h' : low ? '' : 'm';
  $('#lH').classList.toggle('on', hit); $('#lH b').textContent = +hit; $('#lL').classList.toggle('on', low); $('#lL b').textContent = +low;
  $$('#lC .dots i').forEach((e, i) => e.classList.toggle('on', i < o.cf));
  $('#lA').classList.toggle('on', !!o.alert); $('#lA b').textContent = o.alert ? 1 : 0;
  if (o.why != null) $('#why').innerHTML = o.why;
  if (o.tick) { const c = $('#clkI'); c.classList.add('on'); setTimeout(() => c.classList.remove('on'), 180); }
}
function explain(prev, st, k) {
  const hit = k >= 154, low = k < 128;
  if (st === 1) return `<b>${k} ≥ 154</b> → HIT → <span class="r">HIT1</span>. 2 more in a row = ALERT!`;
  if (st === 2) return `<b>${k} ≥ 154</b> again → <span class="r">HIT2</span>. Get out NOW!`;
  if (prev === 2 && st === 3) return `<span class="r">3rd HIT in a row → ALERT = 1</span>`;
  if ((prev === 1 || prev === 2) && st === 0) return `<span class="c">${k} &lt; 154 → chain broken → IDLE.</span> Slipped away!`;
  if (st === 0) return hit ? '' : low ? `${k} &lt; 128: STEREON hears nothing much.` : `${k}: middle band (128–153). Not a HIT.`;
  if (st === 4) return `${k} &lt; 128 → ALERT_LOW`;
  return `state ${NAMES[st]}`;
}

// ---------------- REAL DEVICE audio: the real drone recording, volume from virtual distance
const RA = { buf: null, src: null, g: null };
async function realAudio() {
  ac(); if (!AC) throw new Error('no audio');
  if (!RA.buf) { const ab = await (await fetch('/drone.wav')).arrayBuffer(); RA.buf = await new Promise((ok, no) => AC.decodeAudioData(ab, ok, no)); }
  RA.src = AC.createBufferSource(); RA.src.buffer = RA.buf; RA.src.loop = true; RA.g = AC.createGain(); RA.g.gain.value = 0; RA.src.connect(RA.g); RA.g.connect(AC.destination); RA.src.start();
}
function realAudioStop() { try { RA.src && RA.src.stop(); } catch (e) { } RA.src = null; }
const post = (u, b) => fetch(u, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(Object.assign({ id: MYID }, b)) });
const MYID = (() => { try { let x = localStorage.getItem('bs_id'); if (!x) { x = Math.random().toString(36).slice(2); localStorage.setItem('bs_id', x); } return x; } catch (e) { return Math.random().toString(36).slice(2); } })();

// ---------------- the game
let G = null;
const cv = $('#cv'), cx = cv.getContext('2d'), arena = $('#arena');
let VW = 0, VH = 0, SC = 1, OX = 0, OY = 0;
function fit() { const r = arena.getBoundingClientRect(), d = Math.min(2, devicePixelRatio || 1); VW = r.width; VH = r.height; cv.width = VW * d; cv.height = VH * d; cx.setTransform(d, 0, 0, d, 0, 0); SC = Math.min(VW, VH) / (2 * R + 3); OX = VW / 2; OY = VH / 2; }
addEventListener('resize', () => { if (G) fit(); });
const W2S = (x, y) => [OX + x * SC, OY - y * SC], S2W = (x, y) => [(x - OX) / SC, -(y - OY) / SC];
// input: drag (touch / mouse / pen) + keyboard
const IN = { drag: false, tx: 0, ty: 0, keys: new Set(), boost: false, quiet: false };
const qBtn = $('#qBtn');
qBtn.addEventListener('pointerdown', (e) => { e.preventDefault(); e.stopPropagation(); try { qBtn.setPointerCapture(e.pointerId); } catch (x) { } IN.quiet = true; });
['pointerup', 'pointercancel', 'lostpointercapture'].forEach((ev) => qBtn.addEventListener(ev, () => { IN.quiet = false; }));
arena.addEventListener('pointerdown', (e) => { e.preventDefault(); try { arena.setPointerCapture(e.pointerId); } catch (x) { } const r = arena.getBoundingClientRect(); [IN.tx, IN.ty] = S2W(e.clientX - r.left, e.clientY - r.top); IN.drag = true; });
arena.addEventListener('pointermove', (e) => { if (!IN.drag) return; const r = arena.getBoundingClientRect(); [IN.tx, IN.ty] = S2W(e.clientX - r.left, e.clientY - r.top); });
const up = () => { IN.drag = false; }; arena.addEventListener('pointerup', up); arena.addEventListener('pointercancel', up); arena.addEventListener('lostpointercapture', up);
addEventListener('keydown', (e) => { if (!G) return; const k = e.key.toLowerCase(); if (['arrowup', 'arrowdown', 'arrowleft', 'arrowright', 'w', 'a', 's', 'd', ' ', 'shift', 'q'].includes(k)) { e.preventDefault(); IN.keys.add(k); } if (k === 'escape') quit(); });
addEventListener('keyup', (e) => IN.keys.delete(e.key.toLowerCase()));
$('#gX').onclick = () => quit();

async function startGame() {
  const L = LEVELS[LV]; sfx('tap'); ac();
  if (MODE === 'real') {
    try {
      let r = await post('/api/join', { name: 'ARCADE', mode: 'arcade' }); let j = await r.json();
      if (r.status === 409) { toast('Someone else is flying (' + j.name + '). Wait a moment.'); return; }
      CAL = j.cal || CAL; await realAudio();
      r = await post('/api/start', {}); j = await r.json(); if (!r.ok) { realAudioStop(); toast(j.error || 'Could not start'); return; }
    } catch (e) { toast('Cannot reach STEREON: ' + e.message); return; }
  }
  G = { L, run: false, t: 0, x: 0, y: -R + 1.5, vx: 0, vy: 0, score: 0, got: 0, hold: 0, quiet: false, qbat: QMAX, shadow: false, gain: 0, rings: [], ringT: 0, packets: L.p.map(([r, a]) => ({ r, x: r * Math.cos(a * Math.PI / 180), y: r * Math.sin(a * Math.PI / 180), v: 150, take: false, spin: Math.random() * 6 })),
    pings: [], trail: [], frames: [], st: 0, cf: 0, alert: 0, k: 0, v: 1, nextClock: 0, spdAcc: 0, spdN: 0, chains: 0, maxSt: 0, caught: false, fall: 0, lastF: DEV ? DEV.frame : null, sendT: 0, minR: 99, seed: 1 };
  G.core = MODE === 'sim' ? SimCore(window.NetlistEngine, window.STEREON_FINAL) : null;
  $('#gBadge').className = 'badge ' + MODE; $('#gBadge').innerHTML = MODE === 'sim' ? '<span class="lg">OFFLINE SIMULATION · SIMULATED MIC</span><span class="sm">SIMULATED</span>' : '<span class="lg">REAL DEVICE · REAL MICROPHONES</span><span class="sm">REAL MIC</span>';
  $('#fsmT').textContent = MODE === 'sim' ? 'ALERT FSM · VERIFIED NETLIST (SIM)' : 'ALERT FSM · REAL STEREON';
  $('#fnote').innerHTML = MODE === 'sim' ? `Simulated input: score = loudness model (distance, building shadow −10 dB, QUIET −8 dB), not a microphone. HIT/ALERT: the verified 42-gate netlist, gate by gate.` : `Real input: STEREON's TinyML score. Your phone's volume follows the virtual distance; the phone stays on the pad.`;
  show('game'); $('#ovl').classList.remove('on'); fit();
  fsmPaint({ st: 0, cf: 0, k: 0, v: 0, alert: 0, why: 'Each clock tick (1 per second) STEREON scores what it hears.' });
  $('#tip').innerHTML = L.tip; $('#tip').style.opacity = 1;
  hud();
  // 3-2-1
  let n = 3; const c = $('#cnt');
  const tick = () => { if (!G) return; if (n > 0) { c.textContent = n; c.classList.remove('show'); void c.offsetWidth; c.classList.add('show'); sfx('tick'); n--; setTimeout(tick, 650); } else { c.textContent = 'GO!'; c.classList.remove('show'); void c.offsetWidth; c.classList.add('show'); sfx('esc'); G.run = true; G.nextClock = CLOCK_MS; if (MODE === 'sim') humStart(); setTimeout(() => { if (G) $('#tip').style.opacity = 0.0; }, 5000); } };
  tick(); last = performance.now(); const me = G; const lp = (now) => { if (G !== me) return; loop(now); requestAnimationFrame(lp); }; requestAnimationFrame(lp);
}
let last = 0;
function loop(now) {
  if (!G) return; const dt = Math.min(0.05, (now - last) / 1000); last = now;
  if (G.run) step(dt); else if (G.caught) G.fall = Math.min(1, G.fall + dt * 0.8);
  if (G) draw(now / 1000);
}
function step(dt) {
  const L = G.L;
  // movement
  let dx = 0, dy = 0; const K = IN.keys;
  if (K.has('arrowleft') || K.has('a')) dx -= 1; if (K.has('arrowright') || K.has('d')) dx += 1; if (K.has('arrowup') || K.has('w')) dy += 1; if (K.has('arrowdown') || K.has('s')) dy -= 1;
  G.quiet = (IN.quiet || K.has('shift') || K.has('q')) && G.qbat > 0;
  G.qbat = Math.max(0, Math.min(QMAX, G.qbat + (G.quiet ? -dt : dt * 0.5)));
  let wx = 0, wy = 0; const vmax = VMAX * (G.quiet ? 0.45 : K.has(' ') ? 1.35 : 1);
  if (dx || dy) { const m = Math.hypot(dx, dy); wx = dx / m * vmax; wy = dy / m * vmax; }
  else if (IN.drag) { const ex = IN.tx - G.x, ey = IN.ty - G.y, d = Math.hypot(ex, ey); const sp = Math.min(vmax, d * 3.2); if (d > 0.05) { wx = ex / d * sp; wy = ey / d * sp; } }
  const a = Math.min(1, dt * 7); G.vx += (wx - G.vx) * a; G.vy += (wy - G.vy) * a;
  const nx = G.x + G.vx * dt, ny = G.y + G.vy * dt;
  if (!hitsBuilding(nx, ny, L.B)) { G.x = nx; G.y = ny; } else if (!hitsBuilding(nx, G.y, L.B)) { G.x = nx; G.vy *= 0.3; } else if (!hitsBuilding(G.x, ny, L.B)) { G.y = ny; G.vx *= 0.3; } else { G.vx *= -0.3; G.vy *= -0.3; }
  { // steer around a building that blocks the way to the finger
    const b = L.B.find((q) => { const px = G.x + Math.sign(wx) * 0.7, py = G.y + Math.sign(wy) * 0.7; return px > q[0] - 0.4 && px < q[0] + q[2] + 0.4 && py > q[1] - 0.4 && py < q[1] + q[3] + 0.4; });
    if (b && (IN.drag || dx || dy)) { const vert = Math.abs(wy) >= Math.abs(wx); if (vert) { const left = b[0] - 0.6, right = b[0] + b[2] + 0.6; G.vx = (Math.abs(G.x - left) < Math.abs(G.x - right) ? -1 : 1) * VMAX * 0.7; } else { const lo = b[1] - 0.6, hi = b[1] + b[3] + 0.6; G.vy = (Math.abs(G.y - lo) < Math.abs(G.y - hi) ? -1 : 1) * VMAX * 0.7; } }
  }
  const rr = Math.hypot(G.x, G.y); if (rr > R) { G.x *= R / rr; G.y *= R / rr; }
  if (rr < 1.4) { G.x *= 1.4 / rr; G.y *= 1.4 / rr; }   // can't sit on the node itself
  const spd = Math.min(1, Math.hypot(G.vx, G.vy) / VMAX), r = Math.max(1.4, Math.hypot(G.x, G.y)); G.minR = Math.min(G.minR, r);
  G.spdAcc += spd * dt; G.spdN += dt;
  if (Math.random() < 0.5) G.trail.push({ x: G.x, y: G.y, a: 1 }); G.trail.forEach((p) => p.a -= dt * 1.8); G.trail = G.trail.filter((p) => p.a > 0);
  // packets
  for (const p of G.packets) if (!p.take && Math.hypot(p.x - G.x, p.y - G.y) < 1.7) { p.take = true; G.got++; G.score += p.v; sfx('pick'); callout('BONUS +' + p.v, '#ff5d9e'); }
  // loudness (same law in both modes) and the upload zone
  G.shadow = L.B.some((b) => segRect(G.x, G.y, 0, 0, b));
  const gain = CAL.gain * volGain(r, spd, G.shadow, G.quiet); G.gain = gain;
  const inZ = r < ZONE; if (inZ && !G.inZ) sfx('tick'); G.inZ = inZ;
  if (inZ) { G.hold += dt; G.score += 100 * dt; }
  G.ringT -= dt; if (G.ringT <= 0) { G.ringT = 0.35; G.rings.push({ x: G.x, y: G.y, g: gain, a: 1 }); }
  G.rings.forEach((q) => q.a -= dt * 1.4); G.rings = G.rings.filter((q) => q.a > 0);
  if (MODE === 'sim') humSet(G.quiet ? spd * 0.4 : spd, Math.min(1, 6 / r) * (G.quiet ? 0.3 : 1)); else if (RA.g && !SV.mute) RA.g.gain.setTargetAtTime(gain, AC.currentTime, 0.05);
  // clock
  G.t += dt;
  G.gainAcc = (G.gainAcc || 0) + gain; G.gainN = (G.gainN || 0) + 1;
  if (MODE === 'sim') { G.nextClock -= dt * 1000; if (G.nextClock <= 0) { G.nextClock += CLOCK_MS; simClock(r); } }
  else { G.sendT -= dt; if (G.sendT <= 0) { G.sendT = 0.2; realSend(r, gain); } }
  // end conditions
  if (G.hold >= L.need) return end('won');
  if (G.t >= L.T) return end('timeout');
  hud();
}
function simClock(r) {
  const spd = G.spdN ? G.spdAcc / G.spdN : 0; G.spdAcc = 0; G.spdN = 0;
  G.seed = (G.seed * 9301 + 49297) % 233280; const jit = (G.seed / 233280 - 0.5) * 0.04;
  const s = simScore(G.gainAcc / Math.max(1, G.gainN), jit), k = Math.min(255, Math.round(s * 256)); G.gainAcc = 0; G.gainN = 0;
  const prev = G.st, q = G.core.clock(1, k), st = OF[q.st];
  onFrame(prev, st, q.cf, k, 1, q.alert);
}
async function realSend(r, gain) {
  if (G.busy) return; G.busy = true;
  try {
    const res = await post('/api/pos', { r, x: G.x, y: G.y, hdg: 0, gain, quiet: G.quiet, shadow: G.shadow, inZone: r < ZONE });
    const j = await res.json(); DEV = j.device;
    if (DEV && DEV.live && DEV.frame !== G.lastF) {
      G.lastF = DEV.frame; const syn = DEV.chip && DEV.chip.synced;
      onFrame(G.st, syn ? DEV.chip.state : G.st, syn ? DEV.chip.confirm : 0, DEV.k, DEV.available ? 1 : 0, DEV.alert ? 1 : 0, !syn);
    }
  } catch (e) { }
  G.busy = false;
}
function onFrame(prev, st, cf, k, v, alert, nosync) {
  if (!G || !G.run) return;
  G.st = st; G.cf = cf; G.k = k; G.v = v; G.alert = alert; G.maxSt = Math.max(G.maxSt, st);
  G.frames.push({ k, v, st, alert }); G.pings.push({ t0: performance.now() / 1000, hit: v && k >= 154 });
  if ((prev === 1 || prev === 2) && st === 0) { G.chains++; G.score += 100; sfx('esc'); callout('SLIPPED AWAY +100', '#7fd6e8'); }
  else if (st === 1 || st === 2) { sfx('hit'); callout(st === 1 ? 'HIT 1' : 'HIT 2 !!', st === 1 ? '#f2c14e' : '#ff4b3e'); }
  else sfx('ping');
  fsmPaint({ st, cf, k, v, alert, why: nosync ? 'syncing with STEREON…' : explain(prev, st, k), tick: true });
  if (alert) end('caught');
}
function callout(t, c) { const e = $('#call'); e.textContent = t; e.style.color = c; e.classList.remove('show'); void e.offsetWidth; e.classList.add('show'); }
function hud() { const L = G.L; $('#hP').textContent = `${Math.min(L.need, G.hold).toFixed(1)}/${L.need}s`; $('#hS').textContent = Math.round(G.score);
  const qb = $('#qBtn'); if (qb) { qb.classList.toggle('on', G.quiet); qb.style.setProperty('--q', (G.qbat / QMAX * 100) + '%'); qb.classList.toggle('empty', G.qbat <= 0.05); }
  $('#shd').style.opacity = G.shadow ? 1 : 0; const left = Math.max(0, L.T - G.t); $('#hT').textContent = left.toFixed(0); $('#hT').classList.toggle('lo', left < 10); }
function quit() { if (!G) return; if (G.run && MODE === 'real') post('/api/pos', { event: 'abort' }).catch(() => { }); cleanup(); show('menu'); drawMenu(); }
function cleanup() { IN.quiet = false; if (G) G.run = false; humStop(); realAudioStop(); G = null; IN.keys.clear(); IN.drag = false; }

// ---------------- drawing
function draw(t) {
  const c = cx; c.clearRect(0, 0, VW, VH);
  // floor
  const bg = c.createRadialGradient(OX, OY, 10, OX, OY, R * SC * 1.2); bg.addColorStop(0, '#0d1a1f'); bg.addColorStop(1, '#05080a'); c.fillStyle = bg; c.fillRect(0, 0, VW, VH);
  c.strokeStyle = 'rgba(127,214,232,.06)'; c.lineWidth = 1;
  for (let r = 3; r <= R; r += 3) { c.beginPath(); c.arc(OX, OY, r * SC, 0, 7); c.stroke(); }
  for (let a = 0; a < 12; a++) { const an = a * Math.PI / 6; c.beginPath(); c.moveTo(OX, OY); c.lineTo(OX + Math.cos(an) * R * SC, OY + Math.sin(an) * R * SC); c.stroke(); }
  // Lina's city: buildings (acoustic shadow -10 dB)
  for (const [bx, by, w, hh] of G.L.B) {
    const [x0, y0] = W2S(bx, by + hh), W = w * SC, H = hh * SC, d = Math.max(4, SC * 0.35);
    c.fillStyle = 'rgba(0,0,0,.45)'; c.fillRect(x0 + d, y0 + d, W, H);
    c.fillStyle = '#16232a'; c.fillRect(x0, y0, W, H); c.strokeStyle = '#2f4752'; c.lineWidth = 2; c.strokeRect(x0, y0, W, H);
    c.fillStyle = 'rgba(127,214,232,.18)'; for (let i = 1; i < W / 9; i++) for (let j = 1; j < H / 9; j++) if ((i * 7 + j * 3) % 5 < 2) c.fillRect(x0 + i * 9 - 2, y0 + j * 9 - 2, 3, 3);
  }
  // the upload zone (Lina's red zone) with progress ring
  const zr = ZONE * SC, prog = Math.min(1, G.hold / G.L.need);
  const zg = c.createRadialGradient(OX, OY, 0, OX, OY, zr); zg.addColorStop(0, 'rgba(255,75,62,.05)'); zg.addColorStop(1, 'rgba(255,75,62,.22)');
  c.fillStyle = zg; c.beginPath(); c.arc(OX, OY, zr, 0, 7); c.fill();
  c.strokeStyle = 'rgba(255,75,62,.9)'; c.lineWidth = 2; c.setLineDash([8, 6]); c.beginPath(); c.arc(OX, OY, zr, 0, 7); c.stroke(); c.setLineDash([]);
  c.strokeStyle = '#b6f36a'; c.lineWidth = Math.max(5, SC * 0.35); c.shadowColor = '#b6f36a'; c.shadowBlur = 14; c.beginPath(); c.arc(OX, OY, zr + Math.max(6, SC * 0.4), -Math.PI / 2, -Math.PI / 2 + prog * Math.PI * 2); c.stroke(); c.shadowBlur = 0;
  c.fillStyle = 'rgba(255,75,62,.9)'; c.font = `700 ${Math.max(11, SC * 0.8)}px IBM Plex Mono, monospace`; c.textAlign = 'center';
  c.fillText(`UPLOAD ZONE · ${Math.round(prog * 100)}%`, OX, OY - zr - Math.max(14, SC * 0.9));
  // noise rings around the drone (size = loudness)
  for (const q of G.rings) { const [qx, qy] = W2S(q.x, q.y); c.strokeStyle = `rgba(${G.quiet ? '127,214,232' : '242,193,78'},${q.a * 0.5})`; c.lineWidth = 2; c.beginPath(); c.arc(qx, qy, (1 - q.a) * SC * 5 * Math.sqrt(q.g) + 4, 0, 7); c.stroke(); }
  // pings
  G.pings = G.pings.filter((p) => t - p.t0 < 1.1);
  for (const p of G.pings) { const f = Math.max(0, (t - p.t0) / 1.1); c.beginPath(); c.arc(OX, OY, f * R * SC, 0, 7); c.strokeStyle = p.hit ? `rgba(255,75,62,${1 - f})` : `rgba(127,214,232,${0.7 * (1 - f)})`; c.lineWidth = p.hit ? 4 : 2; c.stroke(); }
  // STEREON node
  const al = G.alert, nc = al ? '#ff4b3e' : G.st ? '#f2c14e' : '#7fd6e8';
  c.save(); c.translate(OX, OY); c.shadowColor = nc; c.shadowBlur = al ? 40 : 18;
  c.fillStyle = '#0f1a1f'; c.strokeStyle = nc; c.lineWidth = 3; const s0 = Math.max(18, SC * 1.3);
  c.beginPath(); for (let i = 0; i < 6; i++) { const an = i * Math.PI / 3 + Math.PI / 6; c.lineTo(Math.cos(an) * s0, Math.sin(an) * s0); } c.closePath(); c.fill(); c.stroke();
  c.shadowBlur = 0; c.fillStyle = nc; for (const sx of [-1, 1]) { c.beginPath(); c.arc(sx * s0 * 0.45, 0, s0 * 0.16, 0, 7); c.fill(); }
  c.restore();
  c.fillStyle = nc; c.font = `700 ${Math.max(11, SC * 0.85)}px Rajdhani, sans-serif`; c.fillText('STEREON', OX, OY + Math.max(18, SC * 1.3) + 16);
  // packets
  for (const p of G.packets) {
    if (p.take) continue; const [px, py] = W2S(p.x, p.y); const ps = Math.max(9, SC * 0.85); p.spin += 0.02;
    const col = p.v >= 300 ? '#ff5d9e' : p.v >= 150 ? '#b6f36a' : '#7fd6e8';
    c.save(); c.translate(px, py); c.rotate(p.spin); c.shadowColor = col; c.shadowBlur = 16; c.strokeStyle = col; c.lineWidth = 3; c.fillStyle = 'rgba(0,0,0,.4)';
    c.beginPath(); for (let i = 0; i < 6; i++) { const an = i * Math.PI / 3; c.lineTo(Math.cos(an) * ps, Math.sin(an) * ps); } c.closePath(); c.fill(); c.stroke(); c.restore();
    c.fillStyle = col; c.font = `700 ${Math.max(10, SC * 0.7)}px IBM Plex Mono, monospace`; c.fillText(p.v, px, py + ps + 14);
  }
  // trail
  for (const p of G.trail) { const [px, py] = W2S(p.x, p.y); c.fillStyle = `rgba(127,214,232,${p.a * 0.35})`; c.beginPath(); c.arc(px, py, Math.max(0.5, 3 * p.a + 1), 0, 7); c.fill(); }
  // drag line
  if (IN.drag && G.run) { const [ax, ay] = W2S(G.x, G.y), [bx, by] = W2S(IN.tx, IN.ty); c.strokeStyle = 'rgba(255,255,255,.18)'; c.setLineDash([4, 6]); c.lineWidth = 2; c.beginPath(); c.moveTo(ax, ay); c.lineTo(bx, by); c.stroke(); c.setLineDash([]); c.strokeStyle = 'rgba(255,255,255,.35)'; c.beginPath(); c.arc(bx, by, 10, 0, 7); c.stroke(); }
  // drone
  const [dx, dy] = W2S(G.x, G.y); const ds = Math.max(14, SC * 1.15) * (1 - G.fall * 0.6), led = al ? '#ff4b3e' : G.st >= 1 ? '#f2c14e' : '#b6f36a';
  c.save(); c.translate(dx, dy + G.fall * 20); c.rotate(Math.atan2(-G.vy, G.vx) * 0.15 + G.fall * 6);
  c.fillStyle = 'rgba(0,0,0,.35)'; c.beginPath(); c.ellipse(6, 10, ds * 1.3, ds * 0.9, 0, 0, 7); c.fill();
  c.strokeStyle = '#c8d6d8'; c.lineWidth = Math.max(3, ds * 0.18);
  for (const [ax, ay] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) { c.beginPath(); c.moveTo(0, 0); c.lineTo(ax * ds, ay * ds); c.stroke(); }
  for (const [ax, ay] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) {
    c.fillStyle = 'rgba(200,220,230,.12)'; c.beginPath(); c.arc(ax * ds, ay * ds, ds * 0.62, 0, 7); c.fill();
    const sp = t * (30 - G.fall * 28) * (ax * ay); c.strokeStyle = 'rgba(230,245,250,.55)'; c.lineWidth = 2; c.beginPath(); c.arc(ax * ds, ay * ds, ds * 0.55, sp, sp + 1.2); c.stroke(); c.beginPath(); c.arc(ax * ds, ay * ds, ds * 0.55, sp + 3.14, sp + 4.34); c.stroke();
  }
  c.fillStyle = '#1b262b'; c.strokeStyle = led; c.lineWidth = 2.5; c.shadowColor = led; c.shadowBlur = 14; c.beginPath(); c.arc(0, 0, ds * 0.42, 0, 7); c.fill(); c.stroke(); c.restore();
  if (G.caught) { c.fillStyle = `rgba(255,75,62,${0.9})`; c.font = `700 ${Math.max(12, SC * 0.9)}px IBM Plex Mono, monospace`; c.fillText('MOTORS 45% < HOVER 68% · FORCED LANDING (SIM)', dx, dy - ds * 2); }
}

// ---------------- end of round + debrief
function end(why) {
  if (!G || !G.run) return; G.run = false; humStop();
  if (RA.g) RA.g.gain.setTargetAtTime(0, AC.currentTime, 0.05);
  const L = G.L;
  if (MODE === 'real' && why !== 'caught') post('/api/pos', { event: why === 'won' ? 'won' : 'timeout', why: why === 'won' ? 'ALL PACKETS' : 'BATTERY EMPTY' }).catch(() => { });
  if (why === 'caught') { G.caught = true; sfx('alarm'); document.body.appendChild(h('<div class="flash"></div>')); setTimeout(() => $$('.flash').forEach((e) => e.remove()), 700); }
  else if (why === 'won') { const bonus = Math.round(Math.max(0, L.T - G.t)) * 20; G.timeBonus = bonus; G.score += bonus; sfx('win'); }
  else sfx('hit');
  setTimeout(() => result(why), why === 'caught' ? 1600 : 500);
}
function result(why) {
  if (!G) return; realAudioStop();
  const L = G.L, key = MODE + LV, won = why === 'won';
  const stars = won ? 1 + (L.T - G.t >= 0.25 * L.T ? 1 : 0) + (L.T - G.t >= 0.5 * L.T ? 1 : 0) : 0; G.score = Math.round(G.score);
  if (won) { SV.stars[key] = Math.max(SV.stars[key] || 0, stars); }
  SV.best[key] = Math.max(SV.best[key] || 0, G.score); save();
  const F = G.frames.slice(-8);
  const tl = F.map((f) => `<div class="fr"><div class="k ${f.v && f.k >= 154 ? 'h' : f.v && f.k >= 128 ? 'm' : 'l'}">${f.k}</div><div class="s ${f.alert ? 'a' : ''}">${['IDLE', 'H1', 'H2', 'ALRT', 'A_LO'][f.st]}</div></div>`).join('');
  const gov = why === 'caught' ? '<p style="color:var(--amb);font-size:.9em">SIMULATED: ALERT engages the pwm_governor; the virtual motors are capped at 115/256 (45 %), below the 175/256 (68 %) needed to hover (from Lina\'s FC model), so the drone is forced down. No real drone is controlled.</p>' : '';
  const lesson = why === 'caught' ? `Three score bytes <b>≥ 154 in a row</b> walked the state register <b>000 → 001 → 011 → 010</b>: <span class="r">ALERT = 1</span>. One tick below 154 would have reset it.`
    : G.chains ? `You broke the chain <b>${G.chains}×</b>: each time a tick fell below 154, the counter reset to IDLE. STEREON only alerts on <b>3 consecutive HITs</b>.${won && stars < 3 ? ' Faster runs earn more stars.' : ''}`
      : `STEREON never saw 3 HITs in a row, so ALERT stayed 0.`;
  const C = won ? '#b6f36a' : why === 'caught' ? '#ff4b3e' : '#f2c14e';
  const o = $('#ovl'); const last = LV + 1 >= LEVELS.length;
  o.innerHTML = `<div class="card" style="--c:${C}"><h2>${won ? 'MISSION COMPLETE' : why === 'caught' ? 'CAUGHT!' : 'BATTERY EMPTY'}</h2>
    <div class="sub">${won ? 'UPLOAD COMPLETE · STEREON NEVER CONFIRMED YOU' : why === 'caught' ? (MODE === 'real' ? 'THE REAL STEREON RAISED ITS ALERT' : 'THE VERIFIED FSM RAISED ALERT') : 'OUT OF TIME'}</div>
    ${won ? `<div class="stars">${[1, 2, 3].map((k) => `<span class="${k <= stars ? 'on' : ''}" style="animation-delay:${0.2 + k * 0.22}s">★</span>`).join('')}</div>` : ''}
    <div class="score">${G.score}</div>
    <div class="rows"><span>upload</span><b>${Math.min(L.need, G.hold).toFixed(1)} / ${L.need} s</b><span>bonus packets</span><b>${G.got}/${G.packets.length}</b><span>chains broken</span><b>${G.chains} × 100</b>${G.timeBonus ? `<span>time bonus</span><b>${G.timeBonus}</b>` : ''}<span>closest to STEREON</span><b>${G.minR.toFixed(1)} m</b></div>
    <div class="trace"><h5>LAST CLOCK TICKS · SCORE BYTE → STATE</h5><div class="tl">${tl || '<span style="color:var(--mut)">no ticks yet</span>'}</div><p>${lesson}</p>${gov}</div>
    <div class="sim-note">${MODE === 'sim' ? 'Offline simulation: scores came from a labelled loudness model (same volume law as the real mode), not a microphone. HIT / ALERT came from the verified 42-gate netlist. Arcade physics are simplified.' : 'Real device: scores came from STEREON\'s microphones and TinyML model. The drone and its motors were virtual.'}</div>
    <div class="acts"><button class="btn ghost" id="rMenu">LEVELS</button><button class="btn" id="rRe">RETRY</button><button class="btn fill" id="rNx">${won && !last ? 'NEXT ▶' : 'FLY AGAIN'}</button></div></div>`;
  o.classList.add('on'); if (won) for (let k = 1; k <= stars; k++) setTimeout(() => sfx('star'), 300 + k * 220);
  $('#rMenu').onclick = () => { o.classList.remove('on'); cleanup(); show('menu'); drawMenu(); };
  $('#rRe').onclick = () => { o.classList.remove('on'); cleanup(); startGame(); };
  $('#rNx').onclick = () => { o.classList.remove('on'); cleanup(); if (won && !last) LV++; drawMenu(); startGame(); };
  if (Q.has('expo')) { const b = h('<button class="btn ghost" style="width:100%;margin-top:10px">◀ BACK TO STEREON</button>'); b.onclick = () => { location.href = Q.has('pro') ? 'index.html?pro' : 'index.html'; }; o.querySelector('.card').appendChild(b); }
}
document.addEventListener('visibilitychange', () => { if (document.hidden && G && G.run) { if (MODE === 'real') post('/api/pos', { event: 'abort' }).catch(() => { }); quit(); } });
drawMenu(); show('menu');
if (Q.has('autostart')) (async () => {
  if (MODE === 'real') { for (let i = 0; i < 30 && !PROBED; i++) await new Promise((r) => setTimeout(r, 100)); if (!PROBED || !PROBED.real) { MODE = 'sim'; drawMenu(); toast('Real STEREON busy or offline: playing the offline simulation'); } }
  setTimeout(() => startGame(), 300);
})();
