///|
using @lib {
  type QuizItem,
  type Word,
  type TreeNode,
  day_ms,
  normalize_word,
  tokenize,
  split_paragraphs,
  parse_word_list,
  empty_srs,
  srs_review,
  due_at,
  build_review_queue,
  due_review_count,
  new_word_count,
  make_word,
  default_state,
  prev_date,
  next_date,
  last_n_days,
  record_review,
  find_review_log,
  accuracy_pct,
  streak_days,
  goal_progress_pct,
  upcoming_due_counts,
  prefs_from_json,
  prefs_to_json,
  default_prefs,
  make_backup,
  parse_backup,
  sort_words,
  tree_to_markdown,
  parse_chat_response,
  parse_passage_content,
  parse_questions_content,
  parse_expansion_content,
  parse_translation_content,
  make_self_quiz,
  add_word_to_book,
  remove_word_from_book,
  find_book,
  find_word,
}

///|
test "normalize_word" {
  assert_true(normalize_word("  Apple! ") == "apple")
  assert_true(normalize_word("Don't") == "don't")
  assert_true(normalize_word("'hello'") == "hello")
  assert_true(normalize_word("well-known") == "well-known")
  assert_true(normalize_word("你好abc") == "abc")
}

///|
test "tokenize keeps punctuation and words" {
  let toks = tokenize("Hello, world! Don't stop.")
  let words : Array[String] = []
  for t in toks {
    if t.is_word {
      words.push(t.key)
    }
  }
  assert_true(words == ["hello", "world", "don't", "stop"])
  let joined = toks.map(t => t.text).join("")
  assert_true(joined == "Hello, world! Don't stop.")
}

///|
test "split_paragraphs" {
  let ps = split_paragraphs(
    "Para one.\n\nPara two line1\nline2.\n\nPara three.",
  )
  assert_true(ps.length() == 3)
  assert_true(ps[0] == "Para one.")
  assert_true(ps[1] == "Para two line1 line2.")
  let ps2 = split_paragraphs("Line A\nLine B")
  assert_true(ps2 == ["Line A", "Line B"])
}

///|
test "parse_word_list" {
  let input = "# comment\napple\nbanana,香蕉\ncat,/kæt/,猫\ndog,ˈdɔg\n\n"
  let items = parse_word_list(input)
  assert_true(items.length() == 4)
  assert_true(items[0].word == "apple")
  assert_true(items[0].definition == "")
  assert_true(items[1].word == "banana")
  assert_true(items[1].definition == "香蕉")
  assert_true(items[2].word == "cat")
  assert_true(items[2].phonetic == "kæt")
  assert_true(items[2].definition == "猫")
  assert_true(items[3].word == "dog")
  assert_true(items[3].phonetic == "ˈdɔg")
}

///|
test "srs progression" {
  let now = 1000000.0
  let s0 = empty_srs()
  let s1 = srs_review(s0, 2, now)
  assert_true(s1.reps == 1)
  assert_true(s1.interval == 1)
  assert_true(s1.due == due_at(now, 1))
  let s2 = srs_review(s1, 2, now)
  assert_true(s2.interval == 3)
  let s3 = srs_review(s2, 2, now)
  assert_true(s3.interval == 8)
  let s4 = srs_review(s3, 0, now)
  assert_true(s4.reps == 0)
  assert_true(s4.lapses == 1)
  assert_true(s4.due == now + 600000.0)
  let s5 = srs_review(s0, 3, now)
  assert_true(s5.interval == 3)
  assert_true(s5.ease > 2.5)
}

///|
test "review queue: due reviews first, new capped" {
  let now = 10.0 * 86400000.0
  let w1 = make_word("a", "", "甲", "t", now)
  let w2 = make_word("b", "", "乙", "t", now)
  let w3 = make_word("c", "", "丙", "t", now)
  let w4 = {
    ..make_word("d", "", "丁", "t", now),
    srs: { ease: 2.5, interval: 1, reps: 1, due: now - 100.0, lapses: 0, },
  }
  let w5 = {
    ..make_word("e", "", "戊", "t", now),
    srs: { ease: 2.5, interval: 1, reps: 1, due: now - 500.0, lapses: 0, },
  }
  let q = build_review_queue([w1, w2, w3, w4, w5], now, 2)
  assert_true(q.length() == 4)
  assert_true(q[0] == "e")
  assert_true(q[1] == "d")
  assert_true(q[2] == "a")
  assert_true(q[3] == "b")
  assert_true(due_review_count([w1, w2, w3, w4, w5], now) == 2)
  assert_true(new_word_count([w1, w2, w3, w4, w5]) == 3)
}

