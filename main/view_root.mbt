///|
/// 根布局：侧边栏、顶栏、全局查词弹层与页面分发。
fn app() -> Val[Html] {
  let (model, emit) = @rabbita.create_state_with_init(
    init=emit => {
      let data = load_state()
      let prefs = load_prefs()
      apply_theme(prefs.theme)
      let m = initial_model(data, prefs)
      let cmd = @http.get("./assets/dict.json").expect_text(
        emit.map(r => DictLoaded(r)),
      )
      (m, cmd)
    },
    update~,
    subscriptions~,
  )
  model.view(m => view_root(m, emit))
}

///|
fn subscriptions(_model : Model, emit : Emit[Msg]) -> @sub.Sub {
  @sub.on_key_down(emit.map(kb => KeyPressed(kb.key())))
}

///|
fn nav_items() -> Array[(Page, String, String)] {
  [
    (Wordbooks, "词", "词库与生词本"),
    (Review, "复", "间隔重复复习"),
    (Quiz, "测", "自测练习"),
    (Reader, "读", "英文阅读解析"),
    (Passage, "文", "选词生成短文"),
    (Tree, "树", "无限阅读树"),
    (Stats, "统", "学习数据统计"),
    (Settings, "设", "LLM 与设置"),
  ]
}

///|
fn view_sidebar(model : Model, emit : Emit[Msg]) -> Html {
  let items : Array[Html] = []
  for item in nav_items() {
    let (page, icon, label) = item
    let active = model.page == page
    items.push(
      @html.button(
        class=if active { "nav-item active" } else { "nav-item" },
        on_click=emit(Nav(page)),
        [
          @html.span(class="nav-icon", icon),
          @html.span(class="nav-label", label),
        ],
      ),
    )
  }
  let now = current_now()
  let due = @lib.due_review_count(model.data.words, now)
  let new_n = @lib.new_word_count(model.data.words)
  let today_log = @lib.find_review_log(model.data.review_logs, current_today())
  let today_reviewed = match today_log {
    Some(l) => l.reviewed
    None => 0
  }
  let goal = model.prefs.daily_review_goal
  let dict_txt = if model.dict_loaded {
    "内置词典已加载（15000 词）"
  } else if model.dict_error != "" {
    model.dict_error
  } else {
    "词典加载中…"
  }
  @html.aside(class="sidebar", [
    @html.div(class="brand", [
      @html.div(class="brand-mark", "超"),
      @html.div(class="brand-text", [
        @html.div(class="brand-name", "超级单词"),
        @html.div(class="brand-sub", "词汇与精读笔记"),
      ]),
    ]),
    @html.nav(class="nav", items),
    @html.div(class="sidebar-foot", [
      @html.div(class="mini-stat", [
        @html.span(class="muted", "今日待复习"),
        @html.strong("\{due}"),
      ]),
      @html.div(class="mini-stat", [
        @html.span(class="muted", "新词 / 词条"),
        @html.strong("\{new_n} / \{model.data.words.length()}"),
      ]),
      @html.div(class="mini-stat", [
        @html.span(class="muted", "今日复习 / 目标"),
        @html.strong("\{today_reviewed} / \{goal}"),
      ]),
      @html.div(class="dict-status", dict_txt),
      @html.button(
        class="theme-toggle",
        on_click=emit(
          SetTheme(if model.prefs.theme == "dark" { "light" } else { "dark" }),
        ),
        if model.prefs.theme == "dark" {
          "切换到浅色"
        } else {
          "切换到深色"
        },
      ),
    ]),
  ])
}

///|
fn view_topbar(model : Model, emit : Emit[Msg]) -> Html {
  @html.header(class="topbar", [
    @html.div(class="page-heading", [
      @html.h1(class="page-title", page_title(model.page)),
      @html.p(class="page-desc", page_subtitle(model.page)),
    ]),
    @html.form(
      class="lookup-form",
      on_submit=emit(LookupWord(model.lookup_query)),
      [
        @html.span(class="lookup-mark", ""),
        @html.input(
          class="lookup-input",
          value=model.lookup_query,
          placeholder="查词：输入英文单词，回车查询…",
          on_input=emit.map(s => LookupQuery(s)),
        ),
        @html.button(class="btn btn-primary", type_="submit", "查词"),
      ],
    ),
  ])
}

