///|
/// 学习数据统计页面。
fn view_stats(model : Model, _emit : Emit[Msg]) -> Html {
  let words = model.data.words
  let total = words.length()
  let (c0, c1, c2, c3) = @lib.mastery_counts(words)
  let now = current_now()
  let today = current_today()
  let due = @lib.due_review_count(words, now)
  let new_n = @lib.new_word_count(words)
  let streak = @lib.streak_days(model.data.review_logs, today)
  let mut total_reviewed = 0
  let mut total_correct = 0
  for log in model.data.review_logs {
    total_reviewed += log.reviewed
    total_correct += log.correct
  }
  let overall_acc = if total_reviewed > 0 {
    total_correct * 100 / total_reviewed
  } else {
    0
  }
  let today_reviewed = match
    @lib.find_review_log(model.data.review_logs, today) {
    Some(log) => log.reviewed
    None => 0
  }
  let goal = model.prefs.daily_review_goal
  let goal_pct = @lib.goal_progress_pct(today_reviewed, goal)
  let stat_cards = @html.div(class="stat-grid", [
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{total}"),
      @html.div(class="stat-label", "词条总数"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{c3}"),
      @html.div(class="stat-label", "已掌握单词"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{streak}"),
      @html.div(class="stat-label", "连续学习天数"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{overall_acc}%"),
      @html.div(class="stat-label", "累计复习正确率"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{due}"),
      @html.div(class="stat-label", "当前到期复习"),
    ]),
    @html.div(class="stat-card", [
      @html.div(class="stat-value", "\{new_n}"),
      @html.div(class="stat-label", "待学新词"),
    ]),
  ])
  // 掌握度分布
  let dist_rows : Array[Html] = []
  let levels = [
    (0, "生词", c0, "m0"),
    (1, "眼熟", c1, "m1"),
    (2, "熟悉", c2, "m2"),
    (3, "掌握", c3, "m3"),
  ]
  for item in levels {
    let (lvl, label, count, cls) = item
    let pct = if total > 0 { count * 100 / total } else { 0 }
    ignore(lvl)
    dist_rows.push(
      @html.div(class="dist-row", [
        @html.div(class="dist-label", label),
        @html.div(class="dist-track", [
          @html.div(class="dist-fill \{cls}", style=["width: \{pct}%"], ""),
        ]),
        @html.div(class="dist-count", "\{count}（\{pct}%）"),
      ]),
    )
  }
  // 近 14 天复习量
  let days = @lib.last_n_days(today, 14)
  let mut max_rev = 1
  for d in days {
    match @lib.find_review_log(model.data.review_logs, d) {
      Some(log) => if log.reviewed > max_rev { max_rev = log.reviewed }
      None => ()
    }
  }
  let bars : Array[Html] = []
  for d in days {
    let log = @lib.find_review_log(model.data.review_logs, d)
    let rev = match log {
      Some(l) => l.reviewed
      None => 0
    }
    let acc = match log {
      Some(l) => @lib.accuracy_pct(l)
      None => 0
    }
    let h = if rev > 0 { 10 + rev * 90 / max_rev } else { 2 }
    let bar_cls = if rev > 0 { "bar-fill active" } else { "bar-fill" }
    let tip = if rev > 0 {
      "\{d}：复习 \{rev} 个，正确率 \{acc}%"
    } else {
      "\{d}：无复习记录"
    }
    bars.push(
      @html.div(class="bar-col", title=tip, [
        @html.div(class="bar-value", if rev > 0 { rev.to_string() } else { "" }),
        @html.div(class="bar-track", [
          @html.div(class=bar_cls, style=["height: \{h}%"], ""),
        ]),
        @html.div(class="bar-date", d[5:].to_owned()),
      ]),
    )
  }
  // 未来 7 天到期预测
  let forecast = @lib.upcoming_due_counts(words, now, 7)
  let forecast_cells : Array[Html] = []
  for i in 0..<forecast.length() {
    let label = if i == 0 {
      "今天"
    } else if i == 1 {
      "明天"
    } else {
      "\{i} 天后"
    }
    let count = forecast[i]
    forecast_cells.push(
      @html.div(
        class=if count > 0 { "forecast-cell active" } else { "forecast-cell" },
        [
          @html.div(class="forecast-num", count.to_string()),
          @html.div(class="forecast-label", label),
        ],
      ),
    )
  }
  // 自测/阅读题记录
  let records = model.data.quiz_records
  let record_rows : Array[Html] = []
  let n_records = records.length()
  let mut shown = 0
  let mut i = n_records - 1
  while i >= 0 && shown < 12 {
    let r = records[i]
    let pct = if r.total > 0 { r.score * 100 / r.total } else { 0 }
    record_rows.push(
      @html.div(class="record-row", [
        @html.div(class="record-main", [
          @html.span(class="record-kind", r.kind),
          @html.span(class="record-detail", r.detail),
        ]),
        @html.div(class="record-meta", [
          @html.span(class="record-score", "\{r.score}/\{r.total}（\{pct}%）"),
          @html.span(class="muted", r.date),
        ]),
      ]),
    )
    i -= 1
    shown += 1
  }
  @html.div(class="page-stack", [
    stat_cards,
    @html.div(class="card", [
      section_head("掌握度分布", []),
      @html.div(class="dist-list", dist_rows),
    ]),
    @html.div(class="card", [
      section_head("今日学习目标", [
        if goal_pct >= 100 {
          badge("已达标", "badge-ok")
        } else {
          badge("进行中", "badge-warn")
        },
      ]),
      @html.div(class="goal-row", [
        @html.div(
          class="goal-label",
          "今日复习进度：\{today_reviewed} / \{goal} 词",
        ),
        @html.div(class="progress-track", [
          @html.div(class="progress-fill", style=["width: \{goal_pct}%"], ""),
        ]),
      ]),
    ]),
    @html.div(class="card", [
      section_head("近 14 天复习活动", [
        @html.span(class="muted", "累计复习 \{total_reviewed} 次"),
      ]),
      if total_reviewed == 0 {
        empty_hint(
          "还没有复习记录。到「间隔重复复习」完成一轮复习后，这里会出现每天的学习曲线。",
        )
      } else {
        @html.div(class="bar-chart", bars)
      },
    ]),
    @html.div(class="card", [
      section_head("未来 7 天到期预测", [
        @html.span(class="muted", "按当前复习进度估算"),
      ]),
      @html.div(class="forecast-grid", forecast_cells),
      @html.div(
        class="muted small-note",
        "统计已学单词（已进入复习循环）的到期时间，不含尚未学习的新词；到期时间基于 SM-2 间隔重复算法。",
      ),
    ]),
    @html.div(class="card", [
      section_head("自测与阅读题记录", [
        @html.span(class="muted", "共 \{n_records} 条"),
      ]),
      if record_rows.is_empty() {
        empty_hint(
          "还没有自测或阅读理解记录。完成一次自测后会在这里保存成绩。",
        )
      } else {
        @html.div(class="record-list", record_rows)
      },
    ]),
    @html.div(class="card", [
      section_head("学习内容概览", []),
      @html.div(class="mini-grid", [
        @html.div(class="mini-box", [
          @html.div(class="mini-num", "\{model.data.docs.length()}"),
          @html.div(class="mini-label", "阅读文档"),
        ]),
        @html.div(class="mini-box", [
          @html.div(class="mini-num", "\{model.data.passages.length()}"),
          @html.div(class="mini-label", "生成短文"),
        ]),
        @html.div(class="mini-box", [
          @html.div(class="mini-num", "\{model.data.nodes.length()}"),
          @html.div(class="mini-label", "阅读树节点"),
        ]),
        @html.div(class="mini-box", [
          @html.div(class="mini-num", "\{model.data.books.length()}"),
          @html.div(class="mini-label", "词库数量"),
        ]),
      ]),
    ]),
  ])
}
