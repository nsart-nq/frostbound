// Usage: node shot.js <dir> <out.png> [waitMs] [keys...]
const { chromium } = require('playwright');
const http = require('http'); const fs = require('fs'); const path = require('path');
const dir = process.argv[2], out = process.argv[3], wait = +(process.argv[4] || 8000);
const keys = process.argv.slice(5);
const types = {'.html':'text/html','.js':'application/javascript','.wasm':'application/wasm','.png':'image/png','.bin':'application/octet-stream','.pck':'application/octet-stream'};
const srv = http.createServer((req, res) => { const f = path.join(dir, decodeURIComponent(req.url.split('?')[0]).replace(/^\/$/, '/index.html'));
  fs.readFile(f, (e, d) => { if (e) { res.writeHead(404); res.end(); return; } res.writeHead(200, {'Content-Type': types[path.extname(f)] || 'application/octet-stream'}); res.end(d); }); });
srv.listen(+(process.env.PORT || 8765), async () => {
  const b = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader', '--ignore-gpu-blocklist'] });
  const p = await b.newPage({ viewport: { width: +(process.env.W || 1280), height: +(process.env.H || 720) } });
  p.on('console', m => console.log('[console]', m.text().slice(0, 300)));
  p.on('pageerror', e => console.log('[pageerror]', e.message));
  await p.goto('http://localhost:' + (process.env.PORT || 8765) + '/index.html' + (process.env.HASH ? '#' + process.env.HASH : ''));
  await p.waitForTimeout(wait);
  for (const k of keys) {
    if (k.startsWith('wait:')) { await p.waitForTimeout(+k.slice(5)); continue; }
    if (k.startsWith('shot:')) { await p.screenshot({ path: k.slice(5) }); continue; }
    if (k.startsWith('hold:')) { const [_, key, ms] = k.split(':'); await p.keyboard.down(key); await p.waitForTimeout(+ms); await p.keyboard.up(key); continue; }
    if (k.startsWith('mouse:')) { const [_, dx, dy] = k.split(':'); await p.mouse.move(640, 360); await p.mouse.move(640 + +dx, 360 + +dy, {steps: 5}); continue; }
    if (k === 'click') { await p.mouse.click(640, 360); continue; }
    await p.keyboard.press(k); await p.waitForTimeout(300);
  }
  await p.screenshot({ path: out });
  await b.close(); srv.close();
});
