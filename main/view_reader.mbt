///|
/// 英文阅读解析：导入文档、段落点词查词、段落翻译、阅读理解题。
fn view_rq_panel(model : Model, emit : Emit[Msg]) -> Html {
  let has_any = model.rq_source_label != "" ||
    !model.rq_questions.is_empty() ||
    model.rq_loading ||
    model.rq_error != ""
  if !has_any {
    return @html.nothing
  }
  let head_extra : Array[Html] = []
  if !model.rq_questions.is_empty() {
    head_extra.push(
      @html.button(
        class="btn btn-ghost",
        on_click=emit(RqReset),
        "清空题目",
      ),
    )
  }
  let children : Array[Html] = [
    section_head(
      if model.rq_source_label == "" {
        "阅读理解题"
      } else {
        "阅读理解题：\{model.rq_source_label}"
      },
      head_extra,
    ),
  ]
  if model.rq_loading {
    children.push(
      @html.div(
        class="loading-line",
        "正在根据文本生成阅读理解题…",
      ),
    )
  }
  if model.rq_error != "" {
    children.push(error_line(model.rq_error))
  }
  let qs = model.rq_questions
  let answers = model.rq_answers
  if !qs.is_empty() {
    let done = quiz_all_done(qs, answers)
    let score = quiz_score(qs, answers)
    if done {
      let pct = score * 100 / qs.length()
      children.push(
        @html.div(class="result-card inline-result", [
          @html.div(class="result-score", "\{score} / \{qs.length()}"),
          @html.div(
            class="result-sub",
            "正确率 \{pct}%，已记录到学习统计",
          ),
        ]),
      )
    }
    let list = render_question_list(qs, answers, emit, (qi, oi) => {
      RqAnswer(qi, oi)
    })
    for item in list {
      children.push(item)
    }
  }
  @html.div(class="card", children)
}

