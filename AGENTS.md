# AGENTS.md — 超级单词（Super Word）协作指南

本文件面向在本仓库工作的编码代理与协作者。

## 项目简介

「超级单词」是面向单词学习与英文精读的 Web 工具，使用 **MoonBit** + **Rabbita 0.18**（Warren 工具链）开发，浏览器端为纯前端应用，状态持久化到 `localStorage`，生成式功能通过本地代理接入 OpenAI 兼容 LLM。

功能范围见 `plan.md`（项目需求，非必要不要修改）与 `README.md`（使用文档）。

## 技术栈与关键版本

- MoonBit 工具链：`moon`（core 1.0.0-rc2 或兼容版本）
- `moonbit-community/rabbita@0.18.0`；构建/开发工具 `warren`（`moon install moonbit-community/warren`）
- 浏览器端必须使用 JS backend（`preferred_target = "js"`，`supported_targets = "js"`）
- Node.js 18+ 用于 `server/proxy.mjs`（零依赖本地代理 + 静态服务器）

## 目录与职责

- `lib/`：纯逻辑（可跨后端编译、可单测），无 DOM/FFI。
  - `model.mbt` 数据模型与词库操作；`srs.mbt` SM-2 复习调度；`text.mbt` 分词/段落/导入解析；`llm.mbt` 请求与响应解析；`prompts.mbt` 提示词；`quiz.mbt` 自测出题；`stats.mbt` 统计与日期；`seed.mbt` 首次启动示例数据。
  - 测试文件 `lib/lib_test.mbt`。
- `main/`：Rabbita 浏览器应用。
  - `state.mbt`：`Model`/`Msg`/`Page` 与初始状态；`update.mbt`：reducer 与持久化；`ffi.mbt`：localStorage/时间/文件选择/确认框 JS FFI；`dict.mbt`：内置词典加载查询。
  - `view_*.mbt` 各功能页面；`widgets.mbt` 通用视图组件；`view_root.mbt` 布局/导航/查词弹层与 `app()`。
- `public/`：静态资源（`index.html`、`styles.css`、`favicon.svg`、`assets/dict.json`）。
- `server/proxy.mjs`：同源静态服务 + `POST /api/chat` LLM 代理（处理 CORS）。
- `scripts/build_dict.py`：由 ECDICT 生成 `public/assets/dict.json`。
- 构建产物 `dist/`、`_build/`、`target/`、`.mooncakes/` 不入库。

## 常用命令

```sh
# 格式与类型检查
moon fmt
moon check --target js

# 单元测试（默认后端与 JS 后端）
moon test
moon test --target js

# 构建前端
warren build --browser-entry main --public-dir public --dist dist

# 开发预览（默认 4300 端口；联调 LLM 时同时启动 proxy 并在设置页填 http://localhost:8787/api/chat）
warren dev --browser-entry main

# 运行生产静态服务 + LLM 代理（默认 8787）
node server/proxy.mjs
```

## 编码约定

- 严格使用 Rabbita 0.18 的新 API：`@rabbita.create_state_with_init`、`Val[Html]`、`Emit[Msg]`、`Cmd`、`@rabbita.attempt`/`effect`/`batch`，HTML 用 `@html` 命名参数 DSL。不要混用旧版 Rabbit-TEA API（`@rabbita.init`、`Html[Msg]`、`Cmd[Msg]` 等）。
- `Model` 必须可比较（`#derive(Eq)`），`update` 返回 `(Model, Cmd)`；纯逻辑尽量放进 `lib/` 并补充单元测试。
- 所有持久化数据位于 `Model.data : PersistedState`，仅当 `data` 变化时才追加保存 Cmd；本地存储键为 `superword:state:v1`，修改结构时注意向后兼容（反序列化失败时回退到默认状态）。
- 浏览器直连厂商 LLM 存在 CORS 限制，所有 LLM 请求统一发往可配置代理（默认 `/api/chat`）；调用 LLM 后必须先用 `@lib.parse_chat_response` 提取 `choices[0].message.content` 再解析业务 JSON。
- 中文界面文案；新增样式写在 `public/styles.css`，使用现有 CSS 变量与组件类。
- 不把 API Key 或任何密钥硬编码进仓库；密钥只存在浏览器 `localStorage`。
- 不修改 `plan.md`，除非用户明确要求。

## 变更后验证

完成任意代码变更后至少执行：

```sh
moon check --target js
moon test
```

涉及前端行为/构建时再执行：

```sh
warren build --browser-entry main --public-dir public --dist dist
```

## Git 提交规范（重要）

- **每完成一个独立任务（新功能、Bug 修复、文档更新、重构等）都要立即执行 `git commit`**，不要把多个已完成任务长期积压在工作区。
- 提交前检查 `git status` 与 `git diff`，只暂存本次任务相关文件；不要提交 `dist/`、`_build/`、`target/`、`.mooncakes/`、`node_modules/` 等生成物。
- 提交信息使用清晰的类型前缀与中文/英文简述，例如：
  - `feat: 新增阅读树分支折叠`
  - `fix: 修复掌握度更新被覆盖的问题`
  - `docs: 更新 README 运行说明`
- 本项目为单人开发：**直接在 `main` 分支上开发并提交**，不需要新建功能分支，也不需要提 PR；保持 `main` 为唯一长期开发分支。
- 除非用户明确要求，不要执行 `git push` 或强制推送。
