///|
/// 视图通用小组件。
fn btn(label : String, click : Cmd, variant : String) -> Html {
  @html.button(class="btn \{variant}", on_click=click, label)
}

///|
fn chip(label : String, active : Bool, click : Cmd) -> Html {
  @html.button(
    class=if active { "chip active" } else { "chip" },
    on_click=click,
    label,
  )
}

///|
fn badge(label : String, cls : String) -> Html {
  @html.span(class="badge \{cls}", label)
}

///|
/// 掌握度的样式槽位。CSS 里的类名是 .mastery-0 … .mastery-3，
/// 而 lib 的 mastery_class 返回 "m0"…"m3"（供统计页的 .dist-fill.mN 使用），
/// 两者前缀不同，所以这里单独映射，避免拼出 mastery-m0 这类匹配不到的选择器。
fn mastery_slot(m : Int32) -> String {
  match m {
    1 => "1"
    2 => "2"
    3 => "3"
    _ => "0"
  }
}

///|
fn mastery_badge(m : Int32) -> Html {
  badge(mastery_label(m), "mastery-\{mastery_slot(m)}")
}

///|
fn section_head(title : String, extra : Array[Html]) -> Html {
  @html.div(class="card-head", [
    @html.div(class="card-title", title),
    @html.div(class="card-extra", extra),
  ])
}

///|
/// 主操作卡：页面上唯一带朱批方块的那张，体量上略高于普通卡片，
/// 用来告诉用户「现在要操作的就是这张」。
fn primary_card(
  title : String,
  extra : Array[Html],
  body : Array[Html],
) -> Html {
  let children : Array[Html] = [section_head(title, extra)]
  for c in body {
    children.push(c)
  }
  @html.div(class="card is-primary", children)
}

///|
/// 折叠面板：标题行常驻、内容按需展开。
/// 用 Model 里的布尔状态控制，而不是 DOM 的 <details>，
/// 这样视图重渲染时展开状态不会丢失。
fn disclosure(
  title : String,
  meta : String,
  open : Bool,
  toggle : Cmd,
  body : Array[Html],
) -> Html {
  let children : Array[Html] = [
    @html.button(class="disclosure-toggle", on_click=toggle, [
      @html.span(class="disclosure-title", title),
      if meta == "" {
        @html.nothing
      } else {
        @html.span(class="disclosure-meta", meta)
      },
      @html.span(class="disclosure-mark", if open { "▾" } else { "▸" }),
    ]),
  ]
  if open {
    children.push(@html.div(class="disclosure-body", body))
  }
  @html.div(
    class=if open { "disclosure is-open" } else { "disclosure" },
    children,
  )
}

///|
/// 账册带：一行并排的统计数字，替代一叠独立统计卡。
fn stat_strip(cells : Array[Html]) -> Html {
  @html.div(class="stat-strip", cells)
}

///|
fn stat_cell(value : String, label : String) -> Html {
  @html.div(class="stat-cell", [
    @html.div(class="stat-value", value),
    @html.div(class="stat-label", label),
  ])
}

///|
/// 可点击的统计数字：把「看到数据」直接接到「去行动」。
fn stat_cell_link(value : String, label : String, click : Cmd) -> Html {
  @html.button(class="stat-cell stat-cell-link", on_click=click, [
    @html.div(class="stat-value", value),
    @html.div(class="stat-label", label),
  ])
}

///|
/// 可点击的分布行 / 概览格，与统计数字共用联动反馈样式。
fn link_button(
  class_name : String,
  click : Cmd,
  children : Array[Html],
) -> Html {
  @html.button(class="\{class_name} link-tile", on_click=click, children)
}

///|
/// 原生下拉选择器，替代一长排互斥 chip。
fn select_field(
  label : String,
  value : String,
  options : Array[(String, String)],
  on_change : Emit[String],
) -> Html {
  let opts : Array[Html] = []
  for opt in options {
    let (val, text) = opt
    opts.push(@html.option(value=val, selected=val == value, text))
  }
  @html.div(class="select-field", [
    @html.span(class="select-label", label),
    @html.select(class="select", on_change~, opts),
  ])
}

///|
fn empty_hint(txt : String) -> Html {
  @html.div(class="empty-hint", txt)
}

///|
fn error_line(txt : String) -> Html {
  if txt == "" {
    @html.nothing
  } else {
    @html.div(class="error", txt)
  }
}

///|
fn ok_line(txt : String) -> Html {
  if txt == "" {
    @html.nothing
  } else {
    @html.div(class="ok-msg", txt)
  }
}

