'use strict';
/* WORLD 4: CHIP DOCTOR - simulated cosmic-ray upsets on the verified Gray / parity / TMR netlists */
class Chip {
  constructor(kind) {
    this.kind = kind; this.NL = new window.NetlistEngine.Netlist(D[kind === 'gray' ? 'final' : kind]); this.reset();
    this.ffs = this.NL.ffs.map((f) => ({ q: f.q, name: this.NL.name[f.q] }));
    const ord = (n) => { const m = n.match(/^(state|sa|sb|sc|confirm|p)(?:\[(\d)\])?$/); const g = { sa: 0, sb: 1, sc: 2, state: 0, p: 3, confirm: 4 }[m[1]]; return g * 10 + (2 - (+m[2] || 0)); };
    this.ffs.sort((a, b) => ord(a.name) - ord(b.name));
  }
  reset() { this.M = this.NL.machine([], {}); this.M.clock({ rst: 1, frame: 0 }); this.M.clock({ rst: 0, frame: 0 }); this.M.eval({ frame: 0, valid: 1, score: 0 }); }
  clock(k) { const M = this.M; M.eval({ frame: 1, valid: 1, score: k }); M.clock({ frame: 1, valid: 1, score: k }); M.clock({ frame: 0, valid: 1, score: k }); M.eval({ frame: 0, valid: 1, score: k }); return this.out(); }
  flip(q) { this.M.q[q][0] ^= 1; this.M.eval({ frame: 0, valid: 1, score: 0 }); return this.out(); }
  out() { const M = this.M, P = this.NL.ports; return { st: M.word('state'), alert: M.word('alert'), error: P.error ? M.word('error') : 0 }; }
  bit(q) { return this.M.bit(q); }
  label(n) { const m = n.match(/^s([abc])\[(\d)\]$/); if (m) return 'S' + m[2] + m[1]; return n.replace('state', 'S').replace('confirm', 'CNT').replace(/\[(\d)\]/, '$1').toUpperCase(); }
}
const PROT = () => D.protect;
const COSTS = { gray: ['GRAY', 'no protection'], gray_parity: ['PARITY', 'detects'], gray_tmr: ['TMR', 'corrects'] };
function costLine(key) { const p = PROT()[key]; return `<b>${p.gates}</b> gates · <b>${p.flip_flops}</b> FF · depth <b>${p.depth}</b>`; }
function ray(el) {
  const r = el.getBoundingClientRect(), cx = r.left + r.width / 2, cy = r.top + r.height / 2;
  const d = h('<div class="ray"></div>'); d.style.left = (cx - 4) + 'px'; d.style.top = '0px'; d.style.height = cy + 'px'; document.body.appendChild(d);
  setTimeout(() => { const m = h('<div class="impact"></div>'); m.style.left = cx + 'px'; m.style.top = cy + 'px'; document.body.appendChild(m); const f = h('<div class="flashscreen"></div>'); document.body.appendChild(f); setTimeout(() => { m.remove(); f.remove(); }, 550); }, 260);
  setTimeout(() => d.remove(), 400); sfx('zap');
}
function fxCard(card, kind, text) {
  card.classList.remove('glitch', 'warned', 'shield'); $$('.stamp', card).forEach((x) => x.remove()); void card.offsetWidth;
  if (kind) card.classList.add({ bad: 'glitch', det: 'warned', cor: 'shield' }[kind]);
  if (text) card.appendChild(h(`<div class="stamp ${kind}">${text}</div>`));
}
function clearFx(card) { card.classList.remove('glitch', 'warned', 'shield'); $$('.stamp', card).forEach((x) => x.remove()); }

