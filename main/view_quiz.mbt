///|
/// 自测练习页面。
fn view_quiz(model : Model, emit : Emit[Msg]) -> Html {
  let questions = model.quiz_questions
  let answers = model.quiz_answers
  let eligible = {
    let mut n = 0
    for w in model.data.words {
      if w.definition != "" && w.word != "" {
        n += 1
      }
    }
    n
  }
  let children : Array[Html] = []
  if questions.is_empty() {
    children.push(
      @html.div(class="card", [
        section_head("单词自测", []),
        @html.p(
          class="muted",
          "从词库全部单词中随机抽取至多 10 道四选一题，混合「看英文选中文」与「看中文选英文」，答完自动计分并记录到学习统计。",
        ),
        if eligible < 4 {
          error_line(
            "当前只有 \{eligible} 个带释义的单词，至少需要 4 个才能生成选项。请先到「词库」导入带释义的单词。",
          )
        } else {
          @html.nothing
        },
        @html.div(class="row", [
          @html.button(
            class="btn btn-primary btn-lg",
            disabled=eligible < 4,
            on_click=emit(QuizStart),
            "开始自测",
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
      children.push(
        @html.div(class="card result-card", [
          @html.div(class="result-score", "\{score} / \{total}"),
          @html.div(
            class="result-sub",
            "正确率 \{pct}% · 已保存到学习统计",
          ),
          @html.div(class="row wrap", [
            btn("再来一组", emit(QuizStart), "btn-primary"),
            btn("清空题目", emit(QuizReset), "btn-ghost"),
          ]),
        ]),
      )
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
            @html.span(class="muted", "已答 \{answered_n} / \{total}"),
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
