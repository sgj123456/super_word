# 超级单词 · Super Word

面向单词学习与英文精读的辅助工具，使用 **MoonBit** 和 **[Rabbita](https://github.com/moonbit-community/rabbita)** 0.18 构建，浏览器端为纯前端应用（localStorage 持久化），生成式功能通过可配置的 OpenAI 兼容 LLM 接口提供。

## 功能

- **自定义词库与生词本**：新建/删除词库；粘贴或选择 `.txt/.csv` 文件批量导入词表（支持 `word` / `word,释义` / `word,音标,释义`、Tab 分隔、双引号包裹的 CSV 字段与释义内逗号）；缺失释义自动从内置词典补全；词条搜索、掌握度筛选、排序（字母/最近添加/掌握度/到期时间）、分页、切换掌握度、内联编辑释义/音标、删除；内置生词本，首次启动带示例词库与示例文章。
- **间隔重复复习（SRS）**：SM-2 变体调度；到期复习词 + 可配置的每日新词上限；支持每日复习目标进度；卡片式显示答案与四档评分（忘记 / 困难 / 良好 / 简单）；自动更新 ease、间隔、到期时间与遗忘次数；记录每日复习日志。
- **查词与掌握程度**：顶栏全局查词，阅读段落/短文/阅读树内点击任意英文单词即时弹出查词面板；显示音标与中文释义；标记「生词 / 眼熟 / 熟悉 / 掌握」；一键加入生词本；对内置词典未收录的词可调用 LLM 查询释义。
- **自测练习与学习统计**：可选择出题范围（全部词条 / 任意词库 / 生词本）与题量（5 / 10 / 20 题），随机生成四选一题（英→中 / 中→英混排），答完即时判分并展示解析；答错后可一键「只练错题」（重排选项生成错题重练题组）或把错题单词加入生词本；统计页展示词条总数、已掌握数、连续学习天数、累计正确率、到期复习数、待学新词、掌握度分布、今日目标进度、未来 7 天到期预测、近 14 天复习量柱状图、自测与阅读理解成绩记录。
- **单词发音与快捷键**：查词弹层、复习卡片与词条列表提供 🔊 发音按钮（浏览器 Web Speech API `speechSynthesis`，无需联网或额外音频文件）；发音失败时顶栏下方会给出具体原因（例如系统缺少语音引擎），可手动关闭；复习页支持空格/回车揭示答案或开始一轮，数字 `1-4` 评分（忘记 / 困难 / 良好 / 简单），`Esc` 关闭查词弹层，输入框聚焦时自动忽略快捷键。
- **数据备份与恢复**：设置页可一键导出包含词库、复习进度、学习日志、文档、短文记录、阅读树、LLM 设置与偏好的 JSON 备份，并可从备份文件恢复（导入前有确认提示，结构损坏时给出错误提示）。
- **主题与偏好**：支持浅色 / 深色主题切换并持久化；每日学习目标与新词上限可在设置页调整，并在复习页、统计页与侧边栏显示完成进度。
- **选词生成英文短文**：输入/快速选择目标单词、主题与长度，调用 LLM 生成包含目标单词的英文短文和中文翻译；目标词高亮且仍可点击查词；结果可加入阅读文档、继续生成阅读理解题，并保存生成历史。
- **电子书英文解析**：粘贴文本或上传 `.txt/.md` 文件导入文档，按空行分段；段落内每个英文单词可点击即时查词/加生词本/标记掌握度，并自动标出生词本单词与今日到期复习词；支持逐段调用 LLM 翻译并缓存译文。
- **阅读理解题生成**：基于整篇文档或单个段落调用 LLM 生成四选一阅读理解选择题，含解析；支持在短文结果中直接生成；成绩自动记录。
- **无限展开阅读树**：从段落或单词创建根节点，对任意节点点击「衍生分支」，LLM 会结合祖先上下文与选中内容生成下一层英文段落（附中文翻译）；支持任意层级展开、折叠、删除子树、多棵阅读树切换；整棵树持久化，并支持将当前阅读树导出为 Markdown 文件。

## 功能联动与学习闭环

各功能以「词条学习」为核心形成闭环：`阅读/查词发现生词 → 加入生词本/词库 → 间隔重复复习 → 自测检验 → 回到阅读复现 → 统计反馈并引导下一步`。

- 生词本与今日到期词在**阅读解析、生成短文、阅读树**三处统一高亮，点词即可查词、加生词本或标记掌握度。
- 查词弹层可一键「加入生词本」「加入阅读树」「用此词生成短文」；阅读段落可「加入阅读树」「生成阅读题」「用本文词汇自测」；短文结果可「加入阅读文档」「生成阅读理解题」。
- 自测支持错题重练与错题词加入生词本；复习完成后引导去自测巩固；统计页的到期数、掌握度分布与内容概览可直接点击跳转到复习、词库筛选或对应页面。

详细入口见 [使用说明 · 功能联动与学习闭环](USAGE.md#5-功能联动与学习闭环)。

## 快速开始

前置：已安装 MoonBit 工具链（含 `moon`）、Node.js 18+（用于本地代理/静态服务）。

```sh
# 1. 首次安装 Warren（Rabbita 官方脚手架/构建工具）
moon install moonbit-community/warren

# 2. 构建前端（生成 dist/，包含 index.js、styles.css、assets/dict.json 等）
warren build --browser-entry main --public-dir public --dist dist

# 3. 启动本地静态服务 + LLM 代理（默认 http://localhost:8787）
node server/proxy.mjs
```

打开 <http://localhost:8787> 即可使用。应用所有数据（词库、复习进度、文档、阅读树、设置）保存在浏览器 `localStorage` 的 `superword:state:v1` 键下；每日学习计划与主题偏好保存在 `superword:prefs:v1` 键下。

各功能页面的操作步骤、导入格式、快捷键与常见问题见 [使用说明](USAGE.md)；项目需求清单见 [plan.md](plan.md)。

### 开发模式

```sh
warren dev --browser-entry main
```

Warren 会在本地开发端口（默认 4300）提供热更新预览。开发模式下如需联调 LLM，可同时运行 `node server/proxy.mjs`（8787 端口，已带 CORS 响应头），并在应用「LLM 与设置」页把**代理地址**改为 `http://localhost:8787/api/chat`；正式构建使用默认同源地址 `/api/chat` 即可。

## 配置 LLM

进入「LLM 与设置」页填写并保存：

| 字段 | 说明 |
| --- | --- |
| 代理地址 | 默认 `/api/chat`，由 `server/proxy.mjs` 提供 |
| API Base URL | OpenAI 兼容接口前缀，如 `https://api.openai.com/v1`、`https://api.deepseek.com/v1`、`http://localhost:11434/v1`（Ollama） |
| API Key | 你的密钥；只保存在浏览器 localStorage，并随请求发往你填写/部署的代理 |
| 模型名称 | 如 `gpt-4o-mini`、`deepseek-chat`、`qwen-plus` 等支持 `/chat/completions` 的模型 |
| Temperature | 0–2，默认 0.7 |

### 为什么需要本地代理

浏览器的 `fetch` 直接请求多数厂商 API 会被 CORS 拦截。`server/proxy.mjs`（零依赖，仅使用 Node 内置模块）在同一个进程内：

- 托管 `dist/` 静态文件（`GET /`、`/index.js`、`/assets/dict.json` 等）；
- 提供 `POST /api/chat`：把请求体中的 `baseUrl / apiKey / model / messages / temperature` 转发为 `${baseUrl}/chat/completions` 的 OpenAI 兼容请求（`Authorization: Bearer <apiKey>`），并原样回传上游状态码与响应；
- 提供 `GET /api/health`，并处理 CORS 预检（`OPTIONS`）。

可选环境变量：

```sh
PORT=8787 \
LLM_BASE_URL=https://api.openai.com/v1 \
LLM_API_KEY=sk-... \
LLM_MODEL=gpt-4o-mini \
STATIC_DIR=./dist \
node server/proxy.mjs
```

> 应用设置页要求填写完整的 Base URL / API Key / 模型后才会发起 LLM 请求；环境变量是代理在请求未携带对应字段时使用的服务端默认值（便于直接用 curl 或其他客户端调用 `/api/chat`）。

未配置 LLM 时不影响离线功能（词库、复习、查词、自测、统计、阅读解析、阅读树手动浏览等）；生成短文、阅读题、阅读树衍生、段落翻译与 LLM 查词会提示先完成设置。

## 内置词典

`public/assets/dict.json` 是打包进静态资源的精简英汉词典（15,000 个常用词，含音标与中文释义，约 1.3 MB），离线可用，用于查词与导入词表时自动补全。

数据来源：开源项目 [ECDICT](https://github.com/skywind3000/ECDICT)（MIT License），通过 `scripts/build_dict.py` 按词频与考试标签筛选并精简生成：

```sh
# 下载 ECDICT CSV 到临时目录（勿直接将下载文件放入仓库）
curl -sL -o /tmp/ecdict.csv https://raw.githubusercontent.com/skywind3000/ECDICT/master/ecdict.csv

# 以隔离模式运行生成脚本
python3 -I scripts/build_dict.py /tmp/ecdict.csv public/assets/dict.json 15000
```

脚本仅挑选纯字母小写单词、按 Oxford/Collins/考试标签/词频排序，将释义压缩为单行短释义并规范化音标，降低资源体积。

## 项目结构

```
moon.mod                     # MoonBit 模块定义（依赖 moonbit-community/rabbita@0.18.0）
AGENTS.md                    # 协作指南与提交规范
plan.md                      # 项目需求与目标
README.md                    # 项目介绍、搭建与配置
USAGE.md                     # 完整使用说明与常见问题
LICENSE                      # MIT 许可证
lib/                         # 纯逻辑层（支持多后端，可单元测试）
  model.mbt                  # 可 JSON 序列化的数据模型与词库操作
  srs.mbt                    # SM-2 变体调度、复习队列
  text.mbt                   # 分词、单词规范化、段落切分、词表导入解析
  llm.mbt                    # 聊天请求/响应解析、容错 JSON 抽取、各类结果解码
  prompts.mbt                # 短文/阅读题/阅读树/翻译/释义提示词
  quiz.mbt                   # 自测四选一题生成
  stats.mbt                  # 日期工具、复习日志、连续打卡、掌握度分布
  seed.mbt                   # 首次启动示例词库/文章/阅读树
  prefs.mbt                  # 偏好设置：每日目标、新词上限、主题（容错 JSON 解析）
  backup.mbt                 # 数据备份导出与解析校验
  tree_md.mbt                # 阅读树 Markdown 导出
  lib_test.mbt               # 单元测试
main/                        # 浏览器入口与 Rabbita UI（JS backend）
  main.mbt                   # 挂载应用
  state.mbt                  # Model / Msg / Page 与初始状态
  update.mbt                 # reducer：消息处理、LLM 调用、自动保存
  ffi.mbt                    # localStorage、时间、文件选择、确认框 JS FFI
  dict.mbt                   # 词典加载与查询
  widgets.mbt                # 通用 UI 小组件与题目渲染
  view_root.mbt              # 布局、侧边栏、顶栏、全局查词弹层
  view_*.mbt                 # 各功能页面
public/                      # 静态资源（index.html、styles.css、favicon.svg、assets/dict.json）
server/proxy.mjs             # 本地 LLM 代理 + 静态服务器（Node 零依赖）
scripts/build_dict.py        # ECDICT → dict.json 生成脚本
dist/                        # warren build 产物（已 gitignore）
```

技术要点：

- Rabbita 0.18 增量式 API：`@rabbita.create_state_with_init`、`Val[Html]`、`Emit[Msg]`、`Cmd`、`@rabbita.attempt` / `@rabbita.effect` / `@rabbita.batch`，HTML 使用 `@html` 的命名参数 DSL。
- LLM 请求经 `@http.post(proxy_url).with_json(body).expect_text(...)` 异步发出；结果统一先 `parse_chat_response` 取出 `choices[0].message.content`，再用容错解析器剥离 Markdown 代码块并匹配最外层 JSON。
- 数据变更自动触发异步保存：仅当 `Model.data`（持久化子结构）与旧值不同时追加保存 Cmd。
- 文件读取通过 `Promise::wait` 与 `@rabbita.attempt` 桥接 JS `File.text()`。

## 测试与验证

```sh
# 纯逻辑单元测试（默认后端与 JS 后端均可）
moon test
moon test --target js

# 类型检查与格式化
moon check
moon fmt
```

已通过浏览器端到端验证（Chromium headless + CDP），覆盖：首页与词典加载、全局查词/生词本/掌握度/LLM 查词、词库导入（粘贴与文件上传）、词条编辑/搜索/排序/分页、设置保存与校验、每日目标与自定义新词上限、深色主题切换与偏好持久化、单词发音、键盘快捷键、备份导出与导入恢复、阅读文档导入/点词查词/生词与到期词标记/段落翻译/阅读题生成与作答、短文生成与高亮/转阅读文档/生成题目、阅读树创建/多层衍生/折叠/Markdown 导出、间隔复习评分与日志、自测范围与题量选择/计分、统计图表/目标进度/未来 7 天到期预测，以及 mock LLM 服务和错误提示。

## 注意

- 生成内容质量与可用性取决于所配置的 LLM 模型与接口兼容性；应用要求模型遵循 JSON 输出提示，解析器对代码块围栏和额外说明文本做了容错。
- 发音依赖操作系统提供的语音引擎与音频输出：Windows / macOS 通常开箱可用；Linux 上的 Chromium 需以 `--enable-speech-dispatcher` 启动，并安装 `espeak-ng` 与 PulseAudio 兼容层（Arch 上是 `pipewire-pulse`）。缺少任一项时应用会在界面上提示具体原因，而不是静默失败。
- 如需清空应用数据，可在浏览器开发者工具中删除 `localStorage` 的 `superword:state:v1` 与 `superword:prefs:v1` 键后刷新；更多排查步骤见 [使用说明 · 常见问题](USAGE.md#6-常见问题)。

## 许可证

本项目采用 [MIT License](LICENSE) 开源，可自由使用、修改与分发，请保留版权与许可声明。内置词典数据整理自开源项目 [ECDICT](https://github.com/skywind3000/ECDICT)（MIT License）。
