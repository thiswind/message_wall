// 大屏页面：投影用。显示加入二维码，读 wall 数据并实时刷新。
//
//   /?pin=1234              → 投影大屏（公开）
//   /?pin=1234&admin=口令    → 管理面板：看见被举报的留言、能删除（UGC 举报的"及时处理"环节）
import QRCode from 'qrcode';

export default async function handler(req, res) {
  const { searchParams } = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const pin = (searchParams.get('pin') || '').replace(/\D/g, '').slice(0, 4);
  const adminKey = (searchParams.get('admin') || '').replace(/[^a-z0-9]/gi, '').slice(0, 16);
  const host = req.headers['x-forwarded-host'] || req.headers.host || 'localhost';
  const proto = req.headers['x-forwarded-proto'] || 'http';
  const joinUrl = pin ? `${proto}://${host}/?pin=${pin}` : '';
  const qr = joinUrl
    ? await QRCode.toString(joinUrl, { type: 'svg', margin: 0, color: { dark: '#2B2420', light: '#0000' } })
    : '';
  res.setHeader('Content-Type', 'text/html; charset=utf-8');
  res.statusCode = 200;
  res.end(renderBoard(pin, qr, adminKey));
}

const CONTACT = 'thiswind@vip.qq.com';

function renderBoard(pin, qr, adminKey) {
  const isAdmin = Boolean(adminKey);
  return `<!doctype html>
<html lang="zh-CN"><head><meta charset="utf-8">
<title>留言墙 ${pin}${isAdmin ? ' · 管理' : ''}</title>
<meta name="viewport" content="width=device-width, initial-scale=1">
<style>
  :root { --paper:#F3EDE2; --ink:#1F1B17; --muted:#7A7066; --accent:#E8853D; --danger:#C4442A; --wash:#FBEFE9; }
  * { box-sizing:border-box; }
  body { margin:0; font-family:-apple-system,"PingFang SC","Noto Sans SC",sans-serif;
         background:var(--paper); color:var(--ink); min-height:100vh; display:flex; flex-direction:column; }
  header { display:flex; align-items:center; justify-content:space-between; gap:24px; padding:28px 40px 16px; }
  .title { display:flex; align-items:baseline; gap:20px; }
  h1 { font-size:40px; margin:0; }
  .pin { font-size:22px; color:var(--muted); }
  .pin b { color:var(--accent); font-size:36px; letter-spacing:6px; }
  .badge { font-size:14px; background:var(--ink); color:var(--paper); padding:4px 10px; border-radius:999px; margin-left:12px; vertical-align:middle; }
  .join { display:flex; align-items:center; gap:14px; font-size:15px; color:var(--muted); line-height:1.4; }
  .qr { width:112px; height:112px; background:#fff; border-radius:12px; padding:8px; box-shadow:0 2px 10px rgba(0,0,0,.08); }
  .qr svg { width:100%; height:100%; display:block; }
  #grid { display:grid; grid-template-columns:repeat(auto-fill,minmax(320px,1fr)); gap:20px; padding:24px 40px 40px; flex:1; }
  .note { background:#fff; border-radius:16px; padding:22px; box-shadow:0 2px 10px rgba(0,0,0,.06);
          border-top:6px solid var(--accent); animation:pop .35s cubic-bezier(.2,.9,.3,1.2); position:relative; }
  .note.hidden { opacity:.55; border-top-color:var(--danger); }
  .note .who { font-size:15px; color:var(--muted); display:flex; flex-wrap:wrap; align-items:center; gap:6px 12px; }
  .note .who b { color:var(--ink); white-space:nowrap; }
  .note .who .meta { display:flex; align-items:center; gap:8px; margin-left:auto; white-space:nowrap; }
  body.admin .note .who .meta { padding-right:92px; }
  .note .txt { font-size:22px; line-height:1.5; margin:12px 0 8px; word-break:break-word; }
  .note .likes { font-size:15px; color:var(--accent); font-weight:600; }
  .note .flags { display:inline-block; font-size:13px; color:var(--danger); background:var(--wash); padding:2px 8px; border-radius:999px; white-space:nowrap; }
  .note .del { position:absolute; top:14px; right:14px; border:1px solid var(--danger); color:var(--danger); background:#fff;
               border-radius:8px; padding:4px 10px; font-size:13px; cursor:pointer; }
  .note .del:hover { background:var(--danger); color:#fff; }
  .empty { color:var(--muted); font-size:18px; padding:60px; text-align:center; grid-column:1/-1; }
  footer { padding:14px 40px 22px; font-size:13px; color:var(--muted); display:flex; justify-content:space-between; gap:16px; flex-wrap:wrap; }
  footer a { color:inherit; }
  @keyframes pop { from { transform:scale(.92) translateY(8px); opacity:0 } to { transform:none; opacity:1 } }
</style></head>
<body${isAdmin ? ' class="admin"' : ''}>
  <header>
    <div class="title"><h1>留言墙</h1>${isAdmin ? '<span class="badge">管理模式</span>' : ''}<span class="pin">墙号 <b>${pin}</b></span></div>
    <div class="join"><div class="qr">${qr}</div><span>扫码加入<br>或输入墙号</span></div>
  </header>
  <div id="grid"><div class="empty">等人来留言</div></div>
  <footer>
    <span>留言由加入者自行发布。发现不当内容请在 App 里长按留言举报，或写信到 <a href="mailto:${CONTACT}">${CONTACT}</a>。</span>
    ${isAdmin ? '<span>管理面板：被举报 <span id="repcount">0</span> 条</span>' : ''}
  </footer>
<script>
const PIN = ${JSON.stringify(pin)};
const ADMIN = ${JSON.stringify(adminKey)};
const COLORS = ['#E8853D','#3FA796','#E05B5B','#5B7FE0','#B36BC9','#D9A521'];
let seen = new Set();
async function tick() {
  try {
    const url = '/api/wall?pin=' + PIN + (ADMIN ? '&admin=' + ADMIN : '');
    const r = await fetch(url);
    if (r.status === 404 && ADMIN) { document.getElementById('grid').innerHTML = '<div class="empty">管理口令不对</div>'; return; }
    const d = await r.json();
    const notes = (d.wall && d.wall.notes) || [];
    const grid = document.getElementById('grid');
    if (!notes.length) { grid.innerHTML = '<div class="empty">等人来留言</div>'; return; }
    // 新留言插到最前面，并只在数量变化时重绘（避免动画反复）。
    const sig = notes.map(n => n.id + ':' + (n.likes||0) + ':' + (!!n.hidden) + ':' + (n.reports||0)).join('|');
    if (sig !== window.__sig) {
      window.__sig = sig;
      if (ADMIN) {
        const rc = document.getElementById('repcount'); if (rc) rc.textContent = notes.filter(n => n.reports).length;
      }
      grid.innerHTML = notes.slice().reverse().map(n => {
        const c = /^#[0-9a-fA-F]{6}$/.test(n.color) ? n.color : '#E8853D';
        return '<div class="note' + (n.hidden ? ' hidden' : '') + '" style="border-top-color:' + c + '">' +
          (ADMIN ? '<button class="del" data-id="' + esc(n.id) + '">删除</button>' : '') +
          '<div class="who"><b>' + esc(n.nick) + '</b><span class="meta">' + ago(n.at) +
            (n.reports ? ' <span class="flags">被举报 ' + n.reports + ' 次</span>' : '') +
            (n.hidden ? ' <span class="flags">已自动隐藏</span>' : '') + '</span></div>' +
          '<div class="txt">' + esc(n.text) + '</div>' +
          '<div class="likes">♥ ' + (n.likes||0) + '</div></div>';
      }).join('');
      if (ADMIN) grid.querySelectorAll('.del').forEach(b => b.onclick = () => removeNote(b.dataset.id));
    }
  } catch (e) { /* 网络抖动就下一轮再试 */ }
}
async function removeNote(id) {
  if (!confirm('删除这条留言？删了就找不回来。')) return;
  await fetch('/api/wall?pin=' + PIN + '&remove=' + id, {
    method: 'POST', headers: {'Content-Type': 'application/json'}, body: JSON.stringify({ adminKey: ADMIN })
  });
  window.__sig = ''; tick();
}
function esc(s) { return String(s).replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])); }
function ago(t) { const s = Math.max(1, Math.round((Date.now()-t)/1000)); if (s<60) return s+' 秒前'; const m=Math.round(s/60); return m+' 分钟前'; }
tick(); setInterval(tick, 2500);
</script></body></html>`;
}
