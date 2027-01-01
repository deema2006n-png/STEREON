'use strict';
/* WORLD 2: BINARY RUSH - flip the 8 bits of STEREON's score byte against the clock */
const MIDTXT = 'Bytes <b>128–153</b> (0.500–0.598) are neither HIT nor LOW. In HIT1/HIT2 they <b>break the chain</b> (back to IDLE). In ALERT they <b>keep the alert</b>. In ALERT_LOW they bring it <b>back to ALERT</b>.';
const RUSH = [
  { id: 'bits', name: 'BIT SPRINT', sub: 'Make the target number. 45 seconds. Combos multiply your points.', T: 45, th: [150, 500, 1000], fire: false,
    lesson: 'Each bit is a power of two: 128 64 32 16 8 4 2 1. STEREON receives the TinyML confidence as one byte: <b>score × 256</b>. 154 = 1001 1010 is the smallest byte that counts as a HIT (0.602).' },
  { id: 'bands', name: 'THRESHOLD HUNTER', sub: 'Land in the right zone, then FIRE. HIT ≥ 154 · MIDDLE 128–153 · LOW < 128', T: 45, th: [120, 350, 700], fire: true,
    lesson: 'Two comparators split the byte into three zones. <b>hit = score ≥ 154</b>, <b>low = score &lt; 128</b>. ' + MIDTXT },
  { id: 'chip', name: 'LIVE CHIP', sub: 'The verified chip simulation is in the state shown. Choose the byte that makes it do what is asked.', T: 50, th: [100, 300, 600], fire: true, real: 1,
    lesson: MIDTXT + ' Every FIRE was one simulated clock edge through the verified netlist: 42 gates and 5 flip-flops, evaluated gate by gate.' },
];
function rushLevel(R) {
  return { id: R.id, name: R.name, sub: R.sub, real: R.real ? 'real' : 'byte', start(api) {
    let k = 0, score = 0, combo = 0, n = 0, left = R.T, tgt = null, timers = [], over = false, lastT = performance.now(), hideDec = false;
    const SIM = R.real ? SimCore(window.NetlistEngine, D.final) : null;
    api.goal(R.name, R.sub, '', R.real ? ['real'] : ['sb', 'SCORE BYTE']);
    const st = api.stage;
    st.innerHTML = `<div class="br">
      <div class="brtop"><div class="timer"><i id="rT" style="width:100%"></i></div><span class="combo" id="rC"></span><span class="score" id="rS">0</span></div>
      <div class="target" id="rG"></div>
      <div class="readout"><div class="meter"><b class="bandl"></b><b class="bandm"></b><b class="bandh"></b><span class="bl" style="left:4px;color:var(--sig)">LOW</span><span class="bl" style="left:51%;color:var(--warn)">MID</span><span class="bl" style="right:4px;color:var(--red)">HIT ≥154</span><i class="needle" id="rN"></i></div>
        <div class="lmp2"><span class="l" id="rL">LOW</span><span class="m" id="rM">MID</span><span class="h" id="rH">HIT</span></div><span class="dec" id="rD">0</span></div>
      <div class="bits8" id="rB">${[7, 6, 5, 4, 3, 2, 1, 0].map((i) => `<button class="bit" data-i="${i}"><b>0</b><span>${1 << i}</span></button>`).join('')}</div>
      <button class="fire ${R.fire ? '' : 'hide'}" id="rF">FIRE · CLOCK ↑</button></div>`;
    const set = () => {
      $$('.bit', st).forEach((b) => { const on = (k >> +b.dataset.i) & 1; b.classList.toggle('on', !!on); b.querySelector('b').textContent = on; });
      $('#rN', st).style.left = `calc(${100 * k / 256}% - 2px)`;
      $('#rD', st).textContent = hideDec ? '???' : k + (R.id === 'bits' ? '' : ' · ' + f3(k));
      $('#rL', st).classList.toggle('on', k < 128); $('#rM', st).classList.toggle('on', k >= 128 && k < 154); $('#rH', st).classList.toggle('on', k >= 154);
    };
    const tap = (i) => { if (over) return; k ^= 1 << i; sfx('flip'); set(); if (!R.fire) checkAuto(); };
    $$('.bit', st).forEach((b) => b.addEventListener('pointerdown', (e) => { e.preventDefault(); tap(+b.dataset.i); }));
    const key = (e) => { if (e.key >= '1' && e.key <= '8') tap(8 - +e.key); else if ((e.key === 'Enter' || e.key === ' ') && R.fire) { e.preventDefault(); fire(); } };
    document.addEventListener('keydown', key);
    $('#rF', st).addEventListener('pointerdown', (e) => { e.preventDefault(); fire(); });
    // ---- targets
    const CTX = [  // [state to set up, frames to get there, ask, want next state, check(k)]
      [2, 'dd', 'CONFIRM THE DRONE', 3, (x) => x >= 154], [2, 'dd', 'BREAK THE CHAIN · but stay out of LOW', 0, (x) => x >= 128 && x < 154],
      [3, 'ddd', 'KEEP THE ALERT · without a HIT', 3, (x) => x >= 128 && x < 154], [3, 'ddd', 'START CLEARING THE ALERT', 4, (x) => x < 128],
      [4, 'dddq', 'CLEAR THE ALERT', 0, (x) => x < 128], [4, 'dddq', 'BRING THE ALERT BACK', 3, (x) => x >= 128], [1, 'd', 'ADVANCE TO HIT2', 2, (x) => x >= 154],
      [1, 'd', 'RESET TO IDLE', 0, (x) => x < 154]];
    let ctxOrder = [];
    function next() {
      n++; const G = $('#rG', st); G.className = 'target';
      if (R.id === 'bits') {
        const pool = n <= 3 ? [128, 64, 32, 16, 8, 4, 2, 1] : n <= 6 ? [3, 5, 10, 12, 24, 48, 96, 160, 192, 129] : [154, 77, 141, 179, 200, 99, 127, 233, 85, 170, 255, 153, 42, 207];
        let v; do { v = pool[Math.floor(Math.random() * pool.length)]; } while (v === k || (tgt && v === tgt.v));
        if (n === 7) v = 154;
        hideDec = n >= 9;
        tgt = { v, ok: (x) => x === v };
        G.innerHTML = `<b>MAKE ${v}</b><span class="h">${v === 154 ? 'the HIT threshold: 154/256 = 0.602' : n <= 3 ? 'one bit is enough' : hideDec ? 'expert: no readout!' : 'binary: ' + '•'.repeat(8)}</span>`;
      } else if (R.id === 'bands') {
        const T = [['HIT', (x) => x >= 154, 'any byte ≥ 154'], ['LOW', (x) => x < 128, 'any byte < 128'], ['MIDDLE', (x) => x >= 128 && x < 154, '128 to 153'],
          ['THE SMALLEST HIT', (x) => x === 154, 'exactly at the threshold'], ['THE LARGEST LOW', (x) => x === 127, 'just under 0.500'], ['THE LARGEST NON-HIT', (x) => x === 153, '0.598: so close!']];
        const t = n <= 3 ? T[(n - 1) % 3] : T[Math.floor(Math.random() * T.length)];
        tgt = { ok: t[1], name: t[0] }; G.innerHTML = `<b>${t[0]}</b><span class="h">${t[2]}</span>`;
      } else {
        if (!ctxOrder.length) ctxOrder = CTX.slice().sort(() => Math.random() - 0.5);
        const c = ctxOrder.pop(); SIM.reset(); for (const ch of c[1]) SIM.clock(1, FRAMES[ch].k);
        tgt = { c, ok: c[4] };
        G.innerHTML = `<div class="ctx">${NAMES.map((nm, i) => `<span class="${i === c[0] ? 'on' + (i >= 3 ? ' a' : i ? ' w' : '') : ''}">${nm}</span>`).join('')}</div><b>${c[2]}</b><span class="h">chip is in ${NAMES[c[0]]} ${CODES[c[0]]} · want → ${NAMES[c[3]]} ${CODES[c[3]]}</span>`;
      }
    }
    function good(el) {
      combo = Math.min(5, combo + 1); const p = 20 * combo; score += p; if (combo >= 5) ach('combo5');
      popAt(el, '+' + p); sfx('ok'); $('#rG', st).classList.add('good'); $('#rS', st).textContent = score; meter(); if (combo >= 2) comboPop(combo);
    }
    const meter = () => { $('#rC', st).innerHTML = [1, 2, 3, 4, 5].map((i) => `<i class="${i <= combo ? 'on' : ''}"></i>`).join(''); };
    function bad(why) { combo = 0; meter(); sfx('bad'); const G = $('#rG', st); G.classList.add('bad'); shake(G); popAt(G, '✘', true); if (why) G.querySelector('.h').innerHTML = why; }
    function checkAuto() { if (tgt && tgt.ok(k)) { if (tgt.v === 154) ach('sniper'); good($('#rG', st)); timers.push(setTimeout(next, 350)); tgt = null; } }
    let lock = false;
    function fire() {
      if (over || lock || !tgt) return; lock = true; sfx('clock');
      if (R.id === 'bands') {
        if (tgt.ok(k)) { if (k === 154) ach('sniper'); good($('#rG', st)); timers.push(setTimeout(() => { lock = false; next(); }, 450)); }
        else { bad(`${byteTxt(k)} is ${k >= 154 ? 'HIT' : k < 128 ? 'LOW' : 'MIDDLE'}`); timers.push(setTimeout(() => { lock = false; }, 600)); }
        return;
      }
      const c = tgt.c, before = c[0]; const q = SIM.clock(1, k); const s = ST_OF_CODE[q.st];
      const G = $('#rG', st); const spans = $$('.ctx span', G);
      spans.forEach((e, i) => e.className = i === s ? 'on' + (i >= 3 ? ' a' : i ? ' w' : '') : '');
      if (s === c[3]) { good(G); G.querySelector('.h').innerHTML = `${NAMES[before]} → <b>${NAMES[s]}</b> with ${byteTxt(k)}`; timers.push(setTimeout(() => { lock = false; next(); }, 900)); }
      else { bad(`${byteTxt(k)} took ${NAMES[before]} → ${NAMES[s]}, not ${NAMES[c[3]]}`); timers.push(setTimeout(() => { lock = false; next(); }, 1600)); }
    }
    // timer
    const tick = () => {
      if (over) return; const now = performance.now(); left -= (now - lastT) / 1000; lastT = now;
      const t = $('#rT', st); if (!t) return; t.style.width = Math.max(0, 100 * left / R.T) + '%'; t.classList.toggle('lo', left < 10);
      if (left <= 0) { over = true; return end(); } requestAnimationFrame(tick);
    };
    function end() {
      sfx('alarm'); const stars = score >= R.th[2] ? 3 : score >= R.th[1] ? 2 : score >= R.th[0] ? 1 : 0;
      if (!stars) { const G = $('#rG', st); G.className = 'target bad'; G.innerHTML = `<b>TIME! ${score} PTS</b><span class="h">Need ${R.th[0]} for a star. Tap to try again.</span>`; G.onclick = () => api.win && startLevel(CUR.world, CUR.idx); return; }
      api.win({ stars, pts: score, title: 'TIME!', note: `${score} points · stars at ${R.th.join(' / ')}`, lesson: R.lesson });
    }
    set(); next(); meter(); requestAnimationFrame(tick);
    return () => { over = true; timers.forEach(clearTimeout); document.removeEventListener('keydown', key); };
  } };
}
WORLDS.push({ id: 'rush', name: 'BINARY RUSH', desc: 'Flip the 8 bits of STEREON\'s score byte against the clock. Hit numbers, hit thresholds, then steer the verified chip simulation.',
  realTxt: 'SCORE BYTE + VERIFIED CHIP SIMULATION', color: '#ffb020', color2: '#ff6b1a', levels: RUSH.map(rushLevel) });
