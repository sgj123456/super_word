#!/usr/bin/env node
// 超级单词 Super Word — 本地代理 + 静态文件服务器（零依赖，Node 18+）
//
// 用法：
//   node server/proxy.mjs
// 环境变量（可选）：
//   PORT=8787  LLM_BASE_URL=https://api.openai.com/v1  LLM_API_KEY=sk-...  LLM_MODEL=gpt-4o-mini
//   STATIC_DIR=./dist
//
// 端点：
//   POST /api/chat   把请求转发到 ${baseUrl}/chat/completions（OpenAI 兼容接口）
//   GET  /api/health 返回服务与默认配置状态
//   其余 GET 请求    托管 dist/ 下的静态文件

import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const PORT = Number(process.env.PORT || 8787);
const STATIC_DIR = path.resolve(
  process.env.STATIC_DIR || path.join(__dirname, "..", "dist"),
);
const ENV_BASE_URL = process.env.LLM_BASE_URL || "";
const ENV_API_KEY = process.env.LLM_API_KEY || "";
const ENV_MODEL = process.env.LLM_MODEL || "";

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".css": "text/css; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".svg": "image/svg+xml",
  ".png": "image/png",
  ".jpg": "image/jpeg",
  ".jpeg": "image/jpeg",
  ".ico": "image/x-icon",
  ".txt": "text/plain; charset=utf-8",
  ".md": "text/markdown; charset=utf-8",
  ".wasm": "application/wasm",
};

function setCors(res) {
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization");
  res.setHeader("Access-Control-Max-Age", "600");
}

function sendJson(res, status, obj) {
  const body = JSON.stringify(obj);
  res.writeHead(status, {
    "Content-Type": "application/json; charset=utf-8",
    "Content-Length": Buffer.byteLength(body),
  });
  res.end(body);
}

function readBody(req, limitBytes = 8 * 1024 * 1024) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let total = 0;
    req.on("data", (chunk) => {
      total += chunk.length;
      if (total > limitBytes) {
        reject(new Error("request body too large"));
        req.destroy();
        return;
      }
      chunks.push(chunk);
    });
    req.on("end", () => resolve(Buffer.concat(chunks).toString("utf8")));
    req.on("error", reject);
  });
}

async function handleChat(req, res) {
  let payload;
  try {
    const raw = await readBody(req);
    payload = raw ? JSON.parse(raw) : {};
  } catch (err) {
    sendJson(res, 400, { error: { message: `请求不是合法 JSON：${err.message}` } });
    return;
  }

  const baseUrl = String(payload.baseUrl || ENV_BASE_URL || "").trim();
  const apiKey = String(payload.apiKey || ENV_API_KEY || "").trim();
  const model = String(payload.model || ENV_MODEL || "").trim();
  const messages = payload.messages;

  if (!baseUrl) {
    sendJson(res, 400, {
      error: { message: "缺少 API Base URL。请在设置页填写，或设置 LLM_BASE_URL 环境变量。" },
    });
    return;
  }
  if (!apiKey) {
    sendJson(res, 400, {
      error: { message: "缺少 API Key。请在设置页填写，或设置 LLM_API_KEY 环境变量。" },
    });
    return;
  }
  if (!model) {
    sendJson(res, 400, {
      error: { message: "缺少模型名称。请在设置页填写，或设置 LLM_MODEL 环境变量。" },
    });
    return;
  }
  if (!Array.isArray(messages) || messages.length === 0) {
    sendJson(res, 400, { error: { message: "缺少 messages 数组。" } });
    return;
  }

  const target = `${baseUrl.replace(/\/+$/, "")}/chat/completions`;
  const upstreamBody = {
    model,
    messages,
    temperature:
      typeof payload.temperature === "number" ? payload.temperature : 0.7,
    stream: false,
  };

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 180000);
  try {
    const upstream = await fetch(target, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify(upstreamBody),
      signal: controller.signal,
    });
    const text = await upstream.text();
    const contentType = upstream.headers.get("content-type") || "application/json; charset=utf-8";
    res.writeHead(upstream.status, {
      "Content-Type": contentType,
      "Content-Length": Buffer.byteLength(text),
    });
    res.end(text);
  } catch (err) {
    const reason = err && err.name === "AbortError" ? "上游请求超时" : String(err && err.message ? err.message : err);
    sendJson(res, 502, { error: { message: `转发到 LLM 失败：${reason}` } });
  } finally {
    clearTimeout(timer);
  }
}

function handleStatic(req, res) {
  if (req.method !== "GET" && req.method !== "HEAD") {
    sendJson(res, 405, { error: { message: "Method Not Allowed" } });
    return;
  }
  let pathname;
  try {
    pathname = decodeURIComponent(new URL(req.url, "http://localhost").pathname);
  } catch {
    sendJson(res, 400, { error: { message: "Bad Request" } });
    return;
  }
  if (pathname === "/") pathname = "/index.html";
  const resolved = path.resolve(STATIC_DIR, "." + pathname);
  if (!resolved.startsWith(STATIC_DIR + path.sep) && resolved !== STATIC_DIR) {
    sendJson(res, 403, { error: { message: "Forbidden" } });
    return;
  }
  fs.stat(resolved, (err, stat) => {
    if (err || !stat.isFile()) {
      sendJson(res, 404, { error: { message: "Not Found" } });
      return;
    }
    const ext = path.extname(resolved).toLowerCase();
    res.writeHead(200, {
      "Content-Type": MIME[ext] || "application/octet-stream",
      "Content-Length": stat.size,
      "Cache-Control": [".html", ".js", ".css"].includes(ext) ? "no-cache" : "public, max-age=3600",
    });
    if (req.method === "HEAD") {
      res.end();
      return;
    }
    fs.createReadStream(resolved).pipe(res);
  });
}

const server = http.createServer((req, res) => {
  setCors(res);
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    res.end();
    return;
  }
  const url = new URL(req.url || "/", "http://localhost");
  if (url.pathname === "/api/chat") {
    if (req.method !== "POST") {
      sendJson(res, 405, { error: { message: "Use POST /api/chat" } });
      return;
    }
    handleChat(req, res);
    return;
  }
  if (url.pathname === "/api/health") {
    sendJson(res, 200, {
      ok: true,
      hasEnvBaseUrl: Boolean(ENV_BASE_URL),
      hasEnvApiKey: Boolean(ENV_API_KEY),
      hasEnvModel: Boolean(ENV_MODEL),
      staticDir: STATIC_DIR,
      staticDirExists: fs.existsSync(STATIC_DIR),
    });
    return;
  }
  handleStatic(req, res);
});

server.listen(PORT, () => {
  console.log(`[super-word] 服务已启动: http://localhost:${PORT}`);
  console.log(`[super-word] 静态目录: ${STATIC_DIR}${fs.existsSync(STATIC_DIR) ? "" : " (尚未构建，请先运行 warren build)"}`);
  console.log(`[super-word] LLM 代理端点: POST http://localhost:${PORT}/api/chat`);
});