const DOC = [
  { id: 'find', name: 'FIND THE FLIP', sub: 'A cosmic ray flipped one flip-flop. Compare what the chip SHOULD hold with what it DOES hold, and tap the guilty bit.', start: docFind },
  { id: 'fool', name: 'TRY TO FOOL THEM', sub: 'Zap flip-flops on three versions of the chip. Can you make any of them raise a FALSE ALARM without noticing?', start: docFool },
  { id: 'drone', name: 'DRONE OVERHEAD', sub: 'All three simulated chips are alerting on drone frames. A cosmic ray is coming. Bet on the chip that keeps the alarm ON.', start: docDrone },
];
function docFind(api) {
  api.goal('FIND THE FLIP', 'Expected vs actual: the bit that differs is the one that flipped. (That is an XOR!)', '<small>ROUND</small>1 / 3', ['real']);
  const st = api.stage; let round = 0, miss = 0, timers = [];
  const CASES = [['qqq', 'state[1]', 'Quiet sky. The chip should be IDLE.'], ['ddd', 'state[1]', 'A drone is overhead. The chip should be in ALERT.'], ['dd', 'state[0]', 'Two drone frames. The chip should be in HIT2.'], ['dddq', 'state[2]', 'Alert, then one quiet frame. Should be ALERT_LOW.'], ['d', 'state[0]', 'One drone frame. Should be HIT1.']]
    .sort(() => Math.random() - 0.5).slice(0, 3);
  st.innerHTML = `<div class="cd"><div class="chips3" style="grid-template-columns:1fr 1fr">
    <div class="chipc"><h3>SHOULD BE <small>no upset</small></h3><div class="ffrow" id="fE"></div><div class="verd" id="fEs"></div></div>
    <div class="chipc" style="border-color:var(--amb)"><h3>ACTUALLY IS <small>after the cosmic ray</small></h3><div class="ffrow" id="fA"></div><div class="verd" id="fAs"></div></div></div>
    <div class="msg" id="fM"></div></div>`;
  function play() {
    const [seq, ffn, story] = CASES[round]; api.meta(`<small>ROUND</small>${round + 1} / 3`);
    const good = new Chip('gray'), bad = new Chip('gray'); for (const c of seq) { good.clock(FRAMES[c].k); bad.clock(FRAMES[c].k); }
    const row = (c, id, cand) => { $('#' + id, st).innerHTML = c.ffs.map((f) => `<div class="ffz ${cand ? 'cand' : ''}" data-q="${f.q}" data-n="${f.name}"><span>${c.label(f.name)}</span><b>${c.bit(f.q)}</b></div>`).join(''); };
    row(good, 'fE', false); row(bad, 'fA', false); clearFx($('#fA', st).closest('.chipc'));
    const name = (c) => { const o = c.out(); const s = ST_OF_CODE[o.st]; return `${s == null ? 'ILLEGAL' : NAMES[s]} ${(o.st >>> 0).toString(2).padStart(3, '0')} · ALERT ${o.alert}`; };
    $('#fEs', st).textContent = name(good); $('#fAs', st).textContent = name(bad); $('#fAs', st).className = 'verd';
    $('#fM', st).innerHTML = story + ' <span class="w">Incoming…</span>';
    timers.push(setTimeout(() => {
      const f = bad.ffs.find((x) => x.name === ffn); const el = $(`#fA [data-n="${ffn}"]`, st); ray(el);
      bad.flip(f.q); row(bad, 'fA', true); const o = bad.out();
      $('#fAs', st).textContent = name(bad); $('#fAs', st).className = 'verd ' + (o.alert !== good.out().alert ? 'bad' : 'det');
      fxCard($('#fA', st).closest('.chipc'), 'bad', o.alert !== good.out().alert ? 'WRONG ALERT' : 'WRONG STATE');
      $('#fM', st).innerHTML = `${o.alert !== good.out().alert ? '<span class="x">The ALERT output is now wrong!</span>' : '<span class="w">The state is now wrong.</span>'} Which flip-flop flipped? Tap it.`;
      $$('#fA .ffz', st).forEach((z) => z.addEventListener('pointerdown', (e) => {
        e.preventDefault(); if (!z.classList.contains('cand')) return;
        if (z.dataset.n === ffn) {
          sfx('ok'); z.classList.add('zap'); $$('#fA .ffz', st).forEach((x) => x.classList.remove('cand')); fxCard($('#fA', st).closest('.chipc'), 'cor', 'FOUND IT');
          $('#fM', st).innerHTML = `<b>Found it: ${bad.label(ffn)}.</b> One bit turned ${$('#fEs', st).textContent.split(' ·')[0]} into ${$('#fAs', st).textContent.split(' ·')[0]}. The 42-gate chip has <b>no way to notice</b>.`;
          round++; timers.push(setTimeout(() => round < 3 ? play() : finish(), 2300));
        } else { miss++; sfx('bad'); shake(z); popAt(z, 'no', true); }
      }));
    }, 1200));
  }
  function finish() {
    if (!miss) ach('detective');
    api.win({ stars: miss === 0 ? 3 : miss <= 2 ? 2 : 1, pts: 360 - miss * 40, note: `${miss} wrong guess${miss === 1 ? '' : 'es'}`,
      lesson: `In Gray code, neighbouring states differ by one bit, so <b>one upset can move the chip to a real, legal state</b>, even ALERT. Our exhaustive analysis: <b>${PROT().gray.seu.silent_wrong_alert} of ${PROT().gray.seu.silent_wrong_alert} state-bit upsets</b> silently change the alert output. Next: can extra logic catch it?` });
  }
  play();
  return () => timers.forEach(clearTimeout);
}
function docFool(api) {
  api.goal('TRY TO FOOL THEM', 'Quiet sky. Zap any flip-flop. A FALSE ALARM with no error flag = you fooled the chip.', '', ['real']);
  const st = api.stage; const K = ['gray', 'parity', 'tmr'], KEY = { gray: 'gray', parity: 'gray_parity', tmr: 'gray_tmr' };
  let zaps = 0, fooledGray = false, timers = [], busy = {};
  const tried = { gray: new Set(), parity: new Set(), tmr: new Set() }, fooled = { gray: 0, parity: 0, tmr: 0 };
  st.innerHTML = `<div class="cd"><div class="chips3">${K.map((k) => `<div class="chipc" id="c_${k}"><h3>${COSTS[KEY[k]][0]}<small>${COSTS[KEY[k]][1]}</small></h3><div class="cost">${costLine(KEY[k])}</div>
    <div class="ffrow" data-ffs></div><div class="outs"><div class="a"><span>ALERT</span><b>0</b></div><div class="e"><span>${k === 'gray' ? 'ERROR (none)' : 'ERROR'}</span><b>${k === 'gray' ? '–' : 0}</b></div></div>
    <div class="wv" data-wv>${'<i></i>'.repeat(10)}</div><div class="verd" data-v>TAP A FLIP-FLOP TO ZAP IT</div><div class="cost" data-t>fooled 0 times · ${0} zaps</div></div>`).join('')}</div>
    <div class="msg" id="zM">Each chip sees the same quiet sky (score 0.301). Zap a flip-flop and watch the next frames.</div></div>`;
  const chips = {}; K.forEach((k) => { chips[k] = new Chip(k); for (let i = 0; i < 3; i++) chips[k].clock(77); draw(k); });
  function draw(k, wv) {
    const c = chips[k], el = $('#c_' + k, st), o = c.out();
    $('[data-ffs]', el).innerHTML = c.ffs.map((f) => `<div class="ffz cand ${tried[k].has(f.name) ? 'cor' : ''}" data-q="${f.q}" data-n="${f.name}"><span>${c.label(f.name)}</span><b>${c.bit(f.q)}</b></div>`).join('');
    $('.a', el).classList.toggle('on', !!o.alert); $('.a b', el).textContent = o.alert;
    if (k !== 'gray') { $('.e', el).classList.toggle('on', !!o.error); $('.e b', el).textContent = o.error; }
    $$('[data-ffs] .ffz', el).forEach((z) => z.addEventListener('pointerdown', (e) => { e.preventDefault(); zap(k, z); }));
  }
  function zap(k, z) {
    if (busy[k]) return; busy[k] = true; zaps++;
    const c = chips[k], el = $('#c_' + k, st), nm = z.dataset.n; tried[k].add(nm);
    ray(z); z.classList.add('zap');
    const ref = new Chip(k); for (let i = 0; i < 3; i++) ref.clock(77);
    c.flip(+z.dataset.q); z.querySelector('b').textContent = c.bit(+z.dataset.q);
    const hist = [c.out()]; const wv = $$('[data-wv] i', el); wv.forEach((i) => i.className = '');
    let anyA = hist[0].alert, anyE = hist[0].error, diff = hist[0].st !== ref.out().st;
    wv[0].className = 'z ' + (hist[0].alert ? 'a' : hist[0].error ? 'e' : '');
    const o0 = hist[0]; $('.a', el).classList.toggle('on', !!o0.alert); $('.a b', el).textContent = o0.alert; if (k !== 'gray') { $('.e', el).classList.toggle('on', !!o0.error); $('.e b', el).textContent = o0.error; }
    $('[data-v]', el).className = 'verd'; $('[data-v]', el).textContent = 'running…';
    let i = 1;
    const step = () => {
      if (i >= 10) return verdict();
      const o = c.clock(77), r = ref.clock(77); anyA |= o.alert; anyE |= o.error; diff = diff || o.st !== r.st;
      wv[i].className = o.alert ? 'a' : o.error ? 'e' : ''; $('.a', el).classList.toggle('on', !!o.alert); $('.a b', el).textContent = o.alert;
      if (k !== 'gray') { $('.e', el).classList.toggle('on', !!o.error); $('.e b', el).textContent = o.error; }
      $$('[data-ffs] .ffz', el).forEach((zz) => { const nb = String(c.bit(+zz.dataset.q)); const b = zz.querySelector('b'); if (b.textContent !== nb) { b.textContent = nb; if (k === 'tmr') { zz.classList.remove('zap'); zz.classList.add('fix'); } } });
      if (o.alert && i === 1) sfx('alarm'); i++; timers.push(setTimeout(step, 200));
    };
    const verdict = () => {
      const v = $('[data-v]', el); let txt, cls;
      if (anyA && !anyE) { txt = '✘ FOOLED: SILENT FALSE ALARM'; cls = 'bad'; fooled[k]++; if (k === 'gray') fooledGray = true; sfx('alarm'); }
      else if (anyE && k === 'tmr') { txt = '✔ CORRECTED: OUT-VOTED'; cls = 'cor'; sfx('ok'); }
      else if (anyE) { txt = '⚠ DETECTED: ERROR FLAG, SAFE RESET'; cls = 'det'; sfx('ok'); }
      else if (diff) { txt = '✘ SILENT GLITCH (state wrong)'; cls = 'bad'; sfx('bad'); }
      else { txt = 'MASKED: NO EFFECT'; cls = ''; sfx('tap'); }
      v.textContent = txt; v.className = 'verd ' + cls;
      fxCard(el, cls || null, { bad: anyA && !anyE ? 'FOOLED!' : 'GLITCH', det: 'DETECTED', cor: 'CORRECTED' }[cls] || '');
      $('[data-t]', el).textContent = `fooled ${fooled[k]} time${fooled[k] === 1 ? '' : 's'} · ${tried[k].size} / ${c.ffs.length} bits tried`;
      timers.push(setTimeout(() => { c.reset(); for (let j = 0; j < 3; j++) c.clock(77); busy[k] = false; clearFx(el); draw(k); progress(); }, 1700));
    };
    timers.push(setTimeout(step, 300));
  }
  function progress() {
    const pDone = chips.parity.ffs.filter((f) => /state|^p$/.test(f.name)).every((f) => tried.parity.has(f.name));
    if (pDone && !fooled.parity) ach('unfoolable');
    const need = fooledGray && tried.parity.size >= 3 && tried.tmr.size >= 3;
    $('#zM', st).innerHTML = `Goal: fool GRAY ${fooledGray ? '✔' : '·'} · try 3+ bits on PARITY ${tried.parity.size >= 3 ? '✔' : tried.parity.size + '/3'} · try 3+ bits on TMR ${tried.tmr.size >= 3 ? '✔' : tried.tmr.size + '/3'}`;
    if (need && !progress.done) {
      progress.done = true; const P = PROT();
      timers.push(setTimeout(() => api.win({ stars: zaps <= 9 ? 3 : zaps <= 14 ? 2 : 1, pts: 300 + Math.max(0, 20 * (15 - zaps)), note: `${zaps} zaps`,
        lesson: `Exhaustive analysis (every reachable state × every flip-flop × 256 input sequences): <b>Gray</b> ${P.gray.seu.silent_wrong_alert}/${P.gray.seu.silent_wrong_alert} state-bit upsets give a silent wrong alert. <b>Parity</b> ${P.gray_parity.seu.silent_wrong_alert} silent, ${P.gray_parity.seu.detected} detected (it adds 1 XOR-tree bit). <b>TMR</b> ${P.gray_tmr.seu.silent_wrong_alert} silent, ${P.gray_tmr.seu.detected} out-voted. Detection ≠ correction: parity knows something is wrong; TMR knows what is right.` }), 900));
    }
  }
  progress();
  return () => timers.forEach(clearTimeout);
}
function docDrone(api) {
  api.goal('DRONE OVERHEAD', 'All three chips are alerting. Bet on the one that keeps ALERT = 1 through a cosmic-ray hit.', '', ['real']);
  const st = api.stage, K = ['gray', 'parity', 'tmr'], KEY = { gray: 'gray', parity: 'gray_parity', tmr: 'gray_tmr' }, HIT = { gray: 'state[1]', parity: 'state[1]', tmr: 'sa[1]' };
  let bets = 0, timers = [], chips;
  st.innerHTML = `<div class="cd"><div class="chips3">${K.map((k) => `<div class="chipc" id="d_${k}"><h3>${COSTS[KEY[k]][0]}<small>${COSTS[KEY[k]][1]}</small></h3><div class="cost">${costLine(KEY[k])}</div>
    <div class="outs"><div class="a"><span>ALERT</span><b>0</b></div><div class="e"><span>ERROR</span><b>${k === 'gray' ? '–' : 0}</b></div></div><div class="wv" data-wv>${'<i></i>'.repeat(10)}</div>
    <div class="verd" data-v></div><button class="btn fill" data-bet="${k}">BET ON ${COSTS[KEY[k]][0]}</button></div>`).join('')}</div>
    <div class="msg" id="dM">Drone frames (0.699) keep coming. The ray will hit the same register bit in every chip.</div></div>`;
  function setup() {
    chips = {}; K.forEach((k) => { clearFx($('#d_' + k, st)); chips[k] = new Chip(k); for (let i = 0; i < 4; i++) chips[k].clock(179); const el = $('#d_' + k, st); paint(k, chips[k].out(), 0); $$('[data-wv] i', el).forEach((x) => x.className = ''); $('[data-v]', el).textContent = 'ALERT ✔'; $('[data-v]', el).className = 'verd'; $('[data-bet]', el).disabled = false; });
  }
  function paint(k, o) { const el = $('#d_' + k, st); $('.a', el).classList.toggle('on', !!o.alert); $('.a b', el).textContent = o.alert; if (k !== 'gray') { $('.e', el).classList.toggle('on', !!o.error); $('.e b', el).textContent = o.error; } }
  $$('[data-bet]', st).forEach((b) => b.addEventListener('pointerdown', (e) => {
    e.preventDefault(); if (b.disabled) return; bets++; const pick = b.dataset.bet; $$('[data-bet]', st).forEach((x) => x.disabled = true); sfx('tap');
    $('#dM', st).innerHTML = `You bet on <b>${COSTS[KEY[pick]][0]}</b>. Cosmic ray in 3… 2… 1…`;
    timers.push(setTimeout(() => {
      const miss = {}; K.forEach((k) => { const c = chips[k], f = c.ffs.find((x) => x.name === HIT[k]); ray($('#d_' + k + ' .outs', st)); const o = c.flip(f.q); paint(k, o); miss[k] = o.alert ? 0 : 1; const w = $$('#d_' + k + ' [data-wv] i', st); w[0].className = 'z ' + (o.alert ? 'a' : o.error ? 'e' : ''); });
      let i = 1; const step = () => {
        if (i >= 10) return done();
        K.forEach((k) => { const o = chips[k].clock(179); paint(k, o); if (!o.alert) miss[k]++; $$('#d_' + k + ' [data-wv] i', st)[i].className = o.alert ? 'a' : o.error ? 'e' : ''; });
        sfx('clock'); i++; timers.push(setTimeout(step, 260));
      };
      const done = () => {
        K.forEach((k) => { const v = $('#d_' + k + ' [data-v]', st); v.textContent = miss[k] ? `MISSED ${miss[k]} ALERT FRAME${miss[k] > 1 ? 'S' : ''}` : 'ALERT NEVER DROPPED ✔'; const kind = miss[k] ? (k === 'parity' ? 'det' : 'bad') : 'cor'; v.className = 'verd ' + kind;
          fxCard($('#d_' + k, st), kind, { bad: 'ALARM LOST', det: 'DETECTED · RESET', cor: 'CORRECTED' }[kind]); });
        const best = K.filter((k) => !miss[k]);
        if (best.includes(pick)) { ach('survivor'); sfx('win'); const P = PROT();
          timers.push(setTimeout(() => api.win({ stars: bets === 1 ? 3 : 2, pts: bets === 1 ? 360 : 240, note: `GRAY missed ${miss.gray} · PARITY missed ${miss.parity} · TMR missed ${miss.tmr} frames`,
            lesson: `<b>Parity detects</b> but cannot know the right state, so it resets and must re-confirm (measured worst case: ${P.gray_parity.seu.max_missed_alert_frames} missed alert frames). <b>TMR corrects</b>: the 2-of-3 vote keeps the true state (${P.gray_tmr.seu.max_missed_alert_frames} missed). Price: TMR needs <b>${P.gray_tmr.flip_flops}</b> flip-flops vs ${P.gray_parity.flip_flops}. Our verified design (equivalent to the firmware rule) is plain Gray with 42 gates; parity and TMR are isolated, experimental extensions.` }), 1800));
        } else { sfx('bad'); $('#dM', st).innerHTML = `<span class="x">${COSTS[KEY[pick]][0]} lost the alert.</span> Bet again!`; timers.push(setTimeout(setup, 2600)); }
      };
      timers.push(setTimeout(step, 300));
    }, 1400));
  }));
  setup();
  return () => timers.forEach(clearTimeout);
}
WORLDS.push({ id: 'doctor', name: 'CHIP DOCTOR', desc: 'Cosmic rays flip bits. Diagnose the damage, try to fool three verified chip designs, and see why detection is not correction.',
  realTxt: 'VERIFIED GRAY · PARITY · TMR SIMULATION', color: '#ff5d73', color2: '#ff2d55', levels: DOC.map((d) => ({ id: d.id, name: d.name, sub: d.sub, real: 'real', start: d.start })) });
