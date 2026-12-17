///|
/// 设置页面：LLM 与代理配置。
fn view_settings(model : Model, emit : Emit[Msg]) -> Html {
  let cfg = model.data.llm
  let configured = llm_config_ok(cfg)
  let masked_key = if cfg.api_key == "" {
    "未填写"
  } else if cfg.api_key.length() <= 8 {
    "已填写"
  } else {
    "\{cfg.api_key[:4].to_owned()}…\{cfg.api_key[cfg.api_key.length() - 4:].to_owned()}"
  }
  let status_children : Array[Html] = [
    section_head("LLM 配置状态", [
      if configured {
        badge("已配置", "badge-ok")
      } else {
        badge("未配置完整", "badge-warn")
      },
    ]),
    @html.div(class="kv-list", [
      @html.div(class="kv-row", [
        @html.span(class="kv-key", "代理地址"),
        @html.span(class="kv-val", cfg.proxy_url),
      ]),
      @html.div(class="kv-row", [
        @html.span(class="kv-key", "API Base URL"),
        @html.span(class="kv-val", cfg.base_url),
      ]),
      @html.div(class="kv-row", [
        @html.span(class="kv-key", "模型"),
        @html.span(class="kv-val", cfg.model),
      ]),
      @html.div(class="kv-row", [
        @html.span(class="kv-key", "API Key"),
        @html.span(class="kv-val", masked_key),
      ]),
      @html.div(class="kv-row", [
        @html.span(class="kv-key", "Temperature"),
        @html.span(class="kv-val", cfg.temperature.to_string()),
      ]),
    ]),
  ]
  let form_children : Array[Html] = [
    section_head("LLM 接口配置", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(SettingsSave),
        "保存设置",
      ),
    ]),
    @html.div(
      class="muted small-note",
      "用于生成英文短文、阅读理解题、阅读树衍生段落、段落翻译与单词扩展解释。支持任何 OpenAI 兼容的 /chat/completions 接口（OpenAI、DeepSeek、通义千问兼容模式、本地 Ollama / LM Studio 等）。",
    ),
    @html.div(class="form-field", [
      @html.div(class="field-label", "代理地址（Proxy URL）"),
      @html.input(
        class="text-input",
        value=model.form_proxy,
        placeholder="/api/chat",
        on_input=emit.map(s => SettingsProxy(s)),
      ),
      @html.div(
        class="field-hint",
        "默认 /api/chat。浏览器直接调用多数厂商 API 会被 CORS 拦截，因此统一发给本地代理，由代理转发到下面的 Base URL。使用 warren dev 预览时可填 http://localhost:8787/api/chat。",
      ),
    ]),
    @html.div(class="form-field", [
      @html.div(class="field-label", "API Base URL"),
      @html.input(
        class="text-input",
        value=model.form_base_url,
        placeholder="https://api.openai.com/v1",
        on_input=emit.map(s => SettingsBaseUrl(s)),
      ),
      @html.div(
        class="field-hint",
        "OpenAI 兼容接口前缀，代理会自动拼接 /chat/completions。例如 https://api.deepseek.com/v1 或 http://localhost:11434/v1。",
      ),
    ]),
    @html.div(class="form-field", [
      @html.div(class="field-label", "API Key"),
      @html.input(
        class="text-input",
        value=model.form_api_key,
        placeholder="sk-...",
        on_input=emit.map(s => SettingsApiKey(s)),
      ),
      @html.div(
        class="field-hint",
        "仅保存在浏览器 localStorage 中，并随生成请求发给你填写的本地代理。",
      ),
    ]),
    @html.div(class="form-grid", [
      @html.div(class="form-field", [
        @html.div(class="field-label", "模型名称"),
        @html.input(
          class="text-input",
          value=model.form_model,
          placeholder="gpt-4o-mini",
          on_input=emit.map(s => SettingsModel(s)),
        ),
      ]),
      @html.div(class="form-field", [
        @html.div(class="field-label", "Temperature（0 - 2）"),
        @html.input(
          class="text-input",
          value=model.form_temperature,
          placeholder="0.7",
          on_input=emit.map(s => SettingsTemperature(s)),
        ),
      ]),
    ]),
    @html.div(class="row wrap", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(SettingsSave),
        "保存设置",
      ),
    ]),
    ok_line(model.settings_msg),
  ]
  let help_children : Array[Html] = [
    section_head("本地代理启动说明", []),
    @html.div(class="help-steps", [
      @html.div(class="help-step", [
        @html.span(class="step-num", "1"),
        @html.div([
          @html.div(class="step-title", "构建前端"),
          @html.div(
            class="step-desc",
            "在项目根目录执行 warren build --browser-entry main --public-dir public --dist dist，生成 dist/index.js 与静态资源。",
          ),
        ]),
      ]),
      @html.div(class="help-step", [
        @html.span(class="step-num", "2"),
        @html.div([
          @html.div(class="step-title", "启动代理与静态服务"),
          @html.div(
            class="step-desc",
            "执行 node server/proxy.mjs，默认监听 http://localhost:8787，同时托管 dist/ 静态文件并转发 POST /api/chat 到 ${Base URL}/chat/completions。可用 PORT、LLM_BASE_URL、LLM_API_KEY、LLM_MODEL 环境变量设置默认值。",
          ),
        ]),
      ]),
      @html.div(class="help-step", [
        @html.span(class="step-num", "3"),
        @html.div([
          @html.div(class="step-title", "在设置页保存并开始使用"),
          @html.div(
            class="step-desc",
            "填写 API Base URL、API Key 与模型后点击保存。之后在「选词生成短文」「英文阅读解析」「无限阅读树」中使用 LLM 功能。",
          ),
        ]),
      ]),
    ]),
    @html.div(
      class="muted small-note",
      "提示：API Key 只存在当前浏览器 localStorage（key: superword:state:v1），不会上传到除你配置的代理以外的任何服务。",
    ),
  ]
  let plan_children : Array[Html] = [
    section_head("每日学习计划", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(SettingsSavePlan),
        "保存计划",
      ),
    ]),
    @html.div(
      class="muted small-note",
      "每日复习目标用于统计页与复习页的完成进度；每日新词上限控制每次开始一轮复习时加入的新词数量。",
    ),
    @html.div(class="form-grid", [
      @html.div(class="form-field", [
        @html.div(class="field-label", "每日复习目标（词）"),
        @html.input(
          class="text-input",
          value=model.form_daily_goal,
          placeholder="20",
          on_input=emit.map(s => SettingsDailyGoal(s)),
        ),
      ]),
      @html.div(class="form-field", [
        @html.div(class="field-label", "每日新词上限（词）"),
        @html.input(
          class="text-input",
          value=model.form_daily_new,
          placeholder="20",
          on_input=emit.map(s => SettingsDailyNew(s)),
        ),
      ]),
    ]),
    @html.div(class="row wrap", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(SettingsSavePlan),
        "保存计划",
      ),
    ]),
    ok_line(model.plan_msg),
  ]
  let appearance_children : Array[Html] = [
    section_head("外观主题", []),
    @html.div(class="row wrap", [
      chip(
        "☀️ 浅色",
        model.prefs.theme != "dark",
        emit(SetTheme("light")),
      ),
      chip("🌙 深色", model.prefs.theme == "dark", emit(SetTheme("dark"))),
    ]),
    @html.div(
      class="muted small-note",
      "主题偏好保存在浏览器本地，切换后立即生效并在下次打开时保持。",
    ),
  ]
  let backup_children : Array[Html] = [
    section_head("数据备份与恢复", []),
    @html.div(
      class="muted small-note",
      "导出会把词库、复习进度、学习日志、文档、短文记录、阅读树、LLM 设置与偏好打包为 JSON 下载到本地；导入备份会覆盖浏览器中的当前数据，请先确认已保留重要内容。",
    ),
    @html.div(class="row wrap", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(ExportData),
        "⬇ 导出备份",
      ),
      if model.data_loading {
        @html.button(class="btn btn-ghost", disabled=true, "读取备份中…")
      } else {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(ImportDataPick),
          "⬆ 导入备份",
        )
      },
    ]),
    msg_line(model.data_msg),
  ]
  @html.div(class="page-stack", [
    @html.div(class="card", status_children),
    @html.div(class="card", plan_children),
    @html.div(class="card", appearance_children),
    @html.div(class="card", backup_children),
    @html.div(class="card", form_children),
    @html.div(class="card", help_children),
  ])
}
