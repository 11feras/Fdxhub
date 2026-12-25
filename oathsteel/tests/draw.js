// draws dumped screens with the real fonts; usage: node draw.js a.json b.json ... (writes .png next to them)
const fs = require('fs'), path = require('path');
const { chromium } = require('playwright');
const F = path.join(__dirname, 'node_modules/@fontsource/'); // npm i @fontsource/montserrat @fontsource/eb-garamond
const b64 = f => fs.readFileSync(F + f).toString('base64');
const face = (n, w, f) => `@font-face{font-family:${n};font-weight:${w};src:url(data:font/woff2;base64,${b64(f)})}`;
const css = face('Mont', 500, 'montserrat/files/montserrat-latin-500-normal.woff2') + face('Mont', 700, 'montserrat/files/montserrat-latin-700-normal.woff2') + face('Gara', 500, 'eb-garamond/files/eb-garamond-latin-500-normal.woff2') + face('Gara', 700, 'eb-garamond/files/eb-garamond-latin-700-normal.woff2');
const c = (r, a) => `rgba(${r[0]},${r[1]},${r[2]},${a.toFixed(3)})`;
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;');
function rich(s) { return s.replace(/<font color="([^"]+)">/g, '<span style="color:$1">').replace(/<\/font>/g, '</span>').replace(/<br\s*\/?>/g, '<br>'); }
function node(n, px, py) {
  let st = `left:${n.x - px}px;top:${n.y - py}px;width:${n.w}px;height:${n.h}px;z-index:${n.z};`;
  if (n.rot) st += `transform:rotate(${n.rot}deg);`;
  if (n.corner) st += `border-radius:${n.corner}px;`;
  if (n.clip) st += 'overflow:hidden;';
  if (n.bg) {
    if (n.grad) {
      const g = n.grad, at = (list, t, mix) => { for (let i = 1; i < list.length; i++) if (t <= list[i][0]) { const a = list[i - 1], b = list[i], u = (t - a[0]) / Math.max(1e-6, b[0] - a[0]); return mix(a[1], b[1], u); } return list[list.length - 1][1]; };
      const ts = [...new Set([...g.tr.map(k => k[0]), ...g.co.map(k => k[0]), 0, .5, 1])].sort((a, b) => a - b);
      const stops = ts.map(t => { const a = at(g.tr, t, (a, b, u) => a + (b - a) * u), q = at(g.co, t, (a, b, u) => a.map((v, i) => v + (b[i] - v) * u)); return c(n.bg.map((v, i) => v * q[i] / 255), n.ba * a) + ` ${t * 100}%`; });
      st += `background:linear-gradient(${g.rot + 90}deg,${stops.join(',')});`;
    } else st += `background:${c(n.bg, n.ba)};`;
  }
  if (n.stroke && n.stroke[2] > 0.01) st += `box-shadow:0 0 0 ${n.stroke[1]}px ${c(n.stroke[0], n.stroke[2])};`;
  if (n.pic) {
    const u = `url(data:image/png;base64,${fs.readFileSync(path.join(__dirname, 'shots/pics', n.pic + '.png')).toString('base64')})`;
    st += `background:${u} 0 0/100% 100%,${c(n.tint, 1)};background-blend-mode:multiply;-webkit-mask:${u} 0 0/100% 100%;opacity:${n.pa.toFixed(3)};`;
  }
  let t = '';
  if (n.text) {
    const x = n.text, jc = { Left: 'flex-start', Center: 'center', Right: 'flex-end' }[x.x], ai = { Top: 'flex-start', Center: 'center', Bottom: 'flex-end' }[x.y];
    const sh = x.stroke > 0.05 ? `text-shadow:${[[-1, -1], [1, -1], [-1, 1], [1, 1]].map(([a, b]) => `${a}px ${b}px 0 rgba(0,0,0,${(x.stroke * .8).toFixed(2)})`).join(',')};` : '';
    t = `<div class="t" style="justify-content:${jc};align-items:${ai}"><div style="font:${x.bold ? 700 : 500} ${x.size * (x.serif ? 1.0 : 0.94)}px/1.16 ${x.serif ? 'Gara' : 'Mont'};color:${c(x.color, x.a)};text-align:${x.x.toLowerCase()};white-space:${x.wrap ? 'pre-wrap' : 'pre'};${sh}">${x.rich ? rich(x.s) : esc(x.s)}</div></div>`;
  }
  return `<div class="n" style="${st}">${t}${(Array.isArray(n.kids) ? n.kids : []).map(k => node(k, n.x, n.y)).join('')}</div>`;
}
(async () => {
  const b = await chromium.launch();
  for (const f of process.argv.slice(2)) {
    const d = JSON.parse(fs.readFileSync(f, 'utf8'));
    const p = await b.newPage({ viewport: { width: d.w, height: d.h }, deviceScaleFactor: 1 });
    const bgf = f.replace(/\.json$/, '.bg.png');
    const bg = fs.existsSync(bgf) ? `url(data:image/png;base64,${fs.readFileSync(bgf).toString('base64')}) center/cover` : 'linear-gradient(#5d4a58,#8d6357 45%,#5b4440 55%,#3c3030)';
    let world = '';
    if (d.world && d.world.limbs && !fs.existsSync(bgf)) {
      const L = d.world.limbs.map(a => `<line x1="${a[0]}" y1="${a[1]}" x2="${a[2]}" y2="${a[3]}" stroke="#1b1512" stroke-width="${a[4] + 3}" stroke-linecap="round"/><line x1="${a[0]}" y1="${a[1]}" x2="${a[2]}" y2="${a[3]}" stroke="rgb(${a[5].map(v => Math.round(v * .8))})" stroke-width="${a[4]}" stroke-linecap="round"/>`).join('');
      const ring = Array.isArray(d.world.ring) ? d.world.ring.map(q => q.map(v => v.toFixed(0)).join(',')).join(' ') : '';
      world = `<svg style="position:absolute;inset:0" width="${d.w}" height="${d.h}"><rect x="0" y="${d.world.horizon}" width="${d.w}" height="${d.h}" fill="#57463f"/><polyline points="${ring}" fill="none" stroke="#8d7a63" stroke-width="3"/>${L}</svg>`;
    }
    await p.setContent(`<style>${css}*{margin:0;box-sizing:border-box}body{width:${d.w}px;height:${d.h}px;overflow:hidden;background:${bg}}.n{position:absolute;isolation:isolate}.t{position:absolute;inset:0;display:flex}</style>${world}${d.tree.map(n => node(n, 0, 0)).join('')}`);
    await p.evaluate(() => document.fonts.ready);
    await p.screenshot({ path: f.replace(/\.json$/, '.png') });
    await p.close();
  }
  await b.close();
})();
