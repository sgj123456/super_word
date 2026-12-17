///|
/// 间隔重复复习页面。
fn view_review(model : Model, emit : Emit[Msg]) -> Html {
  let now = current_now()
  let words = model.data.words
  let due = @lib.due_review_count(words, now)
  let new_n = @lib.new_word_count(words)
  let today = current_today()
  let today_log = @lib.find_review_log(model.data.review_logs, today)
  let today_reviewed = match today_log {
    Some(l) => l.reviewed
    None => 0
  }
  let today_accuracy = match today_log {
    Some(l) => @lib.accuracy_pct(l)
    None => 0
  }
  let goal = model.prefs.daily_review_goal
  let goal_pct = @lib.goal_progress_pct(today_reviewed, goal)
  let stat_cards = @html.div(class="stat-grid", [
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{due}"),
      @html.div(class="stat-label", "当前到期复习"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{new_n}"),
      @html.div(class="stat-label", "待学新词"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{today_reviewed}"),
      @html.div(class="stat-label", "今日已复习"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{today_accuracy}%"),
      @html.div(class="stat-label", "今日正确率"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{goal_pct}%"),
      @html.div(class="stat-label", "今日目标 \{today_reviewed}/\{goal}"),
    ]),
  ])
  let body : Array[Html] = []
  let total_in_queue = model.review_queue.length()
  if total_in_queue == 0 {
    body.push(
      @html.div(class="card review-card", [
        @html.h2(
          class="review-empty-title",
          "准备好开始今天的复习了吗？",
        ),
        @html.p(
          class="muted",
          "系统会按艾宾浩斯间隔重复算法（SM-2 变体）安排复习：到期的复习词 + 最多 \{model.prefs.daily_new_limit} 个新词（可在设置页调整每日计划）。",
        ),
        @html.div(class="row", [
          btn("开始复习", emit(ReviewStart), "btn-primary btn-lg"),
        ]),
      ]),
    )
  } else if model.review_index >= total_in_queue {
    let total = model.review_total
    let ok = model.review_ok
    let pct = if total > 0 { ok * 100 / total } else { 0 }
    body.push(
      @html.div(class="card review-card", [
        @html.div(class="review-done-mark", "✓"),
        @html.h2(class="review-empty-title", "本轮复习完成！"),
        @html.p(
          class="muted",
          "本轮共复习 \{total} 个单词，记住 \{ok} 个（\{pct}%）。",
        ),
        @html.div(class="row", [
          btn("再来一轮", emit(ReviewStart), "btn-primary btn-lg"),
          btn("去学习统计看看", emit(Nav(Stats)), "btn-ghost btn-lg"),
        ]),
      ]),
    )
  } else {
    match @lib.find_word(model.data, model.review_queue[model.review_index]) {
      None => {
        body.push(empty_hint("单词不存在，请重新开始复习。"))
        body.push(
          @html.div(class="row", [
            btn("重新开始", emit(ReviewStart), "btn-primary"),
          ]),
        )
      }
      Some(w) => {
        let progress_pct = model.review_index * 100 / total_in_queue
        let card_children : Array[Html] = []
        card_children.push(
          @html.div(class="review-progress", [
            @html.div(
              class="review-progress-text",
              "第 \{model.review_index + 1} / \{total_in_queue} 个",
            ),
            @html.div(class="progress-track", [
              @html.div(
                class="progress-fill",
                style=["width: \{progress_pct}%"],
                "",
              ),
            ]),
          ]),
        )
        card_children.push(
          @html.div(class="review-word-area", [
            @html.div(class="row center wrap", [
              if w.srs.reps == 0 {
                badge("新词", "badge-new")
              } else {
                badge("复习", "badge-review")
              },
              mastery_badge(w.mastery),
            ]),
            @html.div(class="review-word", w.word),
            phonetic_text(w.phonetic),
            @html.button(
              class="btn btn-ghost small-btn",
              on_click=emit(SpeakWord(w.word)),
              "🔊 播放发音",
            ),
          ]),
        )
        if model.review_revealed {
          card_children.push(
            @html.div(class="review-answer", [
              @html.div(
                class=if w.definition == "" {
                  "review-def muted"
                } else {
                  "review-def"
                },
                if w.definition == "" {
                  "（该词暂无释义，可在词库中导入释义或标记掌握度后继续）"
                } else {
                  w.definition
                },
              ),
            ]),
          )
          let ratings : Array[Html] = [
            @html.button(
              class="review-rate rate-0",
              on_click=emit(ReviewRate(0)),
              [
                @html.div(class="rate-label", "忘记"),
                @html.div(class="rate-sub", "10 分钟后再来"),
              ],
            ),
            @html.button(
              class="review-rate rate-1",
              on_click=emit(ReviewRate(1)),
              [
                @html.div(class="rate-label", "困难"),
                @html.div(class="rate-sub", "间隔缩短"),
              ],
            ),
            @html.button(
              class="review-rate rate-2",
              on_click=emit(ReviewRate(2)),
              [
                @html.div(class="rate-label", "良好"),
                @html.div(class="rate-sub", "按间隔增长"),
              ],
            ),
            @html.button(
              class="review-rate rate-3",
              on_click=emit(ReviewRate(3)),
              [
                @html.div(class="rate-label", "简单"),
                @html.div(class="rate-sub", "间隔更长"),
              ],
            ),
          ]
          card_children.push(@html.div(class="review-ratings", ratings))
        } else {
          card_children.push(
            @html.div(class="row center", [
              btn("显示答案", emit(ReviewReveal), "btn-primary btn-lg"),
            ]),
          )
        }
        body.push(@html.div(class="card review-card", card_children))
      }
    }
  }
  let review_card : Array[Html] = [
    section_head("间隔重复复习", [
      if total_in_queue > 0 {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(ReviewStart),
          "重新开始本轮",
        )
      } else {
        @html.nothing
      },
    ]),
    @html.div(
      class="muted small-note",
      "评分会更新该词的下次到期时间：忘记会重置进度并记为错误，其余记为记住。复习时会自动记录到学习统计。",
    ),
    @html.div(
      class="shortcut-hint",
      "⌨️ 快捷键：空格 / 回车 显示答案（或开始/重开一轮），数字 1-4 评分（忘记 / 困难 / 良好 / 简单），Esc 关闭查词弹层。",
    ),
  ]
  for item in body {
    review_card.push(item)
  }
  @html.div(class="page-stack", [
    stat_cards,
    @html.div(class="card", review_card),
  ])
}
