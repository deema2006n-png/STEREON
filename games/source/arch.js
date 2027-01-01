'use strict';
/* WORLD 5: CIRCUIT ARCHITECT - pick encoding, logic style and protection; every number is a measured result */
const ARCHS = (() => {
  const A = D.arch, P = D.protect, L = [];
  const add = (enc, logic, prot, src, key) => L.push({ enc, logic, prot, key, gates: src.gates, ff: src.ff ?? src.flip_flops, depth: src.depth,
    tog: src.tog ?? null, silent: prot === 'none' ? (enc === 'gray' && logic === 'synth' ? P.gray.seu.silent_wrong_alert : null) : P[key].seu.silent_wrong_alert,
    missed: prot === 'none' ? (enc === 'gray' && logic === 'synth' ? P.gray.seu.max_missed_alert_frames : null) : P[key].seu.max_missed_alert_frames, illegal: src.illegal ?? null });
  add('binary', 'synth', 'none', A.rtl_binary, 'rtl_binary'); add('gray', 'synth', 'none', A.rtl_gray, 'rtl_gray'); add('onehot', 'synth', 'none', A.rtl_onehot, 'rtl_onehot');
  add('binary', 'kmin', 'none', A.kmap_min, 'kmap_min'); add('binary', 'ksafe', 'none', A.kmap_safe, 'kmap_safe'); add('gray', 'ksafe', 'none', A.kmap_gray_safe, 'kmap_gray_safe');
  add('gray', 'synth', 'parity', P.gray_parity, 'gray_parity'); add('gray', 'synth', 'tmr', P.gray_tmr, 'gray_tmr');
  return L;
})();
const ENC = [['binary', 'BINARY', '000 001 010…'], ['gray', 'GRAY', '1 bit per step'], ['onehot', 'ONE-HOT', '1 FF per state']];
const LOG = [['synth', 'SYNTHESIS', 'Yosys + ABC'], ['kmin', 'K-MAP MIN', 'hand, smallest'], ['ksafe', 'K-MAP SAFE', 'hand, safe codes']];
const PRO = [['none', 'NONE', 'plain'], ['parity', 'PARITY', '+1 FF'], ['tmr', 'TMR', '×3 state']];
const AMIS = [
  { id: 'small', name: 'SMALLEST CHIP', sub: 'Fewest gates. Tie? The shallower logic wins.', score: (a) => a.gates * 100 + a.depth, fmt: (a) => `${a.gates} gates, depth ${a.depth}` },
  { id: 'fast', name: 'FASTEST CHIP', sub: 'Shortest critical path (logic depth). Tie? Fewer gates.', score: (a) => a.depth * 1000 + a.gates, fmt: (a) => `depth ${a.depth}` },
  { id: 'power', name: 'LOW POWER', sub: 'Fewest flip-flop toggles per 1000 recorded device frames (switching = energy). Tie? Fewer gates.', score: (a) => a.tog == null ? 1e9 : a.tog * 1000 + a.gates, fmt: (a) => a.tog == null ? 'not measured' : `${a.tog} toggles / 1000 frames`, need: (a) => a.tog != null },
  { id: 'silent', name: 'NEVER SILENT', sub: 'No upset may silently change the alert. Then: fewest flip-flops.', score: (a) => (a.silent == null || a.silent > 0 ? 1e9 : 0) + a.ff * 100 + a.gates, fmt: (a) => a.silent == null ? 'upsets not analysed' : `${a.silent} silent upsets, ${a.ff} FF` },
  { id: 'miss', name: 'NEVER MISS', sub: 'Keep the alert through any single upset (0 missed alert frames).', score: (a) => (a.missed == null || a.missed > 0 ? 1e9 : 0) + a.ff * 100 + a.gates, fmt: (a) => a.missed == null ? 'upsets not analysed' : `${a.missed} missed alert frames max` },
];
function archLevel(Ms) {
  return { id: Ms.id, name: Ms.name, sub: Ms.sub, real: 'meas', start(api) {
    let sel = { enc: 'binary', logic: 'synth', prot: 'none' }, tries = 0, timers = [];
    api.goal(Ms.name, Ms.sub, '', ['meas']);
    const st = api.stage;
    st.innerHTML = `<div class="ar"><div class="knobs">
      ${[['enc', 'STATE ENCODING', ENC], ['logic', 'LOGIC STYLE', LOG], ['prot', 'PROTECTION', PRO]].map(([k, t, opts]) => `<div class="knob"><h4>${t}</h4><div class="seg" data-k="${k}">${opts.map(([v, n, s]) => `<button data-v="${v}">${n}<small>${s}</small></button>`).join('')}</div></div>`).join('')}
      </div><div class="die" id="aD"></div><div class="arb"><button class="btn fill" id="aGo">SHIP THIS CHIP</button><button class="btn sig" id="aAll">COMPARE ALL</button></div></div>
      <div class="msg" id="aM"></div>`;
    const find = () => ARCHS.find((a) => a.enc === sel.enc && a.logic === sel.logic && a.prot === sel.prot);
    const best = () => { const c = ARCHS.filter((a) => !Ms.need || Ms.need(a)); const m = Math.min(...c.map(Ms.score)); return c.filter((a) => Ms.score(a) === m); };
    const mins = { gates: Math.min(...ARCHS.map((a) => a.gates)), ff: Math.min(...ARCHS.map((a) => a.ff)), depth: Math.min(...ARCHS.map((a) => a.depth)) };
    function draw() {
      $$('.seg', st).forEach((s) => $$('button', s).forEach((b) => b.classList.toggle('on', sel[s.dataset.k] === b.dataset.v)));
      const a = find(), d = $('#aD', st);
      if (!a) { d.innerHTML = `<div class="nb">We never built <b>${sel.enc} + ${sel.logic} + ${sel.prot}</b>, so there is no measured result. No made-up numbers here: try another combination.</div>`; $('#aGo', st).disabled = true; return; }
      $('#aGo', st).disabled = false;
      d.innerHTML = `<h3>${ENC.find((x) => x[0] === a.enc)[1]} · ${LOG.find((x) => x[0] === a.logic)[1]}${a.prot !== 'none' ? ' · ' + a.prot.toUpperCase() : ''}<small>${a.key}</small></h3>
        <div class="silicon">${'<i></i>'.repeat(a.gates)}${'<i class="ff"></i>'.repeat(a.ff)}</div>
        <div class="stats"><div><span>GATES</span><b class="${a.gates === mins.gates ? 'best' : ''}">${a.gates}</b></div><div><span>FLIP-FLOPS</span><b class="${a.ff === mins.ff ? 'best' : ''}">${a.ff}</b></div><div><span>DEPTH</span><b class="${a.depth === mins.depth ? 'best' : ''}">${a.depth}</b></div>
        <div><span>FF TOGGLES /1000</span><b>${a.tog ?? '–'}</b></div><div><span>SILENT UPSETS</span><b>${a.silent ?? '–'}</b></div><div><span>MISSED ALERT</span><b>${a.missed ?? '–'}</b></div></div>
        <div class="cost">Every design is proven equivalent to the firmware rule from reset (one-hot: not from an all-zero power-up). ■ gate ● flip-flop. "–" = not analysed for this design.</div>`;
    }
    $$('.seg button', st).forEach((b) => b.addEventListener('pointerdown', (e) => { e.preventDefault(); sel[b.parentElement.dataset.k] = b.dataset.v; sfx('tap'); draw(); }));
    $('#aAll', st).onclick = () => {
      sfx('tap'); const rows = ARCHS.slice().sort((x, y) => Ms.score(x) - Ms.score(y));
      $('#aM', st).innerHTML = `<table class="lb" style="font-size:clamp(12px,2vmin,17px)">${rows.map((a, i) => `<tr><td>${i + 1}. ${a.key}</td><td>${Ms.fmt(a)}</td></tr>`).join('')}</table>`;
      tries += 0.5;
    };
    $('#aGo', st).onclick = () => {
      const a = find(); if (!a) return; tries++;
      const B = best();
      if (B.includes(a)) {
        sfx('ok'); const stars = tries <= 1 ? 3 : tries <= 2 ? 2 : 1;
        SV.archStars = SV.archStars || {}; SV.archStars[Ms.id] = Math.max(SV.archStars[Ms.id] || 0, stars); save();
        if (AMIS.every((m) => (SV.archStars[m.id] || 0) >= 3)) ach('architect');
        timers.push(setTimeout(() => api.win({ stars, pts: 100 * stars + 60, note: `${a.key}: ${Ms.fmt(a)}`, lesson: lessonFor(Ms.id, a) }), 500));
      } else {
        sfx('bad'); shake($('#aD', st));
        const b = B[0]; $('#aM', st).innerHTML = `<span class="x">Not the best for this mission.</span> Yours: ${Ms.fmt(a)}. ${tries >= 2 ? `Hint: the winner has ${Ms.fmt(b)}.` : 'Try another combination, or COMPARE ALL.'}`;
      }
    };
    draw();
    return () => timers.forEach(clearTimeout);
  } };
}
function lessonFor(id, a) {
  return ({
    small: 'Gray encoding + synthesis = <b>42 gates</b>: our verified design, proven equivalent to STEREON\'s firmware rule. The hand K-map version also has 42 gates but depth 9. One-hot needs 83 gates and 7 flip-flops: fast to decode, expensive to build.',
    fast: 'The safe Gray K-map design has the shortest path (<b>depth 7</b>) for 44 gates. Depth sets the maximum clock speed. STEREON clocks once per second, so we chose the smaller 42-gate design.',
    power: 'Gray code changes <b>one flip-flop per step</b>, so its registers toggle less: 79.7 vs 93.2 per 1000 recorded frames for binary (measured on 17,868 recorded frames).',
    silent: '<b>Parity</b> adds one flip-flop and an XOR tree: every single upset is detected (0 silent), for 71 gates and 6 FF. TMR is also never silent but needs 11 FF.',
    miss: '<b>TMR</b>: three copies of the state and a majority vote. It never misses an alert frame through a single upset, at the cost of 11 flip-flops. Detection is not correction!',
  })[id];
}
WORLDS.push({ id: 'arch', name: 'CIRCUIT ARCHITECT', desc: 'Design the chip: encoding, logic style, protection. Ship the right one for each mission. Every number was measured on designs we really built.',
  realTxt: 'MEASURED DATA · 8 BUILT DESIGNS', color: '#c39bff', color2: '#7b5cff', levels: AMIS.map(archLevel) });