///|
test "date helpers" {
  assert_true(prev_date("2026-03-01") == "2026-02-28")
  assert_true(prev_date("2024-03-01") == "2024-02-29")
  assert_true(prev_date("2026-01-01") == "2025-12-31")
  assert_true(next_date("2024-02-28") == "2024-02-29")
  let days = last_n_days("2026-01-03", 3)
  assert_true(days == ["2026-01-01", "2026-01-02", "2026-01-03"])
}

///|
test "review logs and streak" {
  let logs = record_review([], "2026-01-01", true)
  let logs = record_review(logs, "2026-01-01", false)
  let log = find_review_log(logs, "2026-01-01").unwrap()
  assert_true(log.reviewed == 2)
  assert_true(log.correct == 1)
  assert_true(accuracy_pct(log) == 50)
  let logs = record_review(logs, "2026-01-02", true)
  assert_true(streak_days(logs, "2026-01-02") == 2)
  assert_true(streak_days(logs, "2026-01-01") == 1)
  assert_true(streak_days(logs, "2026-01-05") == 0)
}

///|
test "llm response parsing" {
  let ok_body = "{\"choices\":[{\"message\":{\"content\":\"hello\"}}]}"
  assert_true(parse_chat_response(ok_body) == Ok("hello"))
  let err_body = "{\"error\":{\"message\":\"bad key\"}}"
  assert_true(parse_chat_response(err_body) is Err(e) && e.contains("bad key"))
  assert_true(parse_chat_response("not json") is Err(_))
}

///|
test "extract json from fenced content" {
  let content = "Here you go:\n```json\n{\"title\":\"T\",\"passage\":\"Hello world.\",\"translation\":\"你好\"}\n```\n"
  let draft = parse_passage_content(content).unwrap()
  assert_true(draft.title == "T")
  assert_true(draft.passage == "Hello world.")
  assert_true(draft.zh == "你好")
  let qs = parse_questions_content(
    "{\"questions\":[{\"question\":\"Q1?\",\"options\":[\"A\",\"B\",\"C\",\"D\"],\"answer\":2,\"explanation\":\"因为C\"}]}",
  ).unwrap()
  assert_true(qs.length() == 1)
  assert_true(qs[0].answer == 2)
  assert_true(qs[0].options[2] == "C")
  let qs2 = parse_questions_content(
    "{\"questions\":[{\"question\":\"Q?\",\"options\":[\"w1\",\"w2\"],\"answer\":\"B\"}]}",
  ).unwrap()
  assert_true(qs2[0].answer == 1)
  let ex = parse_expansion_content(
    "{\"title\":\"Branch\",\"en\":\"New text.\",\"zh\":\"新文本\"}",
  ).unwrap()
  assert_true(ex.title == "Branch" && ex.en == "New text.")
  assert_true(
    parse_translation_content("{\"translation\":\"中文\"}") == Ok("中文"),
  )
  assert_true(
    parse_translation_content("纯文本翻译") == Ok("纯文本翻译"),
  )
}

///|
test "self quiz generation" {
  let items : Array[QuizItem] = [
    { word: "apple", definition: "苹果", },
    { word: "book", definition: "书", },
    { word: "cat", definition: "猫", },
    { word: "dog", definition: "狗", },
    { word: "egg", definition: "蛋", },
    { word: "fish", definition: "鱼", },
  ]
  let qs = make_self_quiz(items, 5, 12345)
  assert_true(qs.length() == 5)
  for q in qs {
    assert_true(q.options.length() == 4)
    assert_true(q.answer >= 0 && q.answer < q.options.length())
    let uniq : Array[String] = []
    for o in q.options {
      assert_true(!uniq.contains(o))
      uniq.push(o)
    }
    assert_true(q.direction == "en2zh" || q.direction == "zh2en")
  }
  let empty = make_self_quiz(
    [
      { word: "apple", definition: "苹果", },
      { word: "book", definition: "书", },
    ],
    5,
    1,
  )
  assert_true(empty.is_empty())
}

///|
test "add/remove word helper" {
  let data = default_state()
  let w = make_word("testword", "t", "测试词", "manual", 1.0)
  let (data2, added) = add_word_to_book(data, "notebook", w)
  assert_true(added)
  assert_true(
    find_book(data2, "notebook").unwrap().word_ids.contains("testword"),
  )
  let data3 = remove_word_from_book(data2, "notebook", "testword")
  assert_true(find_word(data3, "testword") is None)
  let (data4, added2) = add_word_to_book(
    data3,
    "notebook",
    make_word("abandon", "p", "放弃", "manual", 1.0),
  )
  assert_true(!added2)
  assert_true(
    find_book(data4, "notebook").unwrap().word_ids.contains("abandon"),
  )
}

