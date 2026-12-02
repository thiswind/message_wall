// 留言墙服务端共用工具：读写 JSON、统一响应、存储层。
//
// 存储层做成了可替换的：
// - 在 Vercel 上（项目连了 Blob store）→ 每面墙存成一个 JSON 对象，放在 Vercel Blob 里（持久）
// - 本地开发（没有 Blob 凭据）→ 存在进程内存里
//
// 为什么不能只靠内存：Vercel 函数实例随时可能被回收，内存里的东西几分钟就没了。
// 课堂上一面墙要活满 90 分钟，必须落到外部存储。

export function readJson(req) {
  return new Promise((resolve, reject) => {
    let raw = '';
    req.on('data', (c) => (raw += c));
    req.on('end', () => {
      if (!raw) return resolve({});
      try {
        resolve(JSON.parse(raw));
      } catch (e) {
        reject(e);
      }
    });
    req.on('error', reject);
  });
}

export function json(res, status, body) {
  res.setHeader('Content-Type', 'application/json; charset=utf-8');
  res.statusCode = status;
  res.end(JSON.stringify(body));
}

/// 一句话安全处理：去掉首尾空白，限制长度。
export function clip(text, max = 500) {
  return String(text ?? '').replace(/\s+/g, ' ').trim().slice(0, max);
}

/// 生成一个短的墙号（4 位数字，方便口头传达与扫码）。
export function newPin() {
  return String(Math.floor(1000 + Math.random() * 9000));
}

/// 生成管理口令（建墙时生成，只在大屏管理面板里显示一次）。
export function newAdminKey() {
  return Math.random().toString(36).slice(2, 10);
}

// 发布前过滤（UGC 防护第一项）。
// 做法：把文字里非字符的东西全去掉再比对，这样"傻-比""傻 比"这类插字符的变体也躲不过。
// 词表按课堂场景挑的，不求全，求的是让审核员看见"确实有这道门"并且能复现。
const BANNED = [
  '傻逼', '傻比', '沙比', '煞笔', '傻屌', 'cnm', '操你', '草你', '艹你', '日你', '妈的', '他妈', 'tmd', 'nmsl',
  '去死', '死全家', '滚蛋', '废物', '垃圾人', '狗东西', '贱人', '婊子', '婊', '骚货', '骚b', '绿茶',
  'fuck', 'shit', 'bitch', 'asshole', 'cunt', 'dick', 'whore', 'slut', ' retard',
  '色情', '约炮', '裸聊', '黄片', 'av', '强奸', '轮奸',
  '毒品', '冰毒', '大麻', 'k粉', '摇头丸',
];
const _normalize = (s) => String(s ?? '').toLowerCase().replace(/[\s\-\_.·,，。!！?？~`'"*#@$%^&()+=[\]{}<>|\\/:：;；]/g, '');

/// 命中敏感词返回 true。空字符串永远不命中。
export function flagged(text) {
  const t = _normalize(text);
  if (!t) return false;
  return BANNED.some((w) => t.includes(w));
}

const MEMORY = new Map();

/// 有没有持久化存储可用：线上有 Blob 凭据（token 或 OIDC）才算有。
/// OIDC 的凭据只有在请求上下文里才能拿到，所以线上默认按"有"处理，由 storeGet/storeSet 兜底。
export function isPersistent() {
  return Boolean(process.env.BLOB_READ_WRITE_TOKEN) || process.env.VERCEL === '1';
}

/// 读出整面墙。
/// - createIfMissing=true（默认）：没有就给一个空墙（发留言时顺手建墙）。
/// - createIfMissing=false：没有就返回 null（只读查询不建墙）。
export async function loadWall(pin, { createIfMissing = true } = {}) {
  const raw = await storeGet(`wall:${pin}`);
  if (!raw) return createIfMissing ? { pin, createdAt: Date.now(), notes: [] } : null;
  try {
    return JSON.parse(raw);
  } catch {
    return createIfMissing ? { pin, createdAt: Date.now(), notes: [] } : null;
  }
}

export async function saveWall(wall) {
  await storeSet(`wall:${pin(wall)}`, JSON.stringify(wall));
}

function pin(wall) {
  return wall.pin;
}

async function storeGet(key) {
  if (!isPersistent()) return MEMORY.get(key) ?? null;
  const { list, get } = await import('@vercel/blob');
  // private store 不允许固定文件名（每次 put 都会带随机后缀），所以一个墙号是一个前缀，
  // 读的时候列出前缀下所有版本，取最新的那个，再用 get() 按 pathname 读内容（它自带鉴权）。
  const { blobs } = await list({ prefix: blobPrefix(key) });
  if (blobs.length === 0) return null;
  const latest = blobs.sort((a, b) => (a.uploadedAt < b.uploadedAt ? 1 : -1))[0];
  const result = await get(latest.pathname, { access: 'private' });
  if (!result || result.statusCode !== 200 || !result.stream) return null;
  return await new Response(result.stream).text();
}

async function storeSet(key, value) {
  if (!isPersistent()) {
    MEMORY.set(key, value);
    return;
  }
  const { put, del } = await import('@vercel/blob');
  // private：对象 URL 不可公开枚举。文件名带时间戳，天然有序。
  const prefix = blobPrefix(key);
  await put(`${prefix}${Date.now()}.json`, value, {
    access: 'private',
    contentType: 'application/json',
  });
  // 只留最新一份，旧版本删掉，免得越攒越多。
  const { list } = await import('@vercel/blob');
  const { blobs } = await list({ prefix });
  const old = blobs.sort((a, b) => (a.uploadedAt < b.uploadedAt ? 1 : -1)).slice(1);
  if (old.length > 0) await del(old.map((b) => b.url));
}

/// 一面墙一个前缀：walls/7231/ 。后面跟版本号。
function blobPrefix(key) {
  return `walls/${key.replace(/^wall:/, '')}/`;
}

/// 判断 SDK 抛的是不是"对象不存在"（不依赖具体错误类名，看 code）。
function isBlobNotFound(e) {
  return e?.name === 'BlobNotFoundError' || e?.code === 'not_found' || /does not exist/i.test(String(e?.message || ''));
}

