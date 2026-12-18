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
    @html.div(
      class="muted small-note",
      "用于生成短文、阅读题、阅读树分支、段落翻译与单词解释。支持任何 OpenAI 兼容的 /chat/completions 接口。",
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
        "默认 /api/chat。浏览器直连多数厂商会被 CORS 拦截，因此统一发给本地代理转发。warren dev 预览时填 http://localhost:8787/api/chat。",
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
        "OpenAI 兼容接口前缀，代理会自动拼接 /chat/completions。",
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
        "只保存在浏览器本地，随请求发给你配置的代理。",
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
    @html.div(class="row wrap", [ok_line(model.settings_msg)]),
  ]
  let help_children : Array[Html] = [
    @html.div(class="help-steps", [
      @html.div(class="help-step", [
        @html.span(class="step-num", "1"),
        @html.div([
          @html.div(class="step-title", "构建前端"),
          @html.div(
            class="step-desc",
            "warren build --browser-entry main --public-dir public --dist dist",
          ),
        ]),
      ]),
      @html.div(class="help-step", [
        @html.span(class="step-num", "2"),
        @html.div([
          @html.div(class="step-title", "启动代理与静态服务"),
          @html.div(
            class="step-desc",
            "node server/proxy.mjs（默认 :8787）。可用 PORT、LLM_BASE_URL、LLM_API_KEY、LLM_MODEL 设默认值。",
          ),
        ]),
      ]),
      @html.div(class="help-step", [
        @html.span(class="step-num", "3"),
        @html.div([
          @html.div(class="step-title", "保存后开始使用"),
          @html.div(
            class="step-desc",
            "上方的 Base URL、API Key 与模型保存后，短文、阅读题、阅读树与释义功能即可使用。",
          ),
        ]),
      ]),
    ]),
  ]
  let plan_children : Array[Html] = [
    section_head("每日学习计划", []),
    @html.div(
      class="muted small-note",
      "目标用于统计页与复习页的进度；新词上限控制每次开始一轮复习时加入的新词数量。",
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
      chip("浅色", model.prefs.theme != "dark", emit(SetTheme("light"))),
      chip("深色", model.prefs.theme == "dark", emit(SetTheme("dark"))),
    ]),
  ]
  let backup_children : Array[Html] = [
    section_head("数据备份与恢复", [
      // 词典状态原来在侧边栏常驻，属于环境信息，移到这里
      @html.span(
        class="muted small-note",
        if model.dict_loaded {
          "内置词典已加载"
        } else if model.dict_error != "" {
          model.dict_error
        } else {
          "词典加载中…"
        },
      ),
    ]),
    @html.div(class="row wrap", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(ExportData),
        "导出备份",
      ),
      if model.data_loading {
        @html.button(class="btn btn-ghost", disabled=true, "读取备份中…")
      } else {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(ImportDataPick),
          "导入备份",
        )
      },
    ]),
    @html.div(
      class="muted small-note",
      "导出包含词库、复习进度、日志、文档、短文、阅读树、LLM 设置与偏好；导入会覆盖当前数据。",
    ),
    msg_line(model.data_msg),
  ]
  // LLM 配置是低频操作，默认收起
  let llm_panel = disclosure(
    "LLM 接口配置",
    if configured {
      "已配置"
    } else {
      "未配置完整"
    },
    model.panel_llm,
    emit(ToggleLlmPanel),
    form_children,
  )
  // 启动说明只在本地开发时需要
  let help_panel = disclosure(
    "本地代理启动说明",
    "",
    model.panel_help,
    emit(ToggleHelpPanel),
    help_children,
  )
  @html.div(class="page-stack", [
    // ① LLM：状态摘要 + 折叠配置
    primary_card(
      "LLM 与代理",
      [
        if configured {
          badge("已配置", "badge-ok")
        } else {
          badge("未配置完整", "badge-warn")
        },
        @html.button(
          class="btn btn-primary",
          on_click=emit(SettingsSave),
          "保存设置",
        ),
      ],
      [
        @html.div(class="kv-list", status_children),
        llm_panel,
        ok_line(model.settings_msg),
        help_panel,
      ],
    ),
    // ② 学习计划 + 外观：并排的紧凑组
    @html.div(class="settings-pair", [
      @html.div(class="card", plan_children),
      @html.div(class="card", appearance_children),
    ]),
    // ③ 数据
    @html.div(class="card", backup_children),
  ])
}