///|
test "mock translation response end to end" {
  let body = "{\"id\":\"mock-1\",\"object\":\"chat.completion\",\"choices\":[{\"index\":0,\"message\":{\"role\":\"assistant\",\"content\":\"{\\\"translation\\\":\\\"【模拟译文】Reading is a quiet journ…\\\"}\"},\"finish_reason\":\"stop\"}]}"
  let content = parse_chat_response(body).unwrap()
  assert_true(
    content ==
    "{\"translation\":\"【模拟译文】Reading is a quiet journ…\"}",
  )
  let zh = parse_translation_content(content)
  assert_true(zh == Ok("【模拟译文】Reading is a quiet journ…"))
}

///|
test "prefs tolerant parsing" {
  let base = default_prefs()
  assert_true(base.daily_review_goal == 20 && base.daily_new_limit == 20)
  let parsed = prefs_from_json("{\"daily_review_goal\":35}")
  assert_true(parsed.daily_review_goal == 35)
  assert_true(parsed.daily_new_limit == 20)
  let bad = prefs_from_json("not json")
  assert_true(bad == base)
  let clamped = prefs_from_json("{\"daily_new_limit\":999,\"theme\":\"neon\"}")
  assert_true(clamped.daily_new_limit == 100 && clamped.theme == "light")
  let roundtrip = prefs_from_json(
    prefs_to_json({ ..base, daily_review_goal: 42, theme: "dark", }),
  )
  assert_true(roundtrip.daily_review_goal == 42 && roundtrip.theme == "dark")
}

///|
test "goal progress" {
  assert_true(goal_progress_pct(0, 20) == 0)
  assert_true(goal_progress_pct(10, 20) == 50)
  assert_true(goal_progress_pct(30, 20) == 100)
  assert_true(goal_progress_pct(5, 0) == 100)
}

///|
test "backup roundtrip" {
  let data = default_state()
  let prefs = { ..default_prefs(), daily_review_goal: 33, theme: "dark", }
  let raw = make_backup(data, prefs)
  let decoded = parse_backup(raw).unwrap()
  assert_true(decoded.0 == data)
  assert_true(decoded.1 == prefs)
  assert_true(parse_backup("not json") is Err(_))
  assert_true(parse_backup("[1,2,3]") is Err(_))
  assert_true(parse_backup("{}") is Err(_))
  // 兼容直接导出的 PersistedState 对象
  let raw_state = @json.to_json(data).stringify()
  let decoded2 = parse_backup(raw_state).unwrap()
  assert_true(decoded2.0 == data)
  assert_true(decoded2.1 == default_prefs())
}

///|
test "sort_words modes" {
  let w1 = make_word("beta", "", "乙", "t", 10.0)
  let w2 = make_word("alpha", "", "甲", "t", 30.0)
  let w3 = {
    ..make_word("gamma", "", "丙", "t", 20.0),
    mastery: 3,
    srs: { ease: 2.5, interval: 3, reps: 2, due: 500.0, lapses: 0, },
  }
  let w4 = {
    ..make_word("delta", "", "丁", "t", 5.0),
    srs: { ease: 2.5, interval: 1, reps: 1, due: 100.0, lapses: 0, },
  }
  let words = [w1, w2, w3, w4]
  let ids = fn(arr : Array[Word]) -> Array[String] { arr.map(w => w.id) }
  assert_true(
    ids(sort_words(words, "alpha")) == ["alpha", "beta", "delta", "gamma"],
  )
  assert_true(
    ids(sort_words(words, "added")) == ["alpha", "gamma", "beta", "delta"],
  )
  assert_true(
    ids(sort_words(words, "mastery")) == ["alpha", "beta", "delta", "gamma"],
  )
  // due：新词（视为 0）在前，其后按到期时间升序
  assert_true(ids(sort_words(words, "due"))[0] == "alpha")
  assert_true(ids(sort_words(words, "due"))[1] == "beta")
  assert_true(ids(sort_words(words, "due"))[2] == "delta")
  assert_true(ids(sort_words(words, "due"))[3] == "gamma")
  // 不修改原数组顺序
  assert_true(ids(words) == ["beta", "alpha", "gamma", "delta"])
}

///|
test "upcoming due forecast buckets" {
  let day = day_ms()
  let now = 10.0 * day
  let mk = fn(due : Double) -> Word {
    {
      ..make_word("w", "", "词", "t", 1.0),
      srs: { ease: 2.5, interval: 1, reps: 1, due, lapses: 0, },
    }
  }
  let words = [
    mk(now - 100.0),
    mk(now + 0.5 * day),
    mk(now + 1.5 * day),
    mk(now + 7.5 * day),
    make_word("new", "", "新词", "t", 1.0),
  ]
  let counts = upcoming_due_counts(words, now, 7)
  assert_true(counts.length() == 8)
  assert_true(counts[0] == 1)
  assert_true(counts[1] == 1)
  assert_true(counts[2] == 1)
  let total = counts.iter().fold(init=0, (a, b) => a + b)
  assert_true(total == 3)
  assert_true(counts[7] == 0)
}

