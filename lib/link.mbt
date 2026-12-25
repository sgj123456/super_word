///|
/// 学习联动纯逻辑：以词条为核心，把生词本、复习队列、阅读文本与自测串起来。

///|
/// 生词本中的词条 id 列表。
pub fn notebook_word_ids(data : PersistedState) -> Array[String] {
  match find_book(data, notebook_id()) {
    Some(b) => b.word_ids.copy()
    None => []
  }
}

///|
/// 当前进入复习循环且已到期的词条 id 列表。
pub fn due_word_ids(data : PersistedState, now : Double) -> Array[String] {
  let out : Array[String] = []
  for w in data.words {
    if w.srs.reps > 0 && w.srs.due <= now {
      out.push(w.id)
    }
  }
  out
}

///|
/// 阅读场景统一使用的词条标记：(生词本 id, 今日到期 id)。
pub fn learning_marks(
  data : PersistedState,
  now : Double,
) -> (Array[String], Array[String]) {
  (notebook_word_ids(data), due_word_ids(data, now))
}

///|
/// 从文本中提取「已收录且有释义」的单词，按出现顺序去重，用于「从本文词汇自测」。
/// 只从已学词条出题，既让精读与自测联动，又不会把陌生词塞进练习。
pub fn text_quiz_items(data : PersistedState, text : String) -> Array[QuizItem] {
  let index : Map[String, QuizItem] = Map([])
  for w in data.words {
    if w.word != "" && w.definition != "" {
      let key = normalize_word(w.word)
      if key != "" {
        index.set(key, { word: w.word, definition: w.definition, })
      }
    }
  }
  let out : Array[QuizItem] = []
  let seen : Array[String] = []
  for tok in tokenize(text) {
    if tok.is_word && !seen.contains(tok.key) {
      match index.get(tok.key) {
        Some(item) => {
          out.push(item)
          seen.push(tok.key)
        }
        None => ()
      }
    }
  }
  out
}