///|
fn view_reader(model : Model, emit : Emit[Msg]) -> Html {
  // 文档选择与导入
  let doc_items : Array[Html] = []
  for d in model.data.docs {
    let active = d.id == model.doc_id
    doc_items.push(
      @html.div(class=if active { "book-item active" } else { "book-item" }, [
        @html.button(class="book-select", on_click=emit(DocSelect(d.id)), [
          @html.span(class="book-name", d.title),
        ]),
        @html.button(
          class="icon-btn small",
          title="删除文档",
          on_click=emit(DocDelete(d.id)),
          "×",
        ),
      ]),
    )
  }
  let import_card = disclosure(
    "导入英文文档",
    if model.file_loading {
      "读取文件中…"
    } else {
      "粘贴文本或上传 .txt / .md"
    },
    model.panel_doc_import,
    emit(ToggleDocImportPanel),
    [
      @html.div(class="row wrap", [
        if model.file_loading {
          @html.span(class="muted", "读取文件中…")
        } else {
          @html.button(
            class="btn btn-ghost",
            on_click=emit(DocImportPickFile),
            "选择 .txt / .md",
          )
        },
      ]),
      @html.input(
        class="text-input",
        value=model.doc_import_title,
        placeholder="文档标题（可选）",
        on_input=emit.map(s => DocImportTitle(s)),
      ),
      @html.textarea(
        class="textarea",
        value=model.doc_import_text,
        rows=5,
        placeholder="空行分隔段落，导入后点任意单词即可查词…",
        on_input=emit.map(s => DocImportText(s)),
        "",
      ),
      @html.div(class="row wrap", [
        @html.button(
          class="btn btn-primary",
          on_click=emit(DocImportSubmit),
          "导入为阅读文档",
        ),
        @html.button(
          class="btn btn-ghost",
          on_click=emit(DocImportText("")),
          "清空",
        ),
      ]),
      ok_line(model.doc_import_msg),
    ],
  )
  let page_children : Array[Html] = [
    @html.div(class="card", [
      section_head("文档列表", []),
      if doc_items.is_empty() {
        empty_hint(
          "还没有文档，先从下方导入一篇英文文章吧。",
        )
      } else {
        @html.div(class="book-bar", doc_items)
      },
    ]),
    import_card,
  ]
  // 当前文档
  let mut current_doc : ReadingDoc? = None
  for d in model.data.docs {
    if d.id == model.doc_id {
      current_doc = Some(d)
    }
  }
  match current_doc {
    Some(doc) => {
      let paras = @lib.doc_paragraphs(doc)
      let (saved_ids, due_ids) = learning_marks(model)
      let doc_quiz_n = @lib.text_quiz_items(model.data, doc.content).length()
      let doc_head : Array[Html] = [
        @html.div([
          @html.h2(class="doc-title", doc.title),
          @html.div(class="doc-meta", [
            @html.span(class="muted", "共 \{paras.length()} 段"),
            @html.span(class="legend-item", [
              @html.span(class="legend-dot saved", ""),
              @html.text("生词 \{saved_ids.length()}"),
            ]),
            @html.span(class="legend-item", [
              @html.span(class="legend-dot due", ""),
              @html.text("到期 \{due_ids.length()}"),
            ]),
          ]),
        ]),
        @html.div(class="row wrap", [
          btn(
            "生成全文阅读题",
            emit(DocQuestionsStart(-1)),
            "btn-primary",
          ),
          @html.button(
            class="btn btn-ghost",
            disabled=doc_quiz_n < 4,
            on_click=emit(DocQuizStart),
            "用本文词汇自测（\{doc_quiz_n} 词）",
          ),
        ]),
        if doc_quiz_n < 4 {
          @html.div(
            class="muted small-note",
            "文中已收录且带释义的词不足 4 个；先把生词加入词库或生词本，即可用本文词汇出题。",
          )
        } else {
          @html.nothing
        },
      ]
      page_children.push(
        @html.div(class="card is-primary", [
          @html.div(class="doc-head", doc_head),
        ]),
      )
      if model.doc_translate_error != "" {
        page_children.push(error_line(model.doc_translate_error))
      }
      for idx in 0..<paras.length() {
        let para = paras[idx]
        let tr = if idx < doc.translations.length() {
          doc.translations[idx]
        } else {
          ""
        }
        let translating = model.doc_translating == idx
        let tr_label = if translating {
          "翻译中…"
        } else if tr != "" {
          "重新翻译"
        } else {
          "翻译"
        }
        let para_actions : Array[Html] = [
          @html.button(
            class="btn btn-ghost small-btn",
            disabled=translating || model.doc_translating >= 0,
            on_click=emit(DocTranslatePara(idx)),
            tr_label,
          ),
          @html.button(
            class="btn btn-ghost small-btn",
            on_click=emit(DocQuestionsStart(idx)),
            "生成阅读题",
          ),
          @html.button(
            class="btn btn-ghost small-btn",
            on_click=emit(TreeAddParaRoot(para, tr)),
            "加入阅读树",
          ),
        ]
        let para_card : Array[Html] = [
          @html.div(class="para-head", [
            @html.span(class="para-index", "¶ \{idx + 1}"),
            @html.div(class="row wrap", para_actions),
          ]),
          @html.div(
            class="para-text",
            tokenized_text_marked(para, emit, [], saved_ids, due_ids),
          ),
        ]
        if tr != "" {
          para_card.push(
            @html.div(class="translation", [
              @html.span(class="translation-label", "译文"),
              @html.div(class="translation-text", tr),
            ]),
          )
        }
        page_children.push(@html.div(class="para-card", para_card))
      }
      let show_rq = !model.rq_source_label.has_prefix("短文")
      if show_rq {
        let panel = view_rq_panel(model, emit)
        page_children.push(panel)
      }
    }
    None => ()
  }
  @html.div(class="page-stack", page_children)
}
