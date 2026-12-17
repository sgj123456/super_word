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
fn mastery_badge(m : Int32) -> Html {
  badge(mastery_label(m), "mastery-\{mastery_class(m)}")
}

///|
fn section_head(title : String, extra : Array[Html]) -> Html {
  @html.div(class="card-head", [
    @html.div(class="card-title", title),
    @html.div(class="card-extra", extra),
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
        "生词本 · 今日到期复习（点击查词）"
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
fn tokenized_text(
  txt : String,
  emit : Emit[Msg],
  highlights : Array[String],
) -> Array[Html] {
  tokenized_text_marked(txt, emit, highlights, [], [])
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
    "en2zh" => "英 → 中"
    "zh2en" => "中 → 英"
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
            "✓ 回答正确"
          } else {
            "✗ 回答错误"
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
