///|
/// 选词生成英文短文页面（LLM）。
fn view_passage(model : Model, emit : Emit[Msg]) -> Html {
  let target_words = extract_words_input(model.passage_words)
  let targets : Array[String] = []
  for w in target_words {
    targets.push(w)
  }
  // 生词本快速选词
  let nb_words = @lib.book_words(model.data, @lib.notebook_id())
  let quick_chips : Array[Html] = []
  let mut quick_count = 0
  for w in nb_words {
    if quick_count >= 12 {
      break
    }
    if targets.contains(w.id) {
      continue
    }
    quick_count += 1
    let next_val = if model.passage_words.trim().to_owned() == "" {
      w.word
    } else {
      "\{model.passage_words}, \{w.word}"
    }
    quick_chips.push(chip("＋ \{w.word}", false, emit(PassageWords(next_val))))
  }
  let length_opts = ["约 80 词", "约 120 词", "约 200 词"]
  let length_chips : Array[Html] = []
  for opt in length_opts {
    length_chips.push(
      chip(opt, model.passage_length == opt, emit(PassageLength(opt))),
    )
  }
  let gen_btn = if model.passage_loading {
    @html.button(class="btn btn-primary", disabled=true, "生成中…")
  } else {
    @html.button(
      class="btn btn-primary",
      on_click=emit(PassageGenerate),
      "✨ 生成英文短文",
    )
  }
  let form_children : Array[Html] = [
    section_head("选择目标单词", []),
    @html.div(
      class="muted small-note",
      "输入想要写入短文的单词（用空格、逗号或换行分隔），可选主题与长度。LLM 会生成包含这些单词的英文短文与中文翻译。",
    ),
    @html.input(
      class="text-input",
      value=model.passage_words,
      placeholder="例如：abandon, benefit, curious",
      on_input=emit.map(s => PassageWords(s)),
    ),
  ]
  if !quick_chips.is_empty() {
    let qc : Array[Html] = [
      @html.span(class="muted small-note", "从生词本快速添加："),
    ]
    for c in quick_chips {
      qc.push(c)
    }
    form_children.push(@html.div(class="row wrap", qc))
  }
  form_children.push(
    @html.div(class="form-grid", [
      @html.div(class="form-field", [
        @html.div(class="field-label", "主题（可选）"),
        @html.input(
          class="text-input",
          value=model.passage_topic,
          placeholder="例如：校园生活 / 一次旅行 / 科学发现",
          on_input=emit.map(s => PassageTopic(s)),
        ),
      ]),
      @html.div(class="form-field", [
        @html.div(class="field-label", "长度"),
        @html.div(class="row wrap", length_chips),
      ]),
    ]),
  )
  form_children.push(
    @html.div(class="row wrap", [
      gen_btn,
      if model.passage_result is Some(_) {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(PassageClear),
          "清空结果",
        )
      } else {
        @html.nothing
      },
    ]),
  )
  if model.passage_loading {
    form_children.push(
      @html.div(
        class="loading-line",
        "正在调用 LLM 生成短文，请稍候…",
      ),
    )
  }
  form_children.push(error_line(model.passage_error))

  let page_children : Array[Html] = [@html.div(class="card", form_children)]
  match model.passage_result {
    Some(draft) => {
      let result_children : Array[Html] = [
        section_head("生成结果", [@html.span(class="muted", draft.title)]),
        @html.h2(class="passage-title", draft.title),
        @html.div(
          class="passage-text",
          tokenized_text(draft.passage, emit, targets),
        ),
      ]
      if draft.zh != "" {
        result_children.push(
          @html.div(class="translation", [
            @html.span(class="translation-label", "译文"),
            @html.div(class="translation-text", draft.zh),
          ]),
        )
      }
      result_children.push(
        @html.div(class="row wrap", [
          btn("生成阅读理解题", emit(PassageQuestions), "btn-primary"),
          btn("加入阅读文档", emit(PassageToDoc), "btn-ghost"),
          btn("清空结果", emit(PassageClear), "btn-ghost"),
        ]),
      )
      page_children.push(@html.div(class="card", result_children))
    }
    None => ()
  }
  if model.rq_source_label.has_prefix("短文") {
    page_children.push(view_rq_panel(model, emit))
  }
  @html.div(class="page-stack", page_children)
}
