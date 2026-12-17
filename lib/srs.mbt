///|
/// 间隔重复调度（SM-2 变体）。
pub fn day_ms() -> Double {
  86400000.0
}

///|
pub fn due_at(now : Double, days : Int32) -> Double {
  now + days.to_double() * day_ms()
}

///|
/// 评分：0=忘记，1=困难，2=良好，3=简单
pub fn srs_review(state : SrsState, grade : Int32, now : Double) -> SrsState {
  match grade {
    0 =>
      // 忘记：重置进度，10 分钟后再复习
      {
        ease: (state.ease - 0.2).max(1.3),
        interval: 0,
        reps: 0,
        due: now + 600000.0,
        lapses: state.lapses + 1,
      }
    1 => {
      // 困难
      let interval = if state.reps == 0 {
        1
      } else {
        (state.interval.to_double() * 1.2).round().to_int().max(1).min(3650)
      }
      let ease = (state.ease - 0.15).max(1.3)
      {
        ..state,
        reps: state.reps + 1,
        interval,
        ease,
        due: due_at(now, interval),
      }
    }
    2 => {
      // 良好
      let interval = if state.reps == 0 {
        1
      } else if state.reps == 1 {
        3
      } else {
        (state.interval.to_double() * state.ease)
        .round()
        .to_int()
        .max(1)
        .min(3650)
      }
      { ..state, reps: state.reps + 1, interval, due: due_at(now, interval), }
    }
    _ => {
      // 简单
      let interval = if state.reps == 0 {
        3
      } else {
        (state.interval.to_double() * state.ease * 1.3)
        .round()
        .to_int()
        .max(1)
        .min(3650)
      }
      let ease = (state.ease + 0.15).min(3.0)
      {
        ..state,
        reps: state.reps + 1,
        interval,
        ease,
        due: due_at(now, interval),
      }
    }
  }
}

///|
/// 生成一次复习队列：到期复习词（按到期时间升序）+ 每日新词上限。
pub fn build_review_queue(
  words : Array[Word],
  now : Double,
  max_new : Int32,
) -> Array[String] {
  let due_words : Array[(Double, String)] = []
  let new_words : Array[String] = []
  for w in words {
    if w.srs.reps > 0 && w.srs.due <= now {
      due_words.push((w.srs.due, w.id))
    } else if w.srs.reps == 0 && w.srs.due <= now {
      new_words.push(w.id)
    }
  }
  due_words.sort_by((a, b) => a.0.compare(b.0))
  let queue : Array[String] = []
  for item in due_words {
    queue.push(item.1)
  }
  let mut added_new = 0
  for id in new_words {
    if added_new < max_new {
      queue.push(id)
      added_new += 1
    }
  }
  queue
}

///|
pub fn due_review_count(words : Array[Word], now : Double) -> Int32 {
  let mut n = 0
  for w in words {
    if w.srs.reps > 0 && w.srs.due <= now {
      n += 1
    }
  }
  n
}

///|
pub fn new_word_count(words : Array[Word]) -> Int32 {
  let mut n = 0
  for w in words {
    if w.srs.reps == 0 {
      n += 1
    }
  }
  n
}
