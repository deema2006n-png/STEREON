/* simcore.js - SIMULATION challenge core: drives the verified 42-gate netlist (final_netlist.json, sha256 0280694d...)
   with SCRIPTED score bytes. Same clocking as the Lab (frame-enable, then hold). Not microphone data. */
function SimCore(E, mod) {
  const NL = new E.Netlist(mod);
  const P = NL.ports;
  let M, R, n = 0;
  const word = (p) => M.word(p, 0);
  const dOf = (portBit) => { const f = NL.ffs.find((x) => x.q === portBit); return M.bit(f.d, 0); };
  const api = {
    NL,
    reset() { M = NL.machine([], {}); R = new E.Reference(); M.clock({ rst: 1, frame: 0 }); M.clock({ rst: 0, frame: 0 }); M.eval({ frame: 0, valid: 0, score: 0 }); n = 0; },
    // combinational view for the NEXT clock edge with this input applied (before the edge)
    peek(valid, k) {
      M.eval({ frame: 1, valid, score: k });
      const dState = P.state.bits.reduce((s, b, i) => s | (dOf(b) << i), 0);
      const dConf = P.confirm.bits.reduce((s, b, i) => s | (dOf(b) << i), 0);
      return { st: word('state'), cf: word('confirm'), alert: word('alert'), hit: M.bit(P.hit.bits[0], 0), low: M.bit(P.low.bits[0], 0), dState, dConf };
    },
    clock(valid, k) {
      M.eval({ frame: 1, valid, score: k });
      M.clock({ frame: 1, valid, score: k }); M.clock({ frame: 0, valid, score: k }); M.eval({ frame: 0, valid, score: k });
      const ref = R.step(!!valid, k) ? 1 : 0; n++;
      return { st: word('state'), cf: word('confirm'), alert: word('alert'), ref, n };
    },
  };
  api.reset();
  return api;
}
if (typeof module !== 'undefined') module.exports = SimCore;