///|
/// 把英文文本拆成可点击单词 + 普通文本；可额外标记生词本与到期复习词。
fn tokenized_text_marked(
  txt : String,
  emit : Emit[Msg],
  highlights : Array[String],
  saved_ids : Array[String],
  due_ids : Array[String],
) -> Array[Html] {
  let out : Array[Html] = []
  for tok in @lib.tokenize(txt) {
    if tok.is_word {
      let hl = highlights.contains(tok.key)
      let saved = saved_ids.contains(tok.key)
      let due = due_ids.contains(tok.key)
      let mut cls = "wd"
      if hl {
        cls = cls + " wd-hl"
      }
      if saved {
        cls = cls + " wd-saved"
      }
      if due {
        cls = cls + " wd-due"
      }
      let title = if saved && due {
        "生词本，且今日到期（点击查词）"
      } else if saved {
        "生词本单词（点击查词）"
      } else if due {
        "今日到期复习（点击查词）"
      } else {
        "点击查词"
      }
      out.push(
        @html.button(
          class=cls,
          title~,
          on_click=emit(LookupWord(tok.key)),
          tok.text,
        ),
      )
    } else {
      out.push(@html.text(tok.text))
    }
  }
  out
}

///|
/// 阅读场景统一的词条状态：生词本单词与今日到期复习词。
fn learning_marks(model : Model) -> (Array[String], Array[String]) {
  @lib.learning_marks(model.data, current_now())
}

///|
fn phonetic_text(p : String) -> Html {
  if p.trim().to_owned() == "" {
    @html.nothing
  } else {
    @html.span(class="phonetic", "/\{p}/")
  }
}

///|
fn option_letter(idx : Int32) -> String {
  match idx {
    0 => "A"
    1 => "B"
    2 => "C"
    3 => "D"
    _ => "\{idx + 1}"
  }
}

///|
fn quiz_all_done(
  questions : Array[QuizQuestion],
  answers : Array[Int32],
) -> Bool {
  if questions.is_empty() {
    return false
  }
  for i in 0..<questions.length() {
    if i >= answers.length() || answers[i] == -1 {
      return false
    }
  }
  true
}

///|
fn quiz_score(questions : Array[QuizQuestion], answers : Array[Int32]) -> Int32 {
  let mut score = 0
  for i in 0..<questions.length() {
    if i < answers.length() && answers[i] == questions[i].answer {
      score += 1
    }
  }
  score
}

///|
fn direction_label(direction : String) -> String {
  match direction {
    "en2zh" => "英译中"
    "zh2en" => "中译英"
    "reading" => "阅读理解"
    _ => direction
  }
}

///|
fn render_question_list(
  questions : Array[QuizQuestion],
  answers : Array[Int32],
  emit : Emit[Msg],
  answer_msg : (Int32, Int32) -> Msg,
) -> Array[Html] {
  let out : Array[Html] = []
  for qi in 0..<questions.length() {
    let q = questions[qi]
    let answered = qi < answers.length() && answers[qi] != -1
    let correct = answered && answers[qi] == q.answer
    let head : Array[Html] = [
      @html.span(class="q-number", "第 \{qi + 1} 题"),
      badge(direction_label(q.direction), "q-dir"),
    ]
    if answered {
      head.push(
        badge(
          if correct {
            "回答正确"
          } else {
            "回答错误"
          },
          if correct {
            "badge-ok"
          } else {
            "badge-err"
          },
        ),
      )
    }
    let children : Array[Html] = []
    children.push(@html.div(class="q-head", head))
    children.push(@html.div(class="q-prompt", q.prompt))
    let opts : Array[Html] = []
    for oi in 0..<q.options.length() {
      let is_answer = oi == q.answer
      let is_picked = answered && answers[qi] == oi
      let mut cls = "q-option"
      if answered {
        if is_answer {
          cls = "q-option correct"
        } else if is_picked {
          cls = "q-option wrong"
        } else {
          cls = "q-option dim"
        }
      }
      opts.push(
        @html.button(
          class=cls,
          disabled=answered,
          on_click=emit(answer_msg(qi, oi)),
          [
            @html.span(class="q-letter", option_letter(oi)),
            @html.span(class="q-opt-text", q.options[oi]),
          ],
        ),
      )
    }
    children.push(@html.div(class="q-options", opts))
    if answered && q.explanation != "" {
      children.push(@html.div(class="q-explain", "解析：\{q.explanation}"))
    }
    out.push(@html.div(class="q-card", children))
  }
  out
}

///|
fn msg_line(txt : String) -> Html {
  if txt == "" {
    @html.nothing
  } else if txt.contains("失败") {
    error_line(txt)
  } else {
    ok_line(txt)
  }
}