///|
test "tree markdown export" {
  let root : TreeNode = {
    id: "r",
    parent_id: "",
    root_id: "r",
    kind: @lib.ParagraphNode,
    label: "Root Para",
    en: "Root English paragraph.",
    zh: "根段落译文",
    created_at: 0.0,
  }
  let child : TreeNode = {
    id: "c1",
    parent_id: "r",
    root_id: "r",
    kind: @lib.ParagraphNode,
    label: "Child One",
    en: "Child English text.",
    zh: "",
    created_at: 0.0,
  }
  let grand : TreeNode = {
    id: "g1",
    parent_id: "c1",
    root_id: "r",
    kind: @lib.WordNode,
    label: "curious",
    en: "",
    zh: "",
    created_at: 0.0,
  }
  let md = tree_to_markdown([root, child, grand], "r")
  assert_true(md.has_prefix("# Root Para"))
  assert_true(md.contains("Root English paragraph."))
  assert_true(md.contains("**译文：** 根段落译文"))
  assert_true(md.contains("## Child One"))
  assert_true(md.contains("### curious"))
  assert_true(md.contains("> 类型：单词"))
  assert_true(tree_to_markdown([root], "missing") == "")
}

///|
test "parse_word_list handles quoted CSV and commas in definition" {
  let items = parse_word_list(
    "apple,\"a large, round fruit\"\n\"banana\",\"long, curved fruit\"\ncat,/kæt/,猫,动物\ndog\tˈdɔg\tsmall animal\n",
  )
  assert_true(items.length() == 4)
  assert_true(items[0].word == "apple")
  assert_true(items[0].definition == "a large, round fruit")
  assert_true(items[1].word == "banana")
  assert_true(items[1].definition == "long, curved fruit")
  assert_true(items[2].word == "cat")
  assert_true(items[2].phonetic == "kæt")
  assert_true(items[2].definition == "猫, 动物")
  assert_true(items[3].word == "dog")
  assert_true(items[3].phonetic == "ˈdɔg")
  assert_true(items[3].definition == "small animal")
}

///|
test "wrong question indices, retry quiz and wrong words" {
  let qs : Array[@lib.QuizQuestion] = [
    {
      prompt: "apple",
      options: ["苹果", "香蕉", "梨", "桃"],
      answer: 0,
      explanation: "",
      direction: "en2zh",
    },
    {
      prompt: "香蕉",
      options: ["apple", "banana", "pear", "peach"],
      answer: 1,
      explanation: "",
      direction: "zh2en",
    },
    {
      prompt: "pear",
      options: ["梨", "苹果", "桃", "香蕉"],
      answer: 0,
      explanation: "",
      direction: "en2zh",
    },
  ]
  let wrong = @lib.wrong_question_indices(qs, [1, 0, 0])
  assert_true(wrong == [0, 1])
  let retry = @lib.make_retry_quiz(qs, wrong, 42)
  assert_true(retry.length() == 2)
  assert_true(retry[0].prompt == "apple")
  assert_true(retry[0].options[retry[0].answer] == "苹果")
  assert_true(retry[1].prompt == "香蕉")
  assert_true(retry[1].options[retry[1].answer] == "banana")
  let words = @lib.wrong_words_from_quiz(qs, [1, 0, 0])
  assert_true(words == ["apple", "banana"])
}

///|
test "learning marks and text quiz items connect reading to vocabulary" {
  let now = 1000000.0
  let w1 = make_word("apple", "", "苹果", "t", now)
  let w2 = {
    ..make_word("banana", "", "香蕉", "t", now),
    srs: { ease: 2.5, interval: 1, reps: 1, due: now - 100.0, lapses: 0, },
  }
  let w3 = make_word("pear", "", "", "t", now)
  let nb : @lib.WordBook = {
    id: @lib.notebook_id(),
    name: "生词本",
    word_ids: ["apple"],
    builtin: true,
  }
  let data = { ..default_state(), words: [w1, w2, w3], books: [nb], }
  let (saved, due) = @lib.learning_marks(data, now)
  assert_true(saved == ["apple"])
  assert_true(due == ["banana"])
  let items = @lib.text_quiz_items(
    data, "Apple and banana, apple again! Unknownword and pear.",
  )
  assert_true(items.length() == 2)
  assert_true(items[0].word == "apple")
  assert_true(items[0].definition == "苹果")
  assert_true(items[1].word == "banana")
  assert_true(items[1].definition == "香蕉")
}
