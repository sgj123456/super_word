///|
/// 首次启动时的示例数据（示例词库、示例文章、示例阅读树根节点）。
fn seed_word(word : String, phonetic : String, definition : String) -> Word {
  {
    id: word,
    word,
    phonetic,
    definition,
    mastery: 0,
    srs: empty_srs(),
    created_at: 0.0,
    source: "示例词库",
    note: "",
  }
}

///|
pub fn default_state() -> PersistedState {
  let words : Array[Word] = [
    seed_word(
      "abandon", "əˈbændən", "vt. 放弃, 抛弃, 遗弃; n. 放任",
    ),
    seed_word("benefit", "ˈbenifit", "n. 利益; vt. 有益于; vi. 受益"),
    seed_word("curious", "ˈkjuəriəs", "a. 好奇的, 求知的, 古怪的"),
    seed_word("diligent", "ˈdilidʒənt", "a. 勤勉的, 用功的"),
    seed_word("environment", "inˈvairənmənt", "n. 环境, 外界, 围绕"),
    seed_word(
      "focus", "ˈfəukəs", "n. 焦点; vi. 聚焦, 注视; vt. 集中",
    ),
    seed_word(
      "grateful", "ˈgreitful", "a. 感谢的, 感激的, 令人快意的",
    ),
    seed_word("habit", "ˈhæbit", "n. 习惯, 嗜好, 习性"),
    seed_word("imagine", "iˈmædʒin", "vt. 想像, 设想, 猜测"),
    seed_word("journey", "ˈdʒə:ni", "n. 旅程, 旅行, 行程; vi. 旅行"),
    seed_word("knowledge", "ˈnɒlidʒ", "n. 知识, 学问, 认识, 知道"),
    seed_word("language", "ˈlæŋgwidʒ", "n. 语言, 文字, 措辞"),
    seed_word("memory", "ˈmeməri", "n. 记忆, 记忆力, 回忆, 纪念"),
    seed_word(
      "observe", "əbˈzə:v", "vt. 觉察到, 遵守, 注意到; vi. 注意",
    ),
    seed_word("patience", "ˈpeiʃəns", "n. 耐性, 忍耐"),
    seed_word("quality", "ˈkwɒləti", "n. 品质, 特性, 才能, 质量"),
    seed_word(
      "reason", "ˈri:zn", "n. 理由, 原因, 理智; vi. 推论, 思考",
    ),
    seed_word("simple", "ˈsimpl", "a. 简单的, 普通的, 朴素的"),
    seed_word("treasure", "ˈtreʒə", "n. 宝物, 财富; vt. 珍爱, 重视"),
    seed_word(
      "wonder", "ˈwʌndə", "n. 奇迹, 惊奇; vt. 想知道; vi. 惊讶",
    ),
  ]
  let word_ids : Array[String] = []
  for w in words {
    word_ids.push(w.id)
  }
  let sample_para1 = "Reading is a quiet journey that rewards patience. Every page invites us to observe the world with a curious mind and to treasure the small wonders hidden in ordinary language."
  let sample_para2 = "Good habits grow slowly. If we focus on a simple routine and stay diligent, knowledge becomes a lasting memory rather than a short-lived impression. It is easy to abandon a plan when progress feels slow, but small daily efforts bring a real benefit to our environment of thought."
  let sample_para3 = "Tonight, take a few minutes to imagine a story worth telling. Let every word be a reason to keep reading, and let gratitude for each new idea make the journey more joyful."
  let sample_content = "\{sample_para1}\n\n\{sample_para2}\n\n\{sample_para3}"
  let docs : Array[ReadingDoc] = [
    {
      id: "doc-seed",
      title: "The Quiet Power of Reading",
      content: sample_content,
      translations: ["", "", ""],
    },
  ]
  let nodes : Array[TreeNode] = [
    {
      id: "node-seed-1",
      parent_id: "",
      root_id: "node-seed-1",
      kind: ParagraphNode,
      label: "The Quiet Power of Reading · 第 1 段",
      en: sample_para1,
      zh: "",
      created_at: 0.0,
    },
  ]
  let books : Array[WordBook] = [
    { id: "notebook", name: "生词本", word_ids: [], builtin: true, },
    {
      id: "book-sample",
      name: "示例词库 · 核心词汇",
      word_ids,
      builtin: false,
    },
  ]
  {
    words,
    books,
    docs,
    nodes,
    passages: [],
    review_logs: [],
    quiz_records: [],
    llm: default_llm(),
    next_id: 100,
  }
}
