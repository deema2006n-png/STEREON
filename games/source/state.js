'use strict';
/* WORLD 3: STATE MASTER - you are the microphone: feed frames into the verified 42-gate netlist (simulated), one clock edge each */
const FRAMES = { d: { k: 179, n: 'DRONE', ic: '◆' }, u: { k: 141, n: 'UNSURE', ic: '◈' }, q: { k: 77, n: 'QUIET', ic: '◇' } };
function explain(prev, st, k) {
  const hit = k >= 154, low = k < 128, sc = `${f3(k)} (${k})`;
  const H = `byte ${k} ${hit ? '≥' : '<'} 154 → <b>HIT=${+hit}</b>`, L = `byte ${k} ${low ? '<' : '≥'} 128 → <span class="s">LOW=${+low}</span>`;
  if (prev === 0 && st === 0) return `${H} → stays IDLE.`;
  if (st === 1) return `${H} → <b>HIT1</b>. 1 of 3.`;
  if (st === 2) return `${H} again → <b>HIT2</b>. 2 of 3!`;
  if (prev === 2 && st === 3) return `${H} a 3rd time in a row → <span class="x">ALERT = 1</span>`;
  if ((prev === 1 || prev === 2) && st === 0) return `${H} → <span class="w">chain broken, back to IDLE</span>. Hits must be consecutive.`;
  if (prev === 3 && st === 3) return `ALERT holds: ${L}.${!low && !hit ? ' The middle band keeps an alert alive.' : ''}`;
  if (st === 4) return `${L} → <span class="w">ALERT_LOW</span>. One more low frame clears it.`;
  if (prev === 4 && st === 0) return `${L} again → <b>IDLE</b>. Alert cleared.`;
  if (prev === 4 && st === 3) return `${L} → back to <span class="x">ALERT</span>. Low frames must be consecutive.`;
  return '';
}
const MISSIONS = [
  { id: 'alarm', name: 'RAISE THE ALARM', sub: 'Make the chip output ALERT = 1', par: 3, budget: 12,
    win: (H) => H.length && H[H.length - 1].alert, ach: (H) => H.length === 3 && 'minimal',
    lesson: 'Three hits in a row walk the state register <b>000 → 001 → 011 → 010</b>. Gray code: every step flips exactly <b>one</b> flip-flop.' },
  { id: 'chain', name: 'BREAK THE CHAIN', sub: 'Reach HIT2, knock it back to IDLE with one frame, then raise the ALERT anyway', par: 6, budget: 14,
    win: (H) => { const i = H.findIndex((f, j) => j && H[j - 1].st === 2 && f.st === 0); return i >= 0 && H[H.length - 1].alert; },
    lesson: 'Any frame below <b>154 (0.602)</b> resets the count, even 0.551. That is why a single noisy frame can never build up to an alert: the hits must be <b>consecutive</b>.' },
  { id: 'clear', name: 'ALL CLEAR', sub: 'The chip is alerting. Switch the ALERT off in as few frames as possible', par: 2, budget: 8, pre: 'ddd',
    win: (H) => H.length && !H[H.length - 1].alert,
    lesson: 'Release rule: <b>2 frames in a row below 0.500</b> (byte &lt; 128). One low frame only reaches ALERT_LOW (110), and a single non-low frame sends it back to ALERT.' },
  { id: 'middle', name: 'THE MIDDLE BAND', sub: 'Keep the ALERT on for 4 more frames without sending a single DRONE frame', par: 4, budget: 4, pre: 'ddd',
    win: (H) => H.length === 4 && H.every((f) => f.alert && f.key !== 'd'), fail: (H) => H.some((f) => !f.alert || f.key === 'd'), ach: () => 'middle',
    lesson: 'Bytes <b>128–153</b> (0.500–0.598) are neither HIT nor LOW. In ALERT they <b>keep the alert alive</b>. In HIT1/HIT2 the same frame <b>breaks the chain</b>. Hysteresis stops the alarm flickering.' },
  { id: 'two', name: 'ONE FRAME, TWO MEANINGS', sub: 'Send UNSURE while in HIT2 (watch it reset) and UNSURE while in ALERT (watch it hold)', par: 7, budget: 16,
    win: (H) => H.some((f, j) => j && f.key === 'u' && H[j - 1].st === 2) && H.some((f, j) => j && f.key === 'u' && H[j - 1].st === 3 && f.st === 3),
    lesson: 'Same input, different next state: that is what makes it a <b>sequential</b> circuit. The output depends on the input <b>and</b> the stored state.' },
  { id: 'tour', name: 'STATE TOURIST', sub: 'Visit all five states', par: 4, budget: 12,
    win: (H) => new Set([0, ...H.map((f) => f.st)]).size === 5, ach: () => 'tour',
    lesson: 'Five legal states, 3 state flip-flops → 8 codes. The 3 unused codes are proven to recover to IDLE within one frame (formal check).' },
];
function stateLevel(M) {
  return { id: M.id, name: M.name, sub: M.sub, real: 'real', start(api) {
    const SIM = SimCore(window.NetlistEngine, D.final);
    let H = [], busy = false, tries = 1, ended = false, timers = [];
    api.goal(M.name, M.sub, `<small>PAR</small>${M.par} frames`, ['real']);
    const st = api.stage;
    st.innerHTML = `<div class="sm">
      <div class="fsmv"><svg viewBox="0 0 1000 520" preserveAspectRatio="xMidYMid meet" id="smS"></svg></div>
      <div class="regs5" id="smR"></div>
      <div class="fbtns">${Object.entries(FRAMES).map(([key, f]) => `<button class="fb ${key}" data-k="${key}"><i>${f.ic}</i><b>${f.n}</b><span>${f3(f.k)} · ${f.k}</span></button>`).join('')}</div>
      <div class="tl" id="smT"></div></div>
      <div class="msg" id="smM"></div>
      <div style="display:flex;gap:8px"><button class="btn sig" id="smRe" style="flex:1">↺ RESET CHIP</button></div>`;
    // FSM diagram
    const P = [[120, 260], [370, 110], [630, 110], [880, 260], [630, 420]];
    const E = [[0, 1, 'HIT', -30], [1, 2, 'HIT', -30], [2, 3, 'HIT', -30], [1, 0, 'no hit', -70], [2, 0, 'no hit', -150], [3, 4, 'LOW', 45], [4, 3, 'not LOW', 45], [4, 0, 'LOW', -40]];
    const S = $('#smS', st);
    const edge = ([a, b, lab, bend]) => {
      const [x1, y1] = P[a], [x2, y2] = P[b], dx = x2 - x1, dy = y2 - y1, L = Math.hypot(dx, dy), nx = -dy / L, ny = dx / L;
      const cx = (x1 + x2) / 2 + nx * bend * 2, cy = (y1 + y2) / 2 + ny * bend * 2;
      const u = (px, py, qx, qy, r) => { const d = Math.hypot(qx - px, qy - py); return [px + (qx - px) / d * r, py + (qy - py) / d * r]; };
      const [sx, sy] = u(x1, y1, cx, cy, 78), [ex, ey] = u(x2, y2, cx, cy, 84);
      const lx = 0.25 * sx + 0.5 * cx + 0.25 * ex, ly = 0.25 * sy + 0.5 * cy + 0.25 * ey;
      return `<path class="edge" id="e${a}${b}" d="M${sx},${sy} Q${cx},${cy} ${ex},${ey}" marker-end="url(#ar)"/><text class="elab" x="${lx}" y="${ly - 6}">${lab}</text>`; };
    S.innerHTML = `<defs><marker id="ar" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="5" markerHeight="5" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="#5f735d"/></marker></defs>` +
      E.map(edge).join('') + P.map(([x, y], i) => `<g class="node" id="n${i}"><circle cx="${x}" cy="${y}" r="74"/><text x="${x}" y="${y - 4}">${NAMES[i]}</text><text class="c" x="${x}" y="${y + 28}">${CODES[i]}</text></g>`).join('');
    const R = $('#smR', st);
    R.innerHTML = ['S2', 'S1', 'S0', '', 'C1', 'C0'].map((n) => n ? `<div class="ffb" data-f="${n}"><span>FF ${n}</span><b>0</b></div>` : '<div></div>').join('') + '<div class="ffb al" id="smAl"><span>ALERT</span><b>0</b></div>';
    let cur = { st: 0, cf: 0, alert: 0 }, visited = new Set([0]);
    function paint(prev, q, fire) {
      const s = ST_OF_CODE[q.st];
      for (let i = 0; i < 5; i++) { const n = $('#n' + i, S); n.setAttribute('class', 'node' + (i === s ? ' cur' + (i >= 3 ? ' a' : i ? ' w' : '') : '') + (visited.has(i) && i !== s ? ' vis' : '')); }
      $$('.edge', S).forEach((e) => e.classList.remove('fire'));
      if (fire && prev != null && prev !== s) { const e = $('#e' + prev + s, S); if (e) e.classList.add('fire'); }
      const b = { S2: (q.st >> 2) & 1, S1: (q.st >> 1) & 1, S0: q.st & 1, C1: (q.cf >> 1) & 1, C0: q.cf & 1 };
      $$('[data-f]', R).forEach((e) => { const nb = String(b[e.dataset.f]); if (fire && e.querySelector('b').textContent !== nb) { e.classList.remove('flip'); void e.offsetWidth; e.classList.add('flip'); } e.querySelector('b').textContent = nb; });
      const al = $('#smAl', R); al.classList.toggle('on', !!q.alert); al.querySelector('b').textContent = q.alert;
    }
    function tl() {
      const T = $('#smT', st);
      T.innerHTML = '<span class="clk">CLK ↑</span>' + H.map((f) => `<div class="fr" style="${f.pre ? 'opacity:.45' : ''}"><span class="k ${f.key}">${FRAMES[f.key].n[0]}</span><span class="s ${f.alert ? 'a' : ''}">${['I', 'H1', 'H2', 'AL', 'AL₀'][f.st]}</span></div>`).join('');
      T.scrollLeft = 1e5;
    }
    function send(key, pre) {
      const k = FRAMES[key].k, prev = ST_OF_CODE[cur.st];
      const q = SIM.clock(1, k); const s = ST_OF_CODE[q.st];
      if (q.alert !== q.ref) console.error('netlist != reference');
      visited.add(s); H.push({ key, st: s, alert: q.alert, pre });
      cur = q; paint(prev, q, true); tl();
      sfx(q.alert && !(prev >= 3) ? 'alarm' : 'clock');
      if (!pre) $('#smM', st).innerHTML = explain(prev, s, k);
    }
    function reset(silent) {
      SIM.reset(); H = []; visited = new Set([0]); cur = { st: 0, cf: 0, alert: 0 }; ended = false; paint(null, cur, false); tl();
      $('#smM', st).innerHTML = M.pre ? 'Setting up: the chip hears a drone…' : 'Tap a frame. Each tap = one score byte + one <b>clock edge</b>.';
      if (M.pre) { busy = true; [...M.pre].forEach((c, i) => timers.push(setTimeout(() => { send(c, true); if (i === M.pre.length - 1) { busy = false; H.forEach((f) => f.pre = true); H = []; tl(); $('#smM', st).innerHTML = '<span class="x">ALERT is ON.</span> Your move.'; } }, 350 * (i + 1)))); }
      if (!silent) sfx('tap');
    }
    const mine = () => H.filter((f) => !f.pre);
    $$('[data-k]', st).forEach((b) => b.addEventListener('pointerdown', (e) => {
      e.preventDefault(); if (busy || ended) return;
      // token flies from the button to the chip
      const r = b.getBoundingClientRect(), t = $('#smS', st).getBoundingClientRect();
      const tok = h(`<div class="token" style="background:${getComputedStyle(b).borderColor}">${FRAMES[b.dataset.k].k}</div>`); document.body.appendChild(tok);
      tok.style.left = (r.left + r.width / 2 - 24) + 'px'; tok.style.top = (r.top + 6) + 'px';
      busy = true;
      requestAnimationFrame(() => { tok.style.left = (t.left + t.width / 2 - 24) + 'px'; tok.style.top = (t.top + t.height / 2) + 'px'; tok.style.opacity = '.2'; });
      timers.push(setTimeout(() => { tok.remove(); busy = false; send(b.dataset.k); judge(); }, 380));
    }));
    function judge() {
      const Hm = mine();
      if (M.win(Hm)) {
        ended = true; const n = Hm.length; const stars = M.id === 'middle' ? (tries === 1 ? 3 : tries === 2 ? 2 : 1) : n <= M.par ? 3 : n <= M.par + 2 ? 2 : 1;
        const a = M.ach && M.ach(Hm); if (a) ach(a);
        timers.push(setTimeout(() => api.win({ stars, pts: 120 * stars + Math.max(0, (M.budget - n) * 15), note: `${n} clock edge${n > 1 ? 's' : ''} · par ${M.par}`, lesson: M.lesson }), 900));
        return;
      }
      if ((M.fail && M.fail(Hm)) || Hm.length >= M.budget) {
        ended = true; tries++; sfx('bad'); shake($('.sm', st));
        $('#smM', st).innerHTML += ` <span class="x">${M.fail && M.fail(Hm) ? 'Mission failed.' : 'Out of frames.'}</span> Restarting…`;
        timers.push(setTimeout(() => reset(true), 2200));
      } else api.meta(`<small>FRAMES</small>${Hm.length} / ${M.budget}`);
    }
    $('#smRe', st).onclick = () => { if (busy) return; tries++; reset(); };
    paint(null, cur, false); reset(true);
    return () => timers.forEach(clearTimeout);
  } };
}
WORLDS.push({ id: 'state', name: 'STATE MASTER', desc: 'You are the microphone. Feed score bytes into the verified 42-gate netlist and steer its state machine, one clock edge at a time.',
  realTxt: 'VERIFIED CHIP SIMULATION', color: '#5fd3f0', color2: '#3a7dff', levels: MISSIONS.map(stateLevel) });
