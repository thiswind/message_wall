// 留言墙的主接口。
//
//   GET  /api/wall                 → 新建一面墙，返回 { pin, joinUrl }
//   GET  /api/wall?pin=1234        → 读这面墙（留言按时间倒序）；墙不存在返回 404，不创建
//   POST /api/wall?pin=1234        → 发一条留言 { nick, text, color }；墙不存在就顺手建
//   POST /api/wall?pin=1234&like=备注id → 给某条留言点赞
import { readJson, json, clip, newPin, loadWall, saveWall } from './_lib.js';

export default async function handler(req, res) {
  try {
    return await handle(req, res);
  } catch (e) {
    // 把异常原文带回去，方便排查；线上稳定后可以改成只记日志。
    return json(res, 500, { error: '服务器内部错误', detail: String(e?.message || e), stack: String(e?.stack || '').split('\n').slice(0, 3) });
  }
}

async function handle(req, res) {
  if (req.method === 'OPTIONS') return json(res, 204, {});
  const { searchParams } = new URL(req.url, `http://${req.headers.host || 'localhost'}`);
  const pin = (searchParams.get('pin') || '').replace(/\D/g, '').slice(0, 4);

  if (req.method === 'GET') {
    if (!pin) {
      // 新建一面墙
      const wallPin = newPin();
      const wall = { pin: wallPin, createdAt: Date.now(), notes: [] };
      await saveWall(wall);
      return json(res, 200, { pin: wallPin, joinUrl: joinUrl(req, wallPin) });
    }
    // 读墙是只读操作：不存在的墙返回 404，不要顺手创建。
    const wall = await loadWall(pin, { createIfMissing: false });
    if (!wall) return json(res, 404, { error: 'wall not found' });
    return json(res, 200, { wall });
  }

  if (req.method === 'POST') {
    if (!pin) return json(res, 400, { error: '缺少墙号' });
    const wall = await loadWall(pin);
    const body = await readJson(req);
    const likeId = searchParams.get('like');
    if (likeId) {
      const note = wall.notes.find((n) => n.id === likeId);
      if (note) note.likes = (note.likes || 0) + 1;
      await saveWall(wall);
      return json(res, 200, { wall });
    }
    const text = clip(body.text, 300);
    if (!text) return json(res, 400, { error: '留言不能为空' });
    wall.notes.push({
      id: `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`,
      nick: clip(body.nick, 12) || '同学',
      color: String(body.color || '').slice(0, 7),
      text,
      likes: 0,
      at: Date.now(),
    });
    // 一面墙最多留 200 条，老的先掉。
    if (wall.notes.length > 200) wall.notes = wall.notes.slice(-200);
    await saveWall(wall);
    return json(res, 200, { wall });
  }

  return json(res, 405, { error: '只接受 GET 与 POST' });
}

function joinUrl(req, pin) {
  const host = req.headers['x-forwarded-host'] || req.headers.host || 'localhost';
  const proto = req.headers['x-forwarded-proto'] || 'http';
  return `${proto}://${host}/?pin=${pin}`;
}
