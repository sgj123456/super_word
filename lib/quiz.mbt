///|
/// 自测练习：四选一选择题生成（英→中 / 中→英）。
#derive(Eq)
pub(all) struct QuizItem {
  word : String
  definition : String
}

///|
fn next_seed(s : Int32) -> Int32 {
  let mut x = s
  x = x.lxor(x.shl(13))
  x = x.lxor(x.shr(17))
  x = x.lxor(x.shl(5))
  x.land(0x7fffffff)
}

///|
fn rand_below(seed : Int32, n : Int32) -> (Int32, Int32) {
  if n <= 0 {
    return (0, next_seed(seed))
  }
  let s = next_seed(seed)
  (s % n, s)
}

///|
fn shuffle_indices(n : Int32, seed : Int32) -> (Array[Int32], Int32) {
  let idx : Array[Int32] = []
  for i in 0..<n {
    idx.push(i)
  }
  let mut s = seed
  let mut i = n - 1
  while i > 0 {
    let (j, ns) = rand_below(s, i + 1)
    s = ns
    let tmp = idx[i]
    idx[i] = idx[j]
    idx[j] = tmp
    i -= 1
  }
  (idx, s)
}

///|
fn build_options(
  correct : String,
  pool : Array[String],
  seed : Int32,
) -> (Array[String], Int32, Int32) {
  // 返回 (options, answer_index, new_seed)
  let opts : Array[String] = [correct]
  let mut s = seed
  let mut attempts = 0
  while opts.length() < 4 && attempts < 60 && pool.length() > 0 {
    let (i, ns) = rand_below(s, pool.length())
    s = ns
    attempts += 1
    let cand = pool[i]
    if cand != "" && !opts.contains(cand) {
      opts.push(cand)
    }
  }
  let (order, s2) = shuffle_indices(opts.length(), s)
  let shuffled : Array[String] = []
  let mut answer = 0
  for k in 0..<order.length() {
    let oi = order[k]
    if opts[oi] == correct {
      answer = k
    }
    shuffled.push(opts[oi])
  }
  (shuffled, answer, s2)
}

///|
/// 生成自测题。items 为 (单词, 释义) 列表，要求至少 4 条含释义的词条。
pub fn make_self_quiz(
  items : Array[QuizItem],
  count : Int32,
  seed : Int32,
) -> Array[QuizQuestion] {
  let pool : Array[QuizItem] = []
  for item in items {
    if item.word != "" && item.definition != "" {
      pool.push(item)
    }
  }
  if pool.length() < 4 || count <= 0 {
    return []
  }
  let words : Array[String] = []
  let defs : Array[String] = []
  for it in pool {
    words.push(it.word)
    defs.push(it.definition)
  }
  let (order, s0) = shuffle_indices(pool.length(), seed)
  let total = count.min(pool.length())
  let questions : Array[QuizQuestion] = []
  let mut s = s0
  for qi in 0..<total {
    let item = pool[order[qi]]
    let (dir_r, s1) = rand_below(s, 2)
    s = s1
    // 0 = 英→中, 1 = 中→英
    let prompt = if dir_r == 0 { item.word } else { item.definition }
    let correct = if dir_r == 0 { item.definition } else { item.word }
    let opt_pool = if dir_r == 0 { defs } else { words }
    let (options, answer, s2) = build_options(correct, opt_pool, s)
    s = s2
    if options.length() >= 2 {
      questions.push({
        prompt,
        options,
        answer,
        explanation: "",
        direction: if dir_r == 0 {
          "en2zh"
        } else {
          "zh2en"
        },
      })
    }
  }
  questions
}

///|
/// 返回答错（含未作答）的题目索引，供错题重练使用。
pub fn wrong_question_indices(
  questions : Array[QuizQuestion],
  answers : Array[Int32],
) -> Array[Int32] {
  let out : Array[Int32] = []
  for i in 0..<questions.length() {
    let picked = if i < answers.length() { answers[i] } else { -1 }
    if picked != questions[i].answer {
      out.push(i)
    }
  }
  out
}

///|
/// 由错题构造重练题组：重排每题选项顺序，避免直接记忆选项位置。
pub fn make_retry_quiz(
  questions : Array[QuizQuestion],
  wrong_indices : Array[Int32],
  seed : Int32,
) -> Array[QuizQuestion] {
  let out : Array[QuizQuestion] = []
  let mut s = seed
  for idx in wrong_indices {
    if idx < 0 || idx >= questions.length() {
      continue
    }
    let q = questions[idx]
    let (order, ns) = shuffle_indices(q.options.length(), s)
    s = ns
    let opts : Array[String] = []
    let mut answer = 0
    for k in 0..<order.length() {
      let oi = order[k]
      if oi == q.answer {
        answer = k
      }
      opts.push(q.options[oi])
    }
    out.push({ ..q, options: opts, answer, })
  }
  out
}

///|
/// 从错题中提取对应单词（英→中取题干，中→英取正确选项），按出现顺序去重。
pub fn wrong_words_from_quiz(
  questions : Array[QuizQuestion],
  answers : Array[Int32],
) -> Array[String] {
  let out : Array[String] = []
  for i in wrong_question_indices(questions, answers) {
    let q = questions[i]
    let word = if q.direction == "en2zh" {
      q.prompt
    } else if q.direction == "zh2en" &&
      q.answer >= 0 &&
      q.answer < q.options.length() {
      q.options[q.answer]
    } else {
      ""
    }
    let w = word.trim().to_owned()
    if w != "" && !out.contains(w) {
      out.push(w)
    }
  }
  out
}
