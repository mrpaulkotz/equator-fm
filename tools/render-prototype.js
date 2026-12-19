// Render the prototype's own sounds offline (Chromium's Web Audio), to compare with the firmware's host render.
//   node tools/render-prototype.js [note] [steps]     (needs Playwright with Chromium)
// For each Pad and Voices variation: per 50 ms, the level (rms x 32768) / zero crossings a second.
// The prototype's script sits in a block, so a copy gets a hook (window.__voice) before its closing brace.
const fs = require('fs'), os = require('os'), path = require('path');
const { chromium } = require('playwright');
const note = +(process.argv[2] || 57), steps = +(process.argv[3] || 20);
const src = fs.readFileSync(path.join(__dirname, '..', 'prototype', 'index.html'), 'utf8');
const i = src.lastIndexOf('}\n</script>');
const hook = 'window.__voice=(k,v,ln,note,steps,vel,ctx)=>{A=ctx;chains=null;NB=null;sound=true;inst[0]=k;ivar[0]=v;' +
  'song.tempo=120;voice(0,ln,0,note,steps,vel)};window.__name=(k,v)=>INSTR[k].n+" "+INSTR[k].vars[v];\n';
const tmp = path.join(fs.mkdtempSync(path.join(os.tmpdir(), 'proto-')), 'index.html');
fs.writeFileSync(tmp, src.slice(0, i) + hook + src.slice(i));
(async () => {
  const b = await chromium.launch(), p = await b.newPage();
  await p.goto('file://' + tmp);
  const out = await p.evaluate(async ([note, steps]) => {
    const r = [];
    for (const k of [4, 5]) for (let v = 0; v < 4; v++) {
      const ctx = new OfflineAudioContext(1, 44100 * 3, 44100);
      __voice(k, v, 'Notes', note, steps, 78, ctx);       // (78: Neutral)
      const d = (await ctx.startRendering()).getChannelData(0), sl = [];
      for (let w = 0; w < 60; w++) {
        let s = 0, z = 0;
        for (let j = w * 2205; j < w * 2205 + 2205; j++) { s += d[j] * d[j]; if (j && d[j - 1] < 0 && d[j] >= 0) z++; }
        sl.push(Math.round(Math.sqrt(s / 2205) * 32768) + '/' + z * 20);
      }
      r.push(__name(k, v) + ': ' + sl.join(' '));
    }
    return r;
  }, [note, steps]);
  console.log(out.join('\n'));
  await b.close();
})();
