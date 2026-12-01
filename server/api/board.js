// 大屏页面：投影用。显示加入二维码，读 wall 数据并实时刷新。
import QRCode from 'qrcode';

export default async function handler(req, res) {
  const { searchParams } = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const pin = (searchParams.get('pin') || '').replace(/\D/g, '').slice(0, 4);
  const host = req.headers['x-forwarded-host'] || req.headers.host || 'localhost';
  const proto = req.headers['x-forwarded-proto'] || 'http';
  const joinUrl = pin ? `${proto}://${host}/?pin=${pin}` : '';
  const qr = joinUrl
    ? await QRCode.toString(joinUrl, { type: 'svg', margin: 0, color: { dark: '#2B2420', light: '#0000' } })
    : '';
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.statusCode = 200;
  res.end(renderBoard(pin, qr));
}

function renderBoard(pin, qr) {
  return `<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<title>留言墙 ${pin}</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  :root { --paper:#F3EDE2; --ink:#1F1B17; --muted:#7A7066; --accent:#E8853D; }
  * { box-sizing:border-box; }
  body { margin:0; font-family:-apple-system,"PingFang SC","Noto Sans SC",sans-serif;
         background:var(--paper); color:var(--ink); min-height:100vh; }
  header { display:flex; align-items:center; justify-content:space-between; gap:24px; padding:28px 40px 16px; }
  .title { display:flex; align-items:baseline; gap:20px; }
  h1 { font-size:40px; margin:0; }
  .pin { font-size:22px; color:var(--muted); }
  .pin b { color:var(--accent); font-size:36px; letter-spacing:6px; }
  .join { display:flex; align-items:center; gap:14px; font-size:15px; color:var(--muted); line-height:1.4; }
  .qr { width:112px; height:112px; background:#fff; border-radius:12px; padding:8px; box-shadow:0 2px 10px rgba(0,0,0,.08); }
  .qr svg { width:100%; height:100%; display:block; }
  #grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(320px,1fr)); gap:20px; padding:24px 40px 60px; }
  .note { background:#fff; border-radius:16px; padding:22px; box-shadow:0 2px 10px rgba(0,0,0,.06);
          border-top:6px solid var(--accent); animation:pop .35s cubic-bezier(.2,.9,.3,1.2); }
  .note .who { font-size:15px; color:var(--muted); display:flex; justify-content:space-between; }
  .note .who b { color:var(--ink); }
  .note .txt { font-size:22px; line-height:1.5; margin:12px 0 8px; word-break:break-word; }
  .note .likes { font-size:15px; color:var(--accent); font-weight:600; }
  .empty { color:var(--muted); font-size:18px; padding:60px; text-align:center; grid-column:1/-1; }
  @keyframes pop { from { transform:scale(.92) translateY(8px); opacity:0 } to { transform:none; opacity:1 } }
</style></head>
<body>
  <header>
    <div class="title"><h1>留言墙</h1><span class="pin">墙号 <b>${pin}</b></span></div>
    <div class="join"><div class="qr">${qr}</div><span>扫码加入<br>或输入墙号</span></div>
  </header>
  <div id="grid"><div class="empty">等人来留言</div></div>
<script>
const PIN = ${JSON.stringify(pin)};
const COLORS = ['#E8853D','#3FA796','#E05B5B','#5B7FE0','#B36BC9','#D9A521'];
let seen = new Set();
async function tick() {
  try {
    const r = await fetch('/api/wall?pin=' + PIN);
    const d = await r.json();
    const notes = (d.wall && d.wall.notes) || [];
    const grid = document.getElementById('grid');
    if (!notes.length) { grid.innerHTML = '<div class="empty">等人来留言</div>'; return; }
    // 新留言插到最前面，并只在数量变化时重绘（避免动画反复）。
    const sig = notes.map(n => n.id + ':' + (n.likes||0)).join('|');
    if (sig !== window.__sig) {
      window.__sig = sig;
      grid.innerHTML = notes.slice().reverse().map(n => {
        const c = /^#[0-9a-fA-F]{6}$/.test(n.color) ? n.color : '#E8853D';
        return '<div class="note" style="border-top-color:' + c + '">' +
          '<div class="who"><b>' + esc(n.nick) + '</b><span>' + ago(n.at) + '</span></div>' +
          '<div class="txt">' + esc(n.text) + '</div>' +
          '<div class="likes">♥ ' + (n.likes||0) + '</div></div>';
      }).join('');
    }
  } catch (e) { /* 网络抖动就下一轮再试 */ }
}
function esc(s) { return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])); }
function ago(t) { const s = Math.max(1, Math.round((Date.now()-t)/1000)); if (s<60) return s+' 秒前'; const m=Math.round(s/60); return m+' 分钟前'; }
tick(); setInterval(tick, 2500);
</script></body></html>`;
}
