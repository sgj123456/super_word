///|
/// 核心数据模型：可 JSON 序列化并持久化到 localStorage。
#derive(Eq, ToJson, FromJson)
pub(all) struct SrsState {
  ease : Double
  interval : Int32
  reps : Int32
  due : Double
  lapses : Int32
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct Word {
  id : String
  word : String
  phonetic : String
  definition : String
  mastery : Int32
  srs : SrsState
  created_at : Double
  source : String
  note : String
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct WordBook {
  id : String
  name : String
  word_ids : Array[String]
  builtin : Bool
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct ReadingDoc {
  id : String
  title : String
  content : String
  translations : Array[String]
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) enum NodeKind {
  WordNode
  ParagraphNode
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct TreeNode {
  id : String
  parent_id : String
  root_id : String
  kind : NodeKind
  label : String
  en : String
  zh : String
  created_at : Double
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct Passage {
  id : String
  title : String
  en : String
  zh : String
  words : Array[String]
  created_at : Double
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct ReviewLog {
  date : String
  reviewed : Int32
  correct : Int32
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct QuizRecord {
  date : String
  score : Int32
  total : Int32
  kind : String
  detail : String
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct LlmConfig {
  proxy_url : String
  base_url : String
  api_key : String
  model : String
  temperature : Double
}

///|
#derive(Eq, ToJson, FromJson)
pub(all) struct PersistedState {
  words : Array[Word]
  books : Array[WordBook]
  docs : Array[ReadingDoc]
  nodes : Array[TreeNode]
  passages : Array[Passage]
  review_logs : Array[ReviewLog]
  quiz_records : Array[QuizRecord]
  llm : LlmConfig
  next_id : Int32
}

///|
/// 词典条目（对应 assets/dict.json 中每个单词的值）。
#derive(Eq, ToJson, FromJson)
pub(all) struct DictEntry {
  p : String
  t : String
}

///|
pub fn empty_srs() -> SrsState {
  { ease: 2.5, interval: 0, reps: 0, due: 0.0, lapses: 0, }
}

///|
pub fn default_llm() -> LlmConfig {
  {
    proxy_url: "/api/chat",
    base_url: "https://api.openai.com/v1",
    api_key: "",
    model: "gpt-4o-mini",
    temperature: 0.7,
  }
}

///|
pub fn mastery_label(mastery : Int32) -> String {
  match mastery {
    0 => "生词"
    1 => "眼熟"
    2 => "熟悉"
    3 => "掌握"
    _ => "生词"
  }
}

///|
pub fn mastery_class(mastery : Int32) -> String {
  match mastery {
    0 => "m0"
    1 => "m1"
    2 => "m2"
    3 => "m3"
    _ => "m0"
  }
}

///|
pub fn find_word(data : PersistedState, id : String) -> Word? {
  for w in data.words {
    if w.id == id {
      return Some(w)
    }
  }
  None
}

///|
pub fn find_word_by_text(data : PersistedState, text : String) -> Word? {
  find_word(data, normalize_word(text))
}

///|
pub fn find_book(data : PersistedState, book_id : String) -> WordBook? {
  for b in data.books {
    if b.id == book_id {
      return Some(b)
    }
  }
  None
}

///|
pub fn book_words(data : PersistedState, book_id : String) -> Array[Word] {
  let out : Array[Word] = []
  match find_book(data, book_id) {
    None => ()
    Some(book) =>
      for id in book.word_ids {
        if find_word(data, id) is Some(w) {
          out.push(w)
        }
      }
  }
  out
}

///|
pub fn notebook_id() -> String {
  "notebook"
}

///|
pub fn find_notebook(data : PersistedState) -> WordBook {
  match find_book(data, notebook_id()) {
    Some(b) => b
    None =>
      { id: notebook_id(), name: "生词本", word_ids: [], builtin: true, }
  }
}

///|
/// 生成新 id，同时推进 next_id。
pub fn next_id(
  state : PersistedState,
  prefix : String,
) -> (String, PersistedState) {
  let n = state.next_id
  ("\{prefix}-\{n}", { ..state, next_id: n + 1, })
}

///|
pub fn make_word(
  word : String,
  phonetic : String,
  definition : String,
  source : String,
  now : Double,
) -> Word {
  let key = word.to_lower().trim().to_owned()
  {
    id: key,
    word: word.trim().to_owned(),
    phonetic,
    definition,
    mastery: 0,
    srs: empty_srs(),
    created_at: now,
    source,
    note: "",
  }
}

///|
pub fn[T] array_push_copy(arr : Array[T], item : T) -> Array[T] {
  let out = arr.copy()
  out.push(item)
  out
}

///|
/// 新增或更新词条；词库中不存在则加入指定词库。
pub fn add_word_to_book(
  data : PersistedState,
  book_id : String,
  word : Word,
) -> (PersistedState, Bool) {
  let mut added = true
  let words = data.words.copy()
  let mut replaced = false
  for i in 0..<words.length() {
    if words[i].id == word.id {
      // 已有词条：仅补充缺失的音标/释义，保留学习进度。
      let old = words[i]
      let merged = {
        ..old,
        phonetic: if old.phonetic == "" {
          word.phonetic
        } else {
          old.phonetic
        },
        definition: if old.definition == "" {
          word.definition
        } else {
          old.definition
        },
      }
      words[i] = merged
      replaced = true
      added = false
      break
    }
  }
  if !replaced {
    words.push(word)
  }
  let books = data.books.map(book => {
    if book.id == book_id && !book.word_ids.contains(word.id) {
      { ..book, word_ids: array_push_copy(book.word_ids, word.id), }
    } else {
      book
    }
  })
  ({ ..data, words, books, }, added)
}

///|
/// 从词库移除单词；若不再属于任何词库，则同时删除词条。
pub fn remove_word_from_book(
  data : PersistedState,
  book_id : String,
  word_id : String,
) -> PersistedState {
  let books = data.books.map(book => {
    if book.id == book_id {
      { ..book, word_ids: book.word_ids.filter(id => id != word_id), }
    } else {
      book
    }
  })
  let mut still_used = false
  for book in books {
    if book.word_ids.contains(word_id) {
      still_used = true
    }
  }
  let words = if still_used {
    data.words
  } else {
    data.words.filter(w => w.id != word_id)
  }
  { ..data, books, words, }
}

///|
pub fn update_word(data : PersistedState, word : Word) -> PersistedState {
  let words = data.words.map(w => if w.id == word.id { word } else { w })
  { ..data, words, }
}

///|
/// 新增或替换词条（词条不存在时追加）。
pub fn upsert_word(data : PersistedState, word : Word) -> PersistedState {
  let words = data.words.copy()
  let mut found = false
  for i in 0..<words.length() {
    if words[i].id == word.id {
      words[i] = word
      found = true
      break
    }
  }
  if !found {
    words.push(word)
  }
  { ..data, words, }
}

///|
/// 清理没有任何词库引用的词条。
pub fn cleanup_words(data : PersistedState) -> PersistedState {
  let used : Array[String] = []
  for book in data.books {
    for id in book.word_ids {
      if !used.contains(id) {
        used.push(id)
      }
    }
  }
  { ..data, words: data.words.filter(w => used.contains(w.id)), }
}

///|
/// 读取某文档的段落列表（与 translations 下标对齐）。
pub fn doc_paragraphs(doc : ReadingDoc) -> Array[String] {
  split_paragraphs(doc.content)
}

///|
/// 按指定方式排序词条（返回新数组，不修改入参顺序）。
/// mode: alpha(字母) / added(最近添加) / mastery(掌握度低→高) / due(到期时间早→晚)
pub fn sort_words(words : Array[Word], mode : String) -> Array[Word] {
  let out = words.copy()
  match mode {
    "added" =>
      out.sort_by((a, b) => {
        let c = b.created_at.compare(a.created_at)
        if c != 0 {
          c
        } else {
          a.word.compare_ignore_ascii_case(b.word)
        }
      })
    "mastery" =>
      out.sort_by((a, b) => {
        let c = a.mastery.compare(b.mastery)
        if c != 0 {
          c
        } else {
          a.word.compare_ignore_ascii_case(b.word)
        }
      })
    "due" =>
      out.sort_by((a, b) => {
        let da = if a.srs.reps == 0 { 0.0 } else { a.srs.due }
        let db = if b.srs.reps == 0 { 0.0 } else { b.srs.due }
        let c = da.compare(db)
        if c != 0 {
          c
        } else {
          a.word.compare_ignore_ascii_case(b.word)
        }
      })
    _ => out.sort_by((a, b) => a.word.compare_ignore_ascii_case(b.word))
  }
  out
}
