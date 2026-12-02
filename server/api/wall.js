// 留言墙的主接口。
//
//   GET  /api/wall                          → 新建一面墙，返回 { pin, joinUrl }
//   GET  /api/wall?pin=1234                 → 读这面墙（留言按时间倒序）；墙不存在返回 404，不创建
//   POST /api/wall?pin=1234                 → 发一条留言 { nick, text, color, uid }
//   POST /api/wall?pin=1234&like=留言id      → 给某条留言点赞
//   POST /api/wall?pin=1234&report=留言id    → 举报一条留言；同一面墙累计 3 次自动隐藏
//   POST /api/wall?pin=1234&remove=留言id    → 删除一条留言（大屏管理面板用，需带管理口令）
//
// 用户生成内容（UGC）的四项防护（App Store 审核指南 1.2）：
//   1. 发布前过滤     → flagged() 在服务端再查一遍，命中就不入库
//   2. 举报机制       → report 参数 + 自动隐藏 + 管理面板可删
//   3. 屏蔽用户       → 每条留言带发布者的匿名 uid，App 端按 uid 本地屏蔽
//   4. 联系信息       → App 关于页 + 大屏页脚的邮箱
import { readJson, json, clip, newPin, newAdminKey, loadWall, saveWall, flagged } from './_lib.js';

const REPORTS_TO_HIDE = 3;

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
      // 新建一面墙。管理口令随响应给建墙的人（通常是老师），之后不再明文出现在任何公开接口里。
      const wallPin = newPin();
      const adminKey = newAdminKey();
      const wall = { pin: wallPin, createdAt: Date.now(), notes: [], reports: [], adminKey };
      await saveWall(wall);
      return json(res, 200, { pin: wallPin, joinUrl: joinUrl(req, wallPin), adminKey });
    }
    // 读墙是只读操作：不存在的墙返回 404，不要顺手创建。
    const wall = await loadWall(pin, { createIfMissing: false });
    if (!wall) return json(res, 404, { error: 'wall not found' });
    // 带对管理口令的请求拿到完整数据（含被隐藏的留言），大屏管理面板用。
    const adminKey = searchParams.get('admin');
    if (adminKey && adminKey === wall.adminKey) return json(res, 200, { wall: adminWall(wall) });
    return json(res, 200, { wall: publicWall(wall) });
  }

  if (req.method === 'POST') {
    if (!pin) return json(res, 400, { error: '缺少墙号' });
    const wall = await loadWall(pin);
    wall.reports = Array.isArray(wall.reports) ? wall.reports : [];
    const body = await readJson(req);

    const likeId = searchParams.get('like');
    if (likeId) {
      const note = wall.notes.find((n) => n.id === likeId && !n.hidden);
      if (note) note.likes = (note.likes || 0) + 1;
      await saveWall(wall);
      return json(res, 200, { wall: publicWall(wall) });
    }

    const reportId = searchParams.get('report');
    if (reportId) {
      const note = wall.notes.find((n) => n.id === reportId);
      if (!note) return json(res, 404, { error: '留言不存在' });
      // 同一个人对同一条留言只算一次举报。
      const reporter = clip(body.uid, 24) || 'anon';
      if (!wall.reports.some((r) => r.noteId === reportId && r.by === reporter)) {
        wall.reports.push({ noteId: reportId, by: reporter, at: Date.now() });
        const count = wall.reports.filter((r) => r.noteId === reportId).length;
        if (count >= REPORTS_TO_HIDE) note.hidden = true;
      }
      await saveWall(wall);
      return json(res, 200, { wall: publicWall(wall) });
    }

    const removeId = searchParams.get('remove');
    if (removeId) {
      // 删除是管理动作：要有这面墙的管理口令（建墙时生成，只在大屏管理面板里显示）。
      if (body.adminKey !== wall.adminKey) return json(res, 403, { error: '口令不对' });
      wall.notes = wall.notes.filter((n) => n.id !== removeId);
      wall.reports = wall.reports.filter((r) => r.noteId !== removeId);
      await saveWall(wall);
      return json(res, 200, { wall: publicWall(wall) });
    }

    const text = clip(body.text, 300);
    if (!text) return json(res, 400, { error: '留言不能为空' });
    if (flagged(text)) return json(res, 422, { error: '这条留言发不出去，换一种说法试试' });
    wall.notes.push({
      id: `${Date.now().toString(36)}${Math.random().toString(36).slice(2, 6)}`,
      uid: clip(body.uid, 24) || 'anon',
      nick: clip(body.nick, 12) || '同学',
      color: String(body.color || '').slice(0, 7),
      text,
      likes: 0,
      at: Date.now(),
    });
    // 一面墙最多留 200 条，老的先掉。
    if (wall.notes.length > 200) wall.notes = wall.notes.slice(-200);
    await saveWall(wall);
    return json(res, 200, { wall: publicWall(wall) });
  }

  return json(res, 405, { error: '只接受 GET 与 POST' });
}

/// 给客户端看的墙：隐藏的留言不出去，管理口令也不出去。
/// reports 保留（不带举报人），让大屏管理面板能看见"哪些留言被举报过几次"。
function publicWall(wall) {
  return {
    pin: wall.pin,
    createdAt: wall.createdAt,
    notes: wall.notes.filter((n) => !n.hidden),
    reports: reportCounts(wall),
  };
}

/// 给管理面板看的墙：什么都有，但口令本身不出去（口令是请求方自己带来的）。
/// 每条留言带 reports 计数，面板上直接显示"被举报 N 次"。
function adminWall(wall) {
  const counts = reportCounts(wall);
  return {
    pin: wall.pin,
    createdAt: wall.createdAt,
    notes: wall.notes.map((n) => ({ ...n, reports: counts[n.id] || 0 })),
  };
}

function reportCounts(wall) {
  return (wall.reports || []).reduce((m, r) => ((m[r.noteId] = (m[r.noteId] || 0) + 1), m), {});
}

function joinUrl(req, pin) {
  const host = req.headers['x-forwarded-host'] || req.headers.host || 'localhost';
  const proto = req.headers['x-forwarded-proto'] || 'http';
  return `${proto}://${host}/?pin=${pin}`;
}