///|
fn view_lookup_modal(model : Model, emit : Emit[Msg]) -> Html {
  if model.lookup_word == "" {
    return @html.nothing
  }
  let wid = model.lookup_word
  let entry = dict_lookup(wid)
  let saved = @lib.find_word(model.data, wid)
  let in_nb = match @lib.find_book(model.data, @lib.notebook_id()) {
    Some(b) => b.word_ids.contains(wid)
    None => false
  }
  let current_mastery = match saved {
    Some(sw) => sw.mastery
    None => -1
  }
  let phonetic = match entry {
    Some(e) => e.p
    None =>
      match saved {
        Some(sw) => sw.phonetic
        None => ""
      }
  }
  let definition = match entry {
    Some(e) => e.t
    None =>
      match saved {
        Some(sw) => sw.definition
        None => ""
      }
  }
  let children : Array[Html] = []
  children.push(
    @html.div(class="modal-head", [
      @html.div([@html.div(class="lookup-word", wid), phonetic_text(phonetic)]),
      @html.div(class="row", [
        @html.button(
          class="icon-btn",
          title="播放英文发音",
          on_click=emit(SpeakWord(wid)),
          "音",
        ),
        @html.button(
          class="icon-btn",
          title="关闭",
          on_click=emit(LookupClose),
          "×",
        ),
      ]),
    ]),
  )
  if definition != "" {
    children.push(@html.div(class="lookup-def", definition))
  } else if !model.dict_loaded && model.dict_error == "" {
    children.push(
      @html.div(class="lookup-def muted", "正在加载内置词典…"),
    )
  } else {
    children.push(
      @html.div(
        class="lookup-def muted",
        "内置词典未收录该词，可使用下方 LLM 查询释义。",
      ),
    )
  }
  if saved is Some(sw) && sw.note != "" {
    children.push(@html.div(class="lookup-note", "备注：\{sw.note}"))
  }
  // 掌握程度
  let mastery_btns : Array[Html] = []
  for k in 0..<4 {
    let active = current_mastery == k
    mastery_btns.push(
      @html.button(
        class=if active { "chip active mastery-\{k}" } else { "chip" },
        on_click=emit(LookupMastery(k)),
        mastery_label(k),
      ),
    )
  }
  children.push(
    @html.div(class="lookup-section", [
      @html.div(class="lookup-label", "标记掌握程度"),
      @html.div(class="row wrap", mastery_btns),
    ]),
  )
  // 操作按钮
  let actions : Array[Html] = []
  if in_nb {
    actions.push(badge("已在生词本", "badge-ok"))
  } else {
    actions.push(
      btn("加入生词本", emit(LookupAddToNotebook), "btn-primary"),
    )
  }
  actions.push(btn("加入阅读树", emit(TreeAddWordRoot(wid)), "btn-ghost"))
  children.push(@html.div(class="row wrap", actions))
  children.push(ok_line(model.lookup_msg))
  // LLM 解释
  let explain_children : Array[Html] = []
  let explain_label = if model.explain_loading && model.explain_word == wid {
    "LLM 查询中…"
  } else {
    "使用 LLM 查询释义"
  }
  explain_children.push(
    @html.button(
      class="btn btn-ghost",
      disabled=model.explain_loading,
      on_click=emit(ExplainStart(wid)),
      explain_label,
    ),
  )
  if model.explain_word == wid {
    if model.explain_error != "" {
      explain_children.push(error_line(model.explain_error))
    }
    if model.explain_result != "" {
      explain_children.push(
        @html.div(class="explain-result", model.explain_result),
      )
    }
  }
  children.push(@html.div(class="lookup-section", explain_children))
  @html.div(class="modal-overlay", [@html.div(class="modal", children)])
}

///|
fn view_page(model : Model, emit : Emit[Msg]) -> Html {
  match model.page {
    Wordbooks => view_wordbook(model, emit)
    Review => view_review(model, emit)
    Quiz => view_quiz(model, emit)
    Reader => view_reader(model, emit)
    Passage => view_passage(model, emit)
    Tree => view_tree(model, emit)
    Stats => view_stats(model, emit)
    Settings => view_settings(model, emit)
  }
}

///|
/// 发音失败提示条：仅在 speak_msg 非空时渲染，可手动关闭。
fn view_speak_notice(model : Model, emit : Emit[Msg]) -> Html {
  if model.speak_msg == "" {
    @html.nothing
  } else {
    @html.div(class="speak-notice", [
      @html.span(class="speak-notice-text", model.speak_msg),
      @html.button(
        class="speak-notice-close",
        title="关闭提示",
        on_click=emit(SpeakNoticeClose),
        "×",
      ),
    ])
  }
}

///|
fn view_root(model : Model, emit : Emit[Msg]) -> Html {
  @html.div(class="shell", [
    view_sidebar(model, emit),
    @html.div(class="main-area", [
      view_topbar(model, emit),
      view_speak_notice(model, emit),
      @html.main_(class="content", [view_page(model, emit)]),
    ]),
    view_lookup_modal(model, emit),
  ])
}
