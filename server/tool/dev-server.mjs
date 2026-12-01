// 本地开发服务器：不依赖 Vercel CLI，直接加载 api/ 下的函数。
// 用法：node tool/dev-server.mjs [端口]
import http from 'node:http';
import { pathToFileURL } from 'node:url';
import path from 'node:path';

const root = path.resolve(path.dirname(new URL(import.meta.url).pathname), '..');
const port = Number(process.argv[2] || 5301);
const funcs = {
  wall: (await import(pathToFileURL(path.join(root, 'api/wall.js')).href)).default,
  board: (await import(pathToFileURL(path.join(root, 'api/board.js')).href)).default,
};

http
  .createServer(async (req, res) => {
    const url = new URL(req.url, `http://${req.headers.host}`);
    try {
      // 与 vercel.json 的 rewrites 一致：/ 与 /board 都是大屏页。
      if (url.pathname === '/' || url.pathname === '/board') {
        req.url = `/api/board${url.search}`;
        return await funcs.board(req, res);
      }
      if (url.pathname === '/api/wall') return await funcs.wall(req, res);
      if (url.pathname === '/api/board') return await funcs.board(req, res);
      res.statusCode = 404;
      res.setHeader('Content-Type', 'application/json');
      res.end(JSON.stringify({ error: '没有这个接口' }));
    } catch (e) {
      res.statusCode = 500;
      res.end(JSON.stringify({ error: String(e && e.message ? e.message : e) }));
    }
  })
  .listen(port, () => console.log(`dev server on http://127.0.0.1:${port}`));
