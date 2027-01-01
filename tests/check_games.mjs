// Structure and syntax check for the self-contained game pages.
//   node tests/check_games.mjs
import { readFileSync } from 'node:fs';
import vm from 'node:vm';

const dir = new URL('../games/', import.meta.url);
let failed = 0;
const report = (ok, text) => { failed += !ok; console.log(ok ? 'PASS' : 'FAIL', text); };
for (const page of ['play_the_logic.html', 'arcade.html']) {
  const html = readFileSync(new URL(page, dir), 'utf8');
  const scripts = [...html.matchAll(/<script(?![^>]*(?:src=|json))[^>]*>([\s\S]*?)<\/script>/g)].map(m => m[1]);
  let ok = scripts.length > 0;
  for (const s of scripts) { try { new vm.Script(s); } catch (e) { ok = false; console.log(' ', e.message); } }
  report(ok, `${page}: ${scripts.length} inline script(s) parse`);
  const external = [...html.matchAll(/(?:src|href)=["'](https?:[^"']+)/g)].map(m => m[1]);
  report(external.length === 0, `${page}: no external dependencies`);
}
const ptl = readFileSync(new URL('play_the_logic.html', dir), 'utf8');
const worlds = [...ptl.matchAll(/WORLDS\.push\(/g)].length;
report(worlds === 5, `PLAY THE LOGIC defines ${worlds} worlds`);
process.exit(failed ? 1 : 0);
