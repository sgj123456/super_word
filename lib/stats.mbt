///|
/// 学习统计：日期工具、复习日志聚合、连续打卡、掌握度分布。
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
fn parse_uint(s : String) -> Int32 {
  let mut n = 0
  for c in s {
    let d = c.to_int() - '0'.to_int()
    if d >= 0 && d <= 9 {
      n = n * 10 + d
    }
  }
  n
}

///|
fn format_date(y : Int32, m : Int32, d : Int32) -> String {
  "\{y}-\{pad2(m)}-\{pad2(d)}"
}

///|
fn is_leap(y : Int32) -> Bool {
  (y % 4 == 0 && y % 100 != 0) || y % 400 == 0
}

///|
fn days_in_month(y : Int32, m : Int32) -> Int32 {
  match m {
    1 | 3 | 5 | 7 | 8 | 10 | 12 => 31
    4 | 6 | 9 | 11 => 30
    2 => if is_leap(y) { 29 } else { 28 }
    _ => 30
  }
}

///|
fn parse_date(date : String) -> (Int32, Int32, Int32) {
  let nums : Array[Int32] = []
  for p in date.split("-") {
    nums.push(parse_uint(p.to_owned()))
  }
  if nums.length() >= 3 {
    (nums[0], nums[1], nums[2])
  } else {
    (1970, 1, 1)
  }
}

///|
/// 前一天日期（YYYY-MM-DD）。
pub fn prev_date(date : String) -> String {
  let (y, m, d) = parse_date(date)
  let mut ny = y
  let mut nm = m
  let mut nd = d - 1
  if nd < 1 {
    nm -= 1
    if nm < 1 {
      nm = 12
      ny -= 1
    }
    nd = days_in_month(ny, nm)
  }
  format_date(ny, nm, nd)
}

///|
/// 后一天日期。
pub fn next_date(date : String) -> String {
  let (y, m, d) = parse_date(date)
  let mut ny = y
  let mut nm = m
  let mut nd = d + 1
  if nd > days_in_month(ny, nm) {
    nd = 1
    nm += 1
    if nm > 12 {
      nm = 1
      ny += 1
    }
  }
  format_date(ny, nm, nd)
}

///|
/// 以 today 结尾的最近 n 天日期（升序）。
pub fn last_n_days(today : String, n : Int32) -> Array[String] {
  let out : Array[String] = []
  let mut cur = today
  for _ in 0..<n {
    out.push(cur)
    cur = prev_date(cur)
  }
  out.rev()
}

///|
pub fn find_review_log(logs : Array[ReviewLog], date : String) -> ReviewLog? {
  for log in logs {
    if log.date == date {
      return Some(log)
    }
  }
  None
}

///|
/// 记录一次复习；不原地修改传入数组（便于 Model Eq 检测变化）。
pub fn record_review(
  logs : Array[ReviewLog],
  date : String,
  correct : Bool,
) -> Array[ReviewLog] {
  let out = logs.copy()
  let mut found = false
  for i in 0..<out.length() {
    if out[i].date == date {
      let old = out[i]
      out[i] = {
        ..old,
        reviewed: old.reviewed + 1,
        correct: old.correct + (if correct { 1 } else { 0 }),
      }
      found = true
      break
    }
  }
  if !found {
    out.push({ date, reviewed: 1, correct: if correct { 1 } else { 0 }, })
  }
  out
}

///|
pub fn accuracy_pct(log : ReviewLog) -> Int32 {
  if log.reviewed <= 0 {
    0
  } else {
    log.correct * 100 / log.reviewed
  }
}

///|
/// 连续学习天数：从今天（今天未学习则从昨天）往前数有复习记录的天数。
pub fn streak_days(logs : Array[ReviewLog], today : String) -> Int32 {
  let mut count = 0
  let mut cur = today
  let mut first = true
  for _ in 0..<3650 {
    let reviewed = match find_review_log(logs, cur) {
      Some(log) => log.reviewed
      None => 0
    }
    if reviewed > 0 {
      count += 1
      cur = prev_date(cur)
      first = false
    } else if first {
      // 今天还没学，允许从昨天开始统计
      first = false
      cur = prev_date(cur)
    } else {
      break
    }
  }
  count
}

///|
/// 掌握度分布（0 生词 / 1 眼熟 / 2 熟悉 / 3 掌握）。
pub fn mastery_counts(words : Array[Word]) -> (Int32, Int32, Int32, Int32) {
  let mut c0 = 0
  let mut c1 = 0
  let mut c2 = 0
  let mut c3 = 0
  for w in words {
    match w.mastery {
      0 => c0 += 1
      1 => c1 += 1
      2 => c2 += 1
      3 => c3 += 1
      _ => c0 += 1
    }
  }
  (c0, c1, c2, c3)
}

///|
/// 每日目标完成百分比（0-100）。
pub fn goal_progress_pct(done : Int32, goal : Int32) -> Int32 {
  if goal <= 0 {
    if done > 0 {
      100
    } else {
      0
    }
  } else {
    (done * 100 / goal).clamp(min=0, max=100)
  }
}

///|
/// 未来 days 天到期预测：返回长度 days+1 的数组，
/// 下标 0 表示今天（含已到期），下标 k 表示 k 天后到期；只统计已学过的词（reps>0）。
pub fn upcoming_due_counts(
  words : Array[Word],
  now : Double,
  days : Int32,
) -> Array[Int32] {
  let out : Array[Int32] = []
  for _ in 0..<(days + 1) {
    out.push(0)
  }
  for w in words {
    if w.srs.reps > 0 {
      let delta = w.srs.due - now
      if delta <= 0.0 {
        out[0] += 1
      } else {
        let offset = (delta / day_ms()).ceil().to_int()
        if offset >= 1 && offset <= days {
          out[offset] += 1
        }
      }
    }
  }
  out
}
