'use strict';
/* WORLD 1: GATE BUILDER - tap a gate slot, choose a gate, watch the signals flow */
const GT = {
  AND: { f: (a, b) => a & b, d: '1 only if both are 1' }, OR: { f: (a, b) => a | b, d: '1 if any is 1' },
  XOR: { f: (a, b) => a ^ b, d: '1 if they differ' }, NAND: { f: (a, b) => 1 - (a & b), d: 'NOT-AND' },
  NOR: { f: (a, b) => 1 - (a | b), d: 'NOT-OR' }, NOT: { f: (a) => 1 - a, d: 'flips the bit' },
};
function gateSVG(t) {   // symbol centred at 0,0; pins at x=-64 (inputs) and x=+64 (output)
  const AND = 'M-46,-34 H0 A34,34 0 0 1 0,34 H-46 Z', OR = 'M-50,-34 Q-28,0 -50,34 Q8,34 46,0 Q8,-34 -50,-34 Z';
  const bub = (x) => `<circle class="bub" cx="${x}" cy="0" r="8"/>`;
  const stub = (x) => `<path class="stub" d="M${x},0 H64"/>`;
  return {
    AND: AND + '|' + stub(34), NAND: AND + '|' + bub(42) + stub(50), OR: OR + '|' + stub(46), NOR: OR + '|' + bub(54) + stub(62),
    XOR: OR + '|' + '<path class="stub" d="M-60,-34 Q-38,0 -60,34"/>' + stub(46), NOT: 'M-42,-30 L30,0 L-42,30 Z|' + bub(38) + stub(46),
  }[t].split('|').reduce((s, x, i) => s + (i === 0 ? `<path class="body" d="${x}"/>` : x), '');
}
const PUZ = [
  { id: 'and', name: 'BOTH', sub: 'Light the lamp only when A and B are both ON', real: 'sb', ins: [['A', 180], ['B', 380]], slots: [{ id: 'g', x: 500, y: 280, in: ['A', 'B'], allow: ['AND', 'OR'] }], out: 'g', ly: 280, tg: (v) => v.A & v.B, par: 1,
    lesson: '<b>AND</b> outputs 1 only when every input is 1. STEREON\'s verified HIT logic uses AND to demand bit 7 <i>and</i> a valid score before it counts a HIT.' },
  { id: 'or', name: 'EITHER', sub: 'Light the lamp when A or B (or both) is ON', real: 'sb', ins: [['A', 180], ['B', 380]], slots: [{ id: 'g', x: 500, y: 280, in: ['A', 'B'], allow: ['AND', 'OR', 'XOR'] }], out: 'g', ly: 280, tg: (v) => v.A | v.B, par: 1,
    lesson: '<b>OR</b> outputs 1 when any input is 1. Careful: XOR looks similar but is 0 when both are 1.' },
  { id: 'not', name: 'OPPOSITE', sub: 'Lamp ON when the switch is OFF', real: 'sb', ins: [['A', 280]], slots: [{ id: 'g', x: 500, y: 280, in: ['A'], one: 1, allow: ['NOT', 'AND', 'OR', 'NAND', 'NOR'] }], out: 'g', ly: 280, tg: (v) => 1 - v.A, par: 1,
    lesson: '<b>NOT</b> inverts. Bonus: a NAND or NOR with both inputs tied together is also an inverter. That is why NAND is called a <b>universal gate</b>.', ach: (T) => (T.g === 'NAND' || T.g === 'NOR') && 'universal' },
  { id: 'xor', name: 'EXACTLY ONE', sub: 'Lamp ON when exactly one switch is ON', real: 'sb', ins: [['A', 180], ['B', 380]], slots: [{ id: 'g', x: 500, y: 280, in: ['A', 'B'], allow: ['AND', 'OR', 'XOR', 'NOR'] }], out: 'g', ly: 280, tg: (v) => v.A ^ v.B, par: 1,
    lesson: '<b>XOR</b> = "different". It is the heart of parity: XOR all the state bits and one flipped bit changes the answer. Chip Doctor uses this.' },
  { id: 'alarm', name: 'ALARM PANEL', sub: 'Siren if (door AND motion) OR panic button', real: 'sb', ins: [['A', 120], ['B', 270], ['C', 450]], lab: { A: 'DOOR', B: 'MOVE', C: 'PANIC' },
    slots: [{ id: 'g1', x: 420, y: 195, in: ['A', 'B'] }, { id: 'g2', x: 700, y: 320, in: ['g1', 'C'] }], out: 'g2', ly: 320, tg: (v) => (v.A & v.B) | v.C, par: 2,
    lesson: 'Two gates, eight input rows, all checked. This is a <b>sum of products</b>: AB + C. Any function can be written this way.' },
  { id: 'nand', name: 'NAND ONLY', sub: 'Build OR using only NAND / NOR gates', real: 'sb', ins: [['A', 160], ['B', 400]],
    slots: [{ id: 'g1', x: 380, y: 160, in: ['A'], one: 1, allow: ['NAND', 'NOR'] }, { id: 'g2', x: 380, y: 400, in: ['B'], one: 1, allow: ['NAND', 'NOR'] }, { id: 'g3', x: 700, y: 280, in: ['g1', 'g2'], allow: ['NAND', 'NOR'] }],
    out: 'g3', ly: 280, tg: (v) => v.A | v.B, par: 3, ach: () => 'demorgan',
    lesson: '<b>De Morgan</b>: A + B = NOT(NOT A · NOT B). Invert both inputs, then NAND them. Chips are often built from just one gate type.' },
  { id: 'vote', name: 'MAJORITY VOTER', sub: 'Lamp ON when at least 2 of the 3 switches are ON', real: 'sb', ins: [['A', 100], ['B', 280], ['C', 460]], view: [1100, 560],
    slots: [{ id: 'g1', x: 360, y: 110, in: ['A', 'B'] }, { id: 'g2', x: 360, y: 280, in: ['B', 'C'] }, { id: 'g3', x: 360, y: 450, in: ['A', 'C'] }, { id: 'g4', x: 620, y: 195, in: ['g1', 'g2'] }, { id: 'g5', x: 860, y: 300, in: ['g4', 'g3'] }],
    out: 'g5', ly: 300, tg: (v) => (v.A + v.B + v.C) >= 2 ? 1 : 0, par: 5, ach: () => 'voter',
    lesson: 'AB + BC + AC: the <b>2-of-3 majority voter</b>. Our TMR design keeps three copies of the state and votes like this, so one flipped copy is out-voted. See Chip Doctor.' },
  { id: 'hit', name: 'STEREON\'S HIT DETECTOR', sub: 'Lamp ON exactly when the score byte ≥ 154 (0.602). Every one of the 256 bytes is checked.', real: 'real', big: 1, view: [1250, 560],
    ins: [['s7', 52], ['s6', 116], ['s5', 180], ['s4', 244], ['s3', 308], ['s2', 372], ['s1', 436], ['s0', 500]],
    slots: [{ id: 'g1', x: 330, y: 404, in: ['s2', 's1'] }, { id: 'g2', x: 330, y: 276, in: ['s4', 's3'] }, { id: 'g3', x: 560, y: 340, in: ['g2', 'g1'] }, { id: 'g4', x: 560, y: 148, in: ['s6', 's5'] },
      { id: 'g5', x: 800, y: 240, in: ['g4', 'g3'] }, { id: 'g6', x: 1020, y: 150, in: ['s7', 'g5'] }],
    out: 'g6', ly: 150, tg: (v) => (v.s7 * 128 + v.s6 * 64 + v.s5 * 32 + v.s4 * 16 + v.s3 * 8 + v.s2 * 4 + v.s1 * 2 + v.s0) >= 154 ? 1 : 0, par: 6, ach: () => 'comparator',
    hint: '154 = 1001 1010. Bit 7 (128) is always needed. Then 64 or 32 is enough… or 16 and 8 and (4 or 2).',
    lesson: 'You built <b>hit = s7 · (s6 + s5 + s4·s3·(s2 + s1))</b>: the same Boolean equation as STEREON\'s verified 42-gate netlist for "score ≥ 0.60", i.e. byte ≥ 154 (the chip also ANDs in <b>valid</b>). s0 is never needed!' },
];
let pickCb = null;
closePicker = () => { $('#picker').classList.remove('on'); $('#dimbg').classList.remove('on'); pickCb = null; };
$('#dimbg').onclick = () => closePicker();
function openPicker(allow, cb, title) {
  const p = $('#picker'); pickCb = cb;
  p.innerHTML = `<h4>${title}</h4><div class="pg">${allow.map((t) => `<button data-t="${t}"><svg viewBox="-70 -45 140 90"><g class="gate">${gateSVG(t)}</g></svg><span>${t}</span><small style="font:500 11px var(--mono);color:var(--mut)">${GT[t].d}</small></button>`).join('')}</div><button class="rm" data-t="">REMOVE GATE</button>`;
  $$('[data-t]', p).forEach((b) => b.onclick = () => { const c = pickCb; closePicker(); c && c(b.dataset.t || null); });
  p.classList.add('on'); $('#dimbg').classList.add('on'); sfx('tap');
}
function gateLevel(P) {
  return { id: P.id, name: P.name, sub: P.sub, real: P.real, start(api) {
    let toastLater = null;
    const [VW, VH] = P.view || [1000, 560], LX = VW - 70;
    const T = {}, V = {}; let moves = 0, done = false;
    if (api.quick && P.id === 'hit') { T.g4 = 'OR'; T.g5 = 'OR'; T.g6 = 'AND'; }
    P.ins.forEach(([n]) => V[n] = 0);
    const allow = (s) => s.allow || ['AND', 'OR', 'XOR', 'NAND', 'NOR'];
    api.goal(P.name, api.quick && P.id === 'hit' ? 'Quick challenge: 3 gates are placed for you. Place the 3 missing gates so the lamp means score ≥ 154 for all 256 bytes.' : P.sub, `<small>PAR</small>${P.par} gate${P.par > 1 ? 's' : ''}`, P.real === 'real' ? ['real'] : ['sb']);
    const st = api.stage;
    st.innerHTML = `<div class="gb"><div class="board"><svg viewBox="0 0 ${VW} ${VH}" preserveAspectRatio="xMidYMid meet"><g id="gW"></g><g id="gG"></g></svg></div><div class="tt" id="gTT"></div></div><div class="msg" id="gMsg"></div>`;
    const W = $('#gW', st), G = $('#gG', st);
    const brd = $('.board', st);
    const fitBoard = () => { const port = innerHeight > innerWidth * 1.05; brd.style.aspectRatio = port ? `${VW} / ${VH}` : ''; brd.style.minHeight = port ? '0' : ''; };
    fitBoard(); addEventListener('resize', fitBoard);
    if (P.big && innerWidth < 600 && innerHeight > innerWidth) toastLater = setTimeout(() => toast('Tip: turn your phone sideways for a bigger circuit'), 800);
    const pos = {}; P.ins.forEach(([n, y]) => pos[n] = [P.big ? 170 : 120, y]); P.slots.forEach((s) => pos[s.id] = [s.x, s.y]);
    const outPt = (n) => P.slots.find((s) => s.id === n) ? [pos[n][0] + 64, pos[n][1]] : [pos[n][0] + 44, pos[n][1]];
    const wires = [];
    function addWire(src, d) { const p = h(`<svg><path class="wire" d="${d}"/></svg>`).firstElementChild, f = h(`<svg><path class="flow" d="${d}"/></svg>`).firstElementChild; W.appendChild(p); W.appendChild(f); wires.push({ src, el: p, fl: f }); }
    const wpath = (a, b, k) => { const mx = Math.max(a[0] + 20, b[0] - 34 - k * 14); return `M${a[0]},${a[1]} H${mx} V${b[1]} H${b[0]}`; };
    P.slots.forEach((s) => {
      const pins = s.one ? [[s.x - 64, s.y - 16], [s.x - 64, s.y + 16]] : [[s.x - 64, s.y - 18], [s.x - 64, s.y + 18]];
      const srcs = s.one ? [s.in[0], s.in[0]] : s.in;
      srcs.forEach((src, k) => addWire(src, wpath(outPt(src), pins[k], k)));
    });
    const lampIn = [LX - 36, P.ly];
    addWire(P.out, wpath(outPt(P.out), lampIn, 0));
    // switches
    const used = new Set(P.slots.flatMap((s) => s.in));
    P.ins.forEach(([n, y]) => {
      const x = pos[n][0], lab = (P.lab && P.lab[n]) || n;
      const hh = P.big ? 46 : 60, ww = P.big ? 84 : 96, r0 = hh / 2 - 6;
      const g = h(`<svg><g class="sw ${used.has(n) ? '' : 'dim'}"><rect class="trk" x="${x - ww / 2}" y="${y - hh / 2}" width="${ww}" height="${hh}" rx="${hh / 2}"/><circle class="knb" cx="${x - ww / 2 + hh / 2}" cy="${y}" r="${r0}"/><text class="val" x="${x}" y="${y - hh / 2 - 6}">0</text><text class="lbl" x="${x - ww / 2 - 12}" y="${y + 7}" style="text-anchor:end">${lab}</text></g></svg>`).firstElementChild;
      g.dataset.dx = ww - hh;
      if (P.big) g.querySelector('.lbl').textContent = (1 << +n.slice(1));
      g.addEventListener('pointerdown', (e) => { e.preventDefault(); V[n] ^= 1; sfx('flip'); refresh(true); });
      G.appendChild(g); pos[n].el = g;
    });
    // gate slots
    P.slots.forEach((s) => {
      const g = h(`<svg><g class="gate empty" transform="translate(${s.x},${s.y})"></g></svg>`).firstElementChild;
      G.appendChild(g); s.el = g;
      g.addEventListener('pointerdown', (e) => { e.preventDefault(); if (done) return; openPicker(allow(s), (t) => { if (T[s.id] !== t) moves++; T[s.id] = t; sfx(t ? 'place' : 'tap'); drawGate(s); refresh(true); check(); }, 'CHOOSE A GATE'); });
      drawGate(s);
    });
    function drawGate(s) {
      const t = T[s.id], g = s.el;
      const stubs = (s.one ? [-16, 16] : [-18, 18]).map((y) => `<path class="stub" d="M-64,${y} H-44"/>`).join('');
      g.setAttribute('class', 'gate' + (t ? '' : ' empty'));
      g.innerHTML = (t ? stubs + gateSVG(t) + `<text class="gl" y="62">${t}</text>` : `<rect class="slot" x="-58" y="-40" width="116" height="80" rx="16"/><text class="plus" y="14">+</text>`) + '<rect class="hit" x="-72" y="-48" width="144" height="100"/>';
      if (t) { g.classList.remove('placed'); void g.getBBox(); g.classList.add('placed'); }
    }
    const rays = Array.from({ length: 8 }, (_, i) => { const a = i * Math.PI / 4; return `M${LX + Math.cos(a) * 44},${P.ly + Math.sin(a) * 44} L${LX + Math.cos(a) * 56},${P.ly + Math.sin(a) * 56}`; }).join(' ');
    const lamp = h(`<svg><g class="lamp"><path class="rays" d="${rays}"/><circle class="glass" cx="${LX}" cy="${P.ly}" r="34"/><text x="${LX}" y="${P.ly + 76}">OUT</text></g></svg>`).firstElementChild; G.appendChild(lamp);
    // evaluation
    function evalAll(vin) {
      const v = Object.assign({}, vin);
      for (const s of P.slots) { const t = T[s.id]; const a = v[s.in[0]], b = s.one ? a : v[s.in[1]]; v[s.id] = !t || a == null || b == null ? null : (t === 'NOT' ? GT.NOT.f(a) : GT[t].f(a, b)); }
      return v;
    }
    const depth = {}; P.slots.forEach((s) => depth[s.id] = 1 + Math.max(...s.in.map((x) => depth[x] || 0)));
    let timers = [];
    function refresh(anim) {
      timers.forEach(clearTimeout); timers = [];
      const v = evalAll(V);
      P.ins.forEach(([n]) => { const e = pos[n].el; e.classList.toggle('on', !!V[n]); e.querySelector('.val').textContent = V[n]; e.querySelector('.knb').style.transform = V[n] ? `translateX(${e.dataset.dx}px)` : ''; });
      const paint = (lvl) => {
        wires.forEach((w) => { const d = depth[w.src] || 0; if (d === lvl) { w.el.setAttribute('class', 'wire' + (v[w.src] == null ? ' x' : v[w.src] ? ' on' : '')); w.fl.setAttribute('class', 'flow' + (v[w.src] === 1 ? ' on' : '')); } });
        P.slots.forEach((s) => { if (depth[s.id] === lvl) s.el.classList.toggle('on', v[s.id] === 1); });
        if (lvl === depth[P.out]) lamp.classList.toggle('on', v[P.out] === 1);
      };
      const maxd = Math.max(...Object.values(depth));
      for (let l = 0; l <= maxd; l++) { if (anim) timers.push(setTimeout(() => paint(l), l * 110)); else paint(l); }
      table(v);
    }
    // truth table / exhaustive check
    const combos = [];
    if (!P.big) { const n = P.ins.length; for (let m = 0; m < (1 << n); m++) { const o = {}; P.ins.forEach(([nm], i) => o[nm] = (m >> (n - 1 - i)) & 1); combos.push(o); } }
    function rowsOk() {
      if (P.big) { let ok = 0; for (let k = 0; k < 256; k++) { const o = {}; P.ins.forEach(([nm]) => o[nm] = (k >> +nm.slice(1)) & 1); if (evalAll(o)[P.out] === P.tg(o)) ok++; } return ok; }
      return combos.filter((o) => evalAll(o)[P.out] === P.tg(o)).length;
    }
    function table(v) {
      const tt = $('#gTT', st);
      if (P.big) {
        const k = P.ins.reduce((s, [nm]) => s + (V[nm] << +nm.slice(1)), 0), ok = rowsOk();
        tt.innerHTML = `<h4><span>ALL 256 BYTES</span><span class="prog ${ok === 256 ? 'full' : ''}">${ok === 256 ? 'PASS' : 'CHECKING'}</span></h4><div class="big" style="color:${ok === 256 ? 'var(--g)' : 'var(--warn)'}">${ok} / 256</div>
          <table><tr><th>byte</th><th>score</th><th>want</th><th>out</th></tr>
          <tr class="cur ${v[P.out] === P.tg(V) ? 'ok' : 'no'}"><td>${k}</td><td>${f3(k)}</td><td class="t">${P.tg(V)}</td><td class="o">${v[P.out] ?? '?'}</td></tr>
          ${[153, 154, 159, 160, 127].map((b) => { const o = {}; P.ins.forEach(([nm]) => o[nm] = (b >> +nm.slice(1)) & 1); const r = evalAll(o)[P.out]; return `<tr class="${r === P.tg(o) ? 'ok' : 'no'}" data-b="${b}"><td>${b}</td><td>${f3(b)}</td><td class="t">${P.tg(o)}</td><td class="o">${r ?? '?'}</td></tr>`; }).join('')}</table>
          <p class="hint">${P.hint}</p>`;
        $$('[data-b]', tt).forEach((r) => r.onclick = () => { const b = +r.dataset.b; P.ins.forEach(([nm]) => V[nm] = (b >> +nm.slice(1)) & 1); sfx('flip'); refresh(true); });
        return;
      }
      const ok = rowsOk();
      tt.innerHTML = `<h4><span>TRUTH TABLE</span><span class="prog ${ok === combos.length ? 'full' : ''}">${ok}/${combos.length} ✔</span></h4><table><tr>${P.ins.map(([n]) => `<th>${(P.lab && P.lab[n]) || n}</th>`).join('')}<th>WANT</th><th>OUT</th></tr>${combos.map((o, i) => {
        const r = evalAll(o)[P.out], cur = P.ins.every(([n]) => o[n] === V[n]);
        return `<tr data-i="${i}" class="${r === P.tg(o) ? 'ok' : 'no'} ${cur ? 'cur' : ''}">${P.ins.map(([n]) => `<td>${o[n]}</td>`).join('')}<td class="t">${P.tg(o)}</td><td class="o">${r ?? '?'}${r === P.tg(o) ? ' ✔' : ''}</td></tr>`; }).join('')}</table>`;
      $$('[data-i]', tt).forEach((r) => r.onclick = () => { Object.assign(V, combos[+r.dataset.i]); sfx('flip'); refresh(true); });
    }
    function check() {
      const full = P.slots.every((s) => T[s.id]); const ok = rowsOk(), N = P.big ? 256 : combos.length;
      const m = $('#gMsg', st);
      if (!full) { m.innerHTML = `Tap a <span class="w">+</span> slot to place a gate. Flip the switches to test. ${P.slots.filter((s) => !T[s.id]).length} left.`; return; }
      if (ok < N) { m.innerHTML = `<span class="x">${N - ok} of ${N} ${P.big ? 'bytes' : 'rows'} wrong.</span> Tap a wrong row to see it, then change a gate.`; return; }
      done = true; ach('first'); const a = P.ach && P.ach(T); if (a) ach(a);
      m.innerHTML = '<b>IT WORKS! Every row is correct.</b>';
      // victory sweep: run every input row through the circuit
      let i = 0; const seq = P.big ? [0, 77, 128, 153, 154, 160, 200, 255] : combos.map((_, k) => k);
      const step = () => {
        if (i >= seq.length) { const stars = moves <= P.par ? 3 : moves <= P.par + 2 ? 2 : 1; const t = api.elapsed();
          return api.win({ stars, pts: 100 * stars + P.slots.length * 40 + Math.max(0, Math.round(200 - t * 2)), note: `${moves} gate placements (par ${P.par}) · ${t.toFixed(0)} s`, lesson: P.lesson }); }
        if (P.big) { const b = seq[i]; P.ins.forEach(([nm]) => V[nm] = (b >> +nm.slice(1)) & 1); } else Object.assign(V, combos[seq[i]]);
        refresh(false); sfx('flip'); i++; timers.push(setTimeout(step, P.big ? 170 : 220));
      };
      sfx('ok'); timers.push(setTimeout(step, 400));
    }
    refresh(false); check();
    return () => { timers.forEach(clearTimeout); clearTimeout(toastLater); removeEventListener('resize', fitBoard); closePicker(); };
  } };
}
WORLDS.push({ id: 'gate', name: 'GATE BUILDER', desc: 'Place logic gates, flip switches, watch the signals flow. Finish by rebuilding STEREON\'s verified comparator equation.',
  realTxt: '7 SANDBOX + 1 VERIFIED EQUATION', color: '#b6f36a', color2: '#4fd06a', levels: PUZ.map(gateLevel) });
