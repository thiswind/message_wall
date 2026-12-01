#!/usr/bin/env node
// 留言墙服务端部署脚本（直打 Vercel REST API，不依赖 Vercel CLI）
//
//   阶段0 确保项目存在（不存在则创建）
//   阶段1 逐文件 POST /v2/files 上传拿 sha
//   阶段2 POST /v13/deployments 用 sha 引用组成清单，target=production
//   阶段3 轮询到 READY
//   阶段4 把自定义域名绑到项目（已绑则跳过）
//
// 用法（在 server/ 目录下）：
//   VERCEL_TOKEN=... node tool/deploy.mjs
// 环境变量：
//   VERCEL_TOKEN   必填，Vercel 账号 token
//   DEPLOY_PROXY   可选，形如 http://127.0.0.1:6152；api.vercel.com 直连不通时用
//   TEAM_ID        可选，默认 thiswinds-projects 团队
//   DOMAIN         可选，默认 wall.mapp-2026f.dev-learn-hub.me
import fs from 'node:fs';
import path from 'node:path';
import crypto from 'node:crypto';
import { fileURLToPath } from 'node:url';

const PROXY = process.env.DEPLOY_PROXY || '';
if (PROXY) {
  const { ProxyAgent, setGlobalDispatcher } = await import('undici');
  setGlobalDispatcher(new ProxyAgent(PROXY));
  console.log(`via proxy ${PROXY}`);
}

const TOK = process.env.VERCEL_TOKEN;
if (!TOK) { console.error('missing VERCEL_TOKEN'); process.exit(1); }
const TEAM = process.env.TEAM_ID || 'team_W4y6q1ZEt4icpUQ2DB6wto02';
const PROJECT = 'message-wall';
const DOMAIN = process.env.DOMAIN || 'wall.mapp-2026f.dev-learn-hub.me';

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');
const H = { Authorization: `Bearer ${TOK}` };
const q = `?teamId=${TEAM}`;

// 要部署的文件：api/ 下的函数 + vercel.json + package.json
const files = ['vercel.json', 'package.json', ...fs.readdirSync(path.join(ROOT, 'api')).filter(f => f.endsWith('.js')).map(f => `api/${f}`)];
console.log(`files: ${files.join(', ')}`);

async function api(method, url, body, extraHeaders = {}) {
  const res = await fetch(`https://api.vercel.com${url}`, {
    method,
    headers: { ...H, ...extraHeaders },
    body: body === undefined ? undefined : body,
  });
  const data = await res.json().catch(() => ({}));
  return { status: res.status, ok: res.ok, data };
}

// ---- 阶段0：确保项目存在 ----
let { data: proj } = await api('GET', `/v9/projects/${PROJECT}${q}`);
if (proj.error?.code === 'not_found') {
  console.log(`creating project ${PROJECT}`);
  const r = await api('POST', `/v11/projects${q}`, JSON.stringify({ name: PROJECT, framework: null }), { 'Content-Type': 'application/json' });
  if (!r.ok) { console.error('create project failed:', JSON.stringify(r.data).slice(0, 300)); process.exit(1); }
  proj = r.data;
}
console.log(`project ${PROJECT} (${proj.id})`);

// ---- 阶段1：上传文件拿 sha ----
async function uploadOne(f, tries = 3) {
  const data = fs.readFileSync(path.join(ROOT, f));
  const sha = crypto.createHash('sha1').update(data).digest('hex');
  for (let i = 0; i < tries; i++) {
    try {
      const res = await fetch(`https://api.vercel.com/v2/files${q}`, {
        method: 'POST',
        headers: { ...H, 'Content-Type': 'application/octet-stream', 'x-vercel-digest': sha },
        body: data,
      });
      if (!res.ok && res.status !== 409) throw new Error(`${f}: HTTP ${res.status} ${(await res.text()).slice(0, 200)}`);
      return { file: f, sha, size: data.length };
    } catch (e) {
      if (i === tries - 1) throw e;
      await new Promise(r => setTimeout(r, 2000 * (i + 1)));
    }
  }
}
const entries = [];
for (const f of files) entries.push(await uploadOne(f));
console.log(`uploaded ${entries.length} files`);

// ---- 阶段2：建部署 ----
const dep = await api('POST', `/v13/deployments${q}&skipAutoDetectionConfirmation=1`, JSON.stringify({
  name: PROJECT,
  project: PROJECT,
  files: entries.map(({ file, sha, size }) => ({ file, sha, size })),
  target: 'production',
  projectSettings: { framework: null, buildCommand: null, outputDirectory: null, installCommand: 'npm install' },
}), { 'Content-Type': 'application/json' });
if (!dep.ok) { console.error('deploy failed:', JSON.stringify(dep.data).slice(0, 400)); process.exit(1); }
console.log(`deployment ${dep.data.id}`);

// ---- 阶段3：等 READY ----
for (let i = 0; i < 40; i++) {
  await new Promise(r => setTimeout(r, 5000));
  const { data: d } = await api('GET', `/v13/deployments/${dep.data.id}${q}`);
  if (d.readyState === 'READY') { console.log('READY'); break; }
  if (d.readyState === 'ERROR' || d.readyState === 'CANCELED') { console.error(d.readyState, d.errorMessage || ''); process.exit(1); }
  process.stdout.write('.');
}

// ---- 阶段4：绑域名 ----
const { data: dom } = await api('GET', `/v9/projects/${PROJECT}/domains${q}`);
const names = (dom.domains || []).map(d => d.name);
if (names.includes(DOMAIN)) {
  console.log(`domain ${DOMAIN} already attached`);
} else {
  const r = await api('POST', `/v10/projects/${PROJECT}/domains${q}`, JSON.stringify({ name: DOMAIN }), { 'Content-Type': 'application/json' });
  if (!r.ok) { console.error('attach domain failed:', JSON.stringify(r.data).slice(0, 300)); process.exit(1); }
  console.log(`domain ${DOMAIN} attached`);
}

// 生产别名指向本次部署
const { data: latest } = await api('GET', `/v13/deployments/${dep.data.id}${q}`);
console.log(`aliases: ${(latest.alias || []).join(', ') || '(none yet)'}`);
console.log(`https://${DOMAIN}`);
