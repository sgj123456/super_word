///|
/// 自测练习页面。
fn view_quiz(model : Model, emit : Emit[Msg]) -> Html {
  let questions = model.quiz_questions
  let answers = model.quiz_answers
  let valid_scope = quiz_scope_valid(model)
  let effective_scope = if valid_scope { model.quiz_scope } else { "all" }
  let source = if valid_scope {
    quiz_scope_words(model)
  } else {
    model.data.words
  }
  let eligible = {
    let mut n = 0
    for w in source {
      if w.definition != "" && w.word != "" {
        n += 1
      }
    }
    n
  }
  let scope_chips : Array[Html] = [
    chip(
      "全部词条 (\{model.data.words.length()})",
      effective_scope == "all",
      emit(QuizScope("all")),
    ),
  ]
  if !model.quiz_custom_words.is_empty() {
    scope_chips.push(
      chip(
        "\{model.quiz_custom_label} (\{model.quiz_custom_words.length()} 词)",
        effective_scope == "custom",
        emit(QuizScope("custom")),
      ),
    )
  }
  for book in model.data.books {
    let label = "\{book.name} (\{book.word_ids.length()})"
    scope_chips.push(
      chip(label, effective_scope == book.id, emit(QuizScope(book.id))),
    )
  }
  let count_chips : Array[Html] = []
  for n in [5, 10, 20] {
    count_chips.push(
      chip("\{n} 题", model.quiz_count == n, emit(QuizCount(n))),
    )
  }
  let scope_label = if effective_scope == "all" {
    "全部词条"
  } else if effective_scope == "custom" {
    model.quiz_custom_label
  } else {
    match @lib.find_book(model.data, effective_scope) {
      Some(b) => b.name
      None => "全部词条"
    }
  }
  let children : Array[Html] = []
  if questions.is_empty() {
    children.push(
      @html.div(class="card is-primary", [
        section_head("单词自测", []),
        @html.p(
          class="muted small-note",
          "随机抽取题目，混合「英译中」与「中译英」，答完自动计分并记录到学习统计。",
        ),
        @html.div(class="quiz-config", [
          @html.div(class="config-row", [
            @html.div(class="field-label", "出题范围"),
            @html.div(class="row wrap", scope_chips),
          ]),
          @html.div(class="config-row", [
            @html.div(class="field-label", "题目数量"),
            @html.div(class="row wrap", count_chips),
          ]),
        ]),
        if eligible < 4 {
          error_line(
            "当前范围只有 \{eligible} 个带释义的单词，至少需要 4 个才能生成选项。请先导入带释义的单词或切换范围。",
          )
        } else {
          @html.nothing
        },
        @html.div(class="row", [
          @html.button(
            class="btn btn-primary btn-lg",
            disabled=eligible < 4,
            on_click=emit(QuizStart),
            "开始自测（\{model.quiz_count} 题）",
          ),
        ]),
      ]),
    )
  } else {
    let done = quiz_all_done(questions, answers)
    let score = quiz_score(questions, answers)
    let total = questions.length()
    if done {
      let pct = if total > 0 { score * 100 / total } else { 0 }
      let wrong_n = total - score
      let result_children : Array[Html] = [
        @html.div(class="result-score", "\{score} / \{total}"),
        @html.div(
          class="result-sub",
          "正确率 \{pct}%，已保存到学习统计",
        ),
      ]
      if wrong_n > 0 {
        result_children.push(
          @html.div(
            class="muted small-note",
            "有 \{wrong_n} 道题答错，可以只练错题，或把错题单词收进生词本。",
          ),
        )
        result_children.push(
          @html.div(class="row wrap", [
            btn(
              "只练错题（\{wrong_n} 题）",
              emit(QuizRetry),
              "btn-primary",
            ),
            btn(
              "错题加入生词本（\{model.quiz_wrong_words.length()} 词）",
              emit(QuizWrongToNotebook),
              "btn-ghost",
            ),
          ]),
        )
      }
      result_children.push(
        @html.div(class="row wrap", [
          btn("再来一组", emit(QuizStart), "btn-primary"),
          btn("清空题目", emit(QuizReset), "btn-ghost"),
        ]),
      )
      if model.quiz_msg != "" {
        result_children.push(msg_line(model.quiz_msg))
      }
      children.push(@html.div(class="card result-card", result_children))
    } else {
      let answered_n = {
        let mut n = 0
        for a in answers {
          if a != -1 {
            n += 1
          }
        }
        n
      }
      children.push(
        @html.div(class="card", [
          section_head("单词自测", [
            @html.span(
              class="muted",
              "\{scope_label} · 已答 \{answered_n} / \{total}",
            ),
            @html.button(
              class="btn btn-ghost",
              on_click=emit(QuizReset),
              "清空",
            ),
          ]),
        ]),
      )
    }
    let qchildren = render_question_list(questions, answers, emit, (qi, oi) => {
      QuizAnswer(qi, oi)
    })
    for h in qchildren {
      children.push(h)
    }
  }
  @html.div(class="page-stack", children)
}
