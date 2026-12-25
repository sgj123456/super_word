///|
/// 状态更新 reducer：处理所有 Msg，返回新 Model 与 Cmd。
const LLM_NOT_CONFIGURED : String = "请先在「设置」页填写 LLM 的 API Base URL、API Key 与模型名称并保存。"

// ---------- 持久化 ----------

///|
fn save_cmd(data : PersistedState) -> Cmd {
  let text = @json.to_json(data).stringify()
  @rabbita.effect(fn() noraise { persistent_set(text) })
}

///|
fn save_prefs_cmd(prefs : Prefs) -> Cmd {
  let text = @lib.prefs_to_json(prefs)
  @rabbita.effect(fn() noraise { prefs_set(text) })
}

///|
fn load_prefs() -> Prefs {
  @lib.prefs_from_json(prefs_get())
}

///|
fn normalize_loaded(data : PersistedState) -> PersistedState {
  let mut out = data
  if @lib.find_book(out, @lib.notebook_id()) is None {
    let nb : WordBook = {
      id: @lib.notebook_id(),
      name: "生词本",
      word_ids: [],
      builtin: true,
    }
    let books = [nb]
    for b in out.books {
      books.push(b)
    }
    out = { ..out, books, }
  }
  out
}

///|
fn load_state() -> PersistedState {
  let raw = persistent_get()
  if raw == "" {
    return @lib.default_state()
  }
  let json = @json.parse(raw) catch { _ => return @lib.default_state() }
  let data : PersistedState = @json.from_json(json) catch {
    _ => return @lib.default_state()
  }
  normalize_loaded(data)
}

// ---------- 通用辅助 ----------

///|
fn err_text(e : Error) -> String {
  e.to_string()
}

///|
fn llm_content(result : Result[String, Error]) -> Result[String, String] {
  match result {
    Err(e) => Err(err_text(e))
    Ok(body) => @lib.parse_chat_response(body)
  }
}

///|
fn llm_config_ok(cfg : LlmConfig) -> Bool {
  cfg.base_url.trim().to_owned() != "" &&
  cfg.api_key.trim().to_owned() != "" &&
  cfg.model.trim().to_owned() != ""
}

///|
fn llm_cmd(
  emit : Emit[Msg],
  cfg : LlmConfig,
  messages : Array[(String, String)],
  make_msg : (Result[String, Error]) -> Msg,
) -> Cmd {
  let url = if cfg.proxy_url.trim().to_owned() == "" {
    "/api/chat"
  } else {
    cfg.proxy_url.trim().to_owned()
  }
  let body = @lib.chat_body(
    cfg.base_url,
    cfg.api_key,
    cfg.model,
    cfg.temperature,
    messages,
  )
  @http.post(url).with_json(body).expect_text(emit.map(make_msg))
}

///|
fn dict_def(word_id : String) -> String {
  match dict_lookup(word_id) {
    Some(e) => e.t
    None => ""
  }
}

///|
fn dict_phon(word_id : String) -> String {
  match dict_lookup(word_id) {
    Some(e) => e.p
    None => ""
  }
}

///|
fn fill_word_from_dict(w : Word, def_fallback : String) -> Word {
  let mut out = w
  if out.definition == "" {
    let d = if def_fallback != "" { def_fallback } else { dict_def(out.id) }
    out = { ..out, definition: d, }
  }
  if out.phonetic == "" {
    out = { ..out, phonetic: dict_phon(out.id), }
  }
  out
}

///|
fn make_lookup_word(
  word_id : String,
  def_fallback : String,
  now : Double,
) -> Word {
  let def = if def_fallback != "" { def_fallback } else { dict_def(word_id) }
  @lib.make_word(word_id, dict_phon(word_id), def, "查词", now)
}

///|
fn find_doc(data : PersistedState, doc_id : String) -> ReadingDoc? {
  for d in data.docs {
    if d.id == doc_id {
      return Some(d)
    }
  }
  None
}

///|
fn set_doc_translation(
  data : PersistedState,
  doc_id : String,
  idx : Int32,
  text : String,
) -> PersistedState {
  let docs = data.docs.map(d => {
    if d.id == doc_id {
      let tr = d.translations.copy()
      while tr.length() <= idx {
        tr.push("")
      }
      if idx >= 0 && idx < tr.length() {
        tr[idx] = text
      }
      { ..d, translations: tr, }
    } else {
      d
    }
  })
  { ..data, docs, }
}

///|
fn append_quiz_record(
  data : PersistedState,
  kind : String,
  detail : String,
  score : Int32,
  total : Int32,
) -> PersistedState {
  let rec : QuizRecord = { date: current_today(), score, total, kind, detail, }
  append_quiz_records(data, rec)
}

///|
fn append_quiz_records(
  data : PersistedState,
  rec : QuizRecord,
) -> PersistedState {
  let records = data.quiz_records.copy()
  records.push(rec)
  // 只保留最近 100 条记录
  while records.length() > 100 {
    let _ = records.remove(0)
  }
  { ..data, quiz_records: records, }
}

///|
fn find_node(nodes : Array[TreeNode], id : String) -> TreeNode? {
  for n in nodes {
    if n.id == id {
      return Some(n)
    }
  }
  None
}

///|
fn node_context(nodes : Array[TreeNode], node : TreeNode) -> String {
  let chain : Array[String] = []
  let mut cur = node.parent_id
  let mut steps = 0
  while cur != "" && steps < 200 {
    match find_node(nodes, cur) {
      Some(p) => {
        let en = if p.en.length() > 400 {
          p.en[:400].to_owned() + "…"
        } else {
          p.en
        }
        let line = if en == "" { p.label } else { "\{p.label}：\{en}" }
        chain.push(line)
        cur = p.parent_id
      }
      None => cur = ""
    }
    steps += 1
  }
  chain.rev().join("\n")
}

///|
fn subtree_ids(nodes : Array[TreeNode], root_id : String) -> Array[String] {
  let ids : Array[String] = [root_id]
  let mut i = 0
  while i < ids.length() {
    let cur = ids[i]
    for n in nodes {
      if n.parent_id == cur && !ids.contains(n.id) {
        ids.push(n.id)
      }
    }
    i += 1
  }
  ids
}

///|
fn first_root_id(nodes : Array[TreeNode], exclude : Array[String]) -> String {
  for n in nodes {
    if n.parent_id == "" && !exclude.contains(n.id) {
      return n.id
    }
  }
  ""
}

///|
fn extract_words_input(input : String) -> Array[String] {
  let out : Array[String] = []
  for tok in @lib.tokenize(input) {
    if tok.is_word && !out.contains(tok.key) {
      out.push(tok.key)
    }
  }
  out
}

///|
fn truncate_label(text : String) -> String {
  let t = text.trim().to_owned()
  if t.length() > 42 {
    t[:42].to_owned() + "…"
  } else {
    t
  }
}

///|
fn parse_goal_input(text : String, fallback : Int32) -> Int32 {
  let t = text.trim().to_owned()
  if t == "" {
    return fallback
  }
  let n = digits_only(t)
  if n < 0 {
    fallback
  } else {
    n
  }
}

///|
fn digits_only(s : String) -> Int32 {
  let mut n = 0
  for c in s {
    let d = c.to_int() - '0'.to_int()
    if d >= 0 && d <= 9 {
      n = n * 10 + d
    } else {
      return -1
    }
  }
  n
}

///|
fn parse_temperature(text : String) -> Double {
  let t = text.trim().to_owned()
  let parts : Array[String] = []
  for p in t.split(".") {
    parts.push(p.to_owned())
  }
  if parts.is_empty() {
    return 0.7
  }
  let whole = digits_only(parts[0])
  if whole < 0 {
    return 0.7
  }
  let mut v = whole.to_double()
  if parts.length() >= 2 && parts[1].length() > 0 {
    let frac_str = parts[1]
    if frac_str.length() <= 6 {
      let frac = digits_only(frac_str)
      if frac >= 0 {
        let mut scale = 1.0
        for _ in 0..<frac_str.length() {
          scale *= 10.0
        }
        v = v + frac.to_double() / scale
      }
    }
  }
  v.max(0.0).min(2.0)
}

// ---------- 查词辅助 ----------

///|
fn look_lookup_word(model : Model) -> Word? {
  @lib.find_word(model.data, model.lookup_word)
}

///|
fn in_notebook(data : PersistedState, word_id : String) -> Bool {
  match @lib.find_book(data, @lib.notebook_id()) {
    Some(b) => b.word_ids.contains(word_id)
    None => false
  }
}

///|
fn lookup_explain_fallback(model : Model, wid : String) -> String {
  if model.explain_word == wid && model.explain_result != "" {
    model.explain_result
  } else {
    ""
  }
}

// ---------- 主 reducer ----------

///|
fn apply(model : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
  match msg {
    Nav(page) => ({ ..model, page, }, none)
    // ----- 跨功能联动入口 -----
    LookupToPassage(word) => {
      let wid = @lib.normalize_word(word)
      if wid == "" {
        (model, none)
      } else {
        (
          {
            ..model,
            page: Passage,
            passage_words: wid,
            passage_error: "",
            lookup_word: "",
            lookup_msg: "",
          },
          none,
        )
      }
    }
    GoReviewNow => {
      let (m2, cmd) = apply(model, ReviewStart, emit)
      ({ ..m2, page: Review, }, cmd)
    }
    GoWordbooks =>
      (
        {
          ..model,
          page: Wordbooks,
          word_filter: -1,
          word_search: "",
          word_page: 0,
        },
        none,
      )
    GoWordbooksFilter(level) =>
      (
        {
          ..model,
          page: Wordbooks,
          word_filter: level,
          word_search: "",
          word_page: 0,
        },
        none,
      )
    DictLoaded(result) =>
      match result {
        Ok(raw) => {
          let count = dict_load_raw(raw)
          if count < 0 {
            (
              {
                ..model,
                dict_loaded: false,
                dict_error: "词典数据解析失败",
              },
              none,
            )
          } else {
            ({ ..model, dict_loaded: true, dict_error: "", }, none)
          }
        }
        Err(e) =>
          (
            { ..model, dict_error: "词典加载失败：\{err_text(e)}", },
            none,
          )
      }
    // ----- 查词 -----
    LookupQuery(q) => ({ ..model, lookup_query: q, }, none)
    LookupWord(w) => {
      let wid = @lib.normalize_word(w)
      (
        {
          ..model,
          lookup_word: wid,
          lookup_msg: "",
          explain_word: "",
          explain_loading: false,
          explain_result: "",
          explain_error: "",
        },
        none,
      )
    }
    LookupClose => ({ ..model, lookup_word: "", lookup_msg: "", }, none)
    LookupAddToNotebook => {
      let wid = model.lookup_word
      if wid == "" {
        (model, none)
      } else {
        let already = in_notebook(model.data, wid)
        let fallback = lookup_explain_fallback(model, wid)
        let w = match look_lookup_word(model) {
          Some(old) => fill_word_from_dict(old, fallback)
          None => make_lookup_word(wid, fallback, current_now())
        }
        let (data2, _) = @lib.add_word_to_book(
          model.data,
          @lib.notebook_id(),
          w,
        )
        (
          {
            ..model,
            data: data2,
            lookup_msg: if already {
              "该词已在生词本中"
            } else {
              "已加入生词本"
            },
          },
          none,
        )
      }
    }
    LookupMastery(m) => {
      let wid = model.lookup_word
      if wid == "" {
        (model, none)
      } else {
        let fallback = lookup_explain_fallback(model, wid)
        let w = match look_lookup_word(model) {
          Some(old) => {
            let filled = fill_word_from_dict(old, fallback)
            { ..filled, mastery: m, }
          }
          None => {
            let base = make_lookup_word(wid, fallback, current_now())
            { ..base, mastery: m, }
          }
        }
        let (data2, _) = @lib.add_word_to_book(
          model.data,
          @lib.notebook_id(),
          w,
        )
        let data3 = @lib.update_word(data2, w)
        (
          {
            ..model,
            data: data3,
            lookup_msg: "掌握度已设为「\{mastery_label(m)}」",
          },
          none,
        )
      }
    }
    ExplainStart(word) => {
      let wid = @lib.normalize_word(word)
      if wid == "" {
        (model, none)
      } else if !llm_config_ok(model.data.llm) {
        (
          {
            ..model,
            explain_word: wid,
            explain_error: LLM_NOT_CONFIGURED,
            explain_result: "",
            explain_loading: false,
          },
          none,
        )
      } else {
        let msgs = @lib.explain_messages(wid)
        let cmd = llm_cmd(emit, model.data.llm, msgs, r => ExplainDone(r))
        (
          {
            ..model,
            explain_word: wid,
            explain_loading: true,
            explain_result: "",
            explain_error: "",
          },
          cmd,
        )
      }
    }
    ExplainDone(result) =>
      match llm_content(result) {
        Ok(content) => {
          let text = @lib.parse_explain_content(content)
          if text == "" {
            (
              {
                ..model,
                explain_loading: false,
                explain_error: "LLM 未返回有效解释",
              },
              none,
            )
          } else {
            (
              {
                ..model,
                explain_loading: false,
                explain_result: text,
                explain_error: "",
              },
              none,
            )
          }
        }
        Err(e) =>
          (
            {
              ..model,
              explain_loading: false,
              explain_error: "解释失败：\{e}",
            },
            none,
          )
      }
    // ----- 词库 -----
    BookSelect(id) =>
      (
        {
          ..model,
          book_id: id,
          word_search: "",
          word_filter: -1,
          word_page: 0,
          import_msg: "",
        },
        none,
      )
    NewBookName(s) => ({ ..model, new_book_name: s, }, none)
    BookCreate => {
      let name = model.new_book_name.trim().to_owned()
      if name == "" {
        ({ ..model, import_msg: "请输入词库名称", }, none)
      } else {
        let (id, data1) = @lib.next_id(model.data, "book")
        let book : WordBook = { id, name, word_ids: [], builtin: false, }
        let books = data1.books.copy()
        books.push(book)
        let data2 = { ..data1, books, }
        (
          {
            ..model,
            data: data2,
            book_id: id,
            new_book_name: "",
            import_msg: "词库已创建",
          },
          none,
        )
      }
    }
    BookDelete(id) =>
      match @lib.find_book(model.data, id) {
        Some(book) if !book.builtin &&
          ask_confirm(
            "确定删除词库「\{book.name}」吗？其中未在其他词库出现的单词也会被移除。",
          ) => {
          let data1 = {
            ..model.data,
            books: model.data.books.filter(b => b.id != id),
          }
          let data2 = @lib.cleanup_words(data1)
          let next_book = if model.book_id == id {
            match @lib.find_book(data2, @lib.notebook_id()) {
              Some(_) => @lib.notebook_id()
              None =>
                if data2.books.length() > 0 {
                  data2.books[0].id
                } else {
                  ""
                }
            }
          } else {
            model.book_id
          }
          ({ ..model, data: data2, book_id: next_book, }, none)
        }
        _ => (model, none)
      }
    ImportText(s) => ({ ..model, import_text: s, import_msg: "", }, none)
    ImportSubmit => {
      let parsed = @lib.parse_word_list(model.import_text)
      if parsed.is_empty() {
        (
          {
            ..model,
            import_msg: "没有解析到有效单词，请检查输入格式。",
          },
          none,
        )
      } else {
        let book_id = if @lib.find_book(model.data, model.book_id) is Some(_) {
          model.book_id
        } else {
          @lib.notebook_id()
        }
        let book_name = match @lib.find_book(model.data, book_id) {
          Some(b) => b.name
          None => "导入"
        }
        let mut data = model.data
        let mut added = 0
        let mut skipped = 0
        let now = current_now()
        for item in parsed {
          let entry = dict_lookup(item.word)
          let def = if item.definition != "" {
            item.definition
          } else {
            match entry {
              Some(e) => e.t
              None => ""
            }
          }
          let phon = if item.phonetic != "" {
            item.phonetic
          } else {
            match entry {
              Some(e) => e.p
              None => ""
            }
          }
          let w = @lib.make_word(
            item.word,
            phon,
            def,
            "导入（\{book_name}）",
            now,
          )
          let (d2, is_new) = @lib.add_word_to_book(data, book_id, w)
          data = d2
          if is_new {
            added += 1
          } else {
            skipped += 1
          }
        }
        (
          {
            ..model,
            data,
            import_text: "",
            import_msg: "导入完成：新增 \{added} 个单词，跳过 \{skipped} 个（已存在或重复）。",
          },
          none,
        )
      }
    }
    ImportPickFile =>
      if model.file_loading {
        (model, none)
      } else {
        let cmd = @rabbita.attempt(r => emit(ImportFileDone(r)), async fn() {
          read_text_file_async().wait()
        })
        ({ ..model, file_loading: true, }, cmd)
      }
    ImportFileDone(result) => {
      let m = { ..model, file_loading: false, }
      match result {
        Ok(text) =>
          if text.trim().to_owned() == "" {
            ({ ..m, import_msg: "未选择文件", }, none)
          } else {
            (
              {
                ..m,
                import_text: text,
                import_msg: "已读取文件内容，请点击「导入到当前词库」",
              },
              none,
            )
          }
        Err(e) =>
          ({ ..m, import_msg: "读取文件失败：\{err_text(e)}", }, none)
      }
    }
    ImportClear => ({ ..model, import_text: "", import_msg: "", }, none)
    WordSearch(s) => ({ ..model, word_search: s, word_page: 0, }, none)
    WordFilter(f) => ({ ..model, word_filter: f, word_page: 0, }, none)
    WordSort(mode) => ({ ..model, word_sort: mode, word_page: 0, }, none)
    WordPage(p) => ({ ..model, word_page: p.max(0), }, none)
    WordDelete(word_id) => {
      let data2 = @lib.remove_word_from_book(model.data, model.book_id, word_id)
      ({ ..model, data: data2, }, none)
    }
    WordMastery(id, m) =>
      match @lib.find_word(model.data, id) {
        Some(w) => {
          let nw = { ..w, mastery: m, }
          ({ ..model, data: @lib.update_word(model.data, nw), }, none)
        }
        None => (model, none)
      }
    WordEditStart(id) =>
      match @lib.find_word(model.data, id) {
        Some(w) =>
          (
            {
              ..model,
              edit_word_id: id,
              edit_word_def: w.definition,
              edit_word_phon: w.phonetic,
            },
            none,
          )
        None => (model, none)
      }
    WordEditDef(s) => ({ ..model, edit_word_def: s, }, none)
    WordEditPhon(s) => ({ ..model, edit_word_phon: s, }, none)
    WordEditCancel =>
      (
        { ..model, edit_word_id: "", edit_word_def: "", edit_word_phon: "", },
        none,
      )
    WordEditSave => {
      let id = model.edit_word_id
      match @lib.find_word(model.data, id) {
        Some(w) => {
          let nw = {
            ..w,
            definition: model.edit_word_def.trim().to_owned(),
            phonetic: model.edit_word_phon.trim().to_owned(),
          }
          (
            {
              ..model,
              data: @lib.update_word(model.data, nw),
              edit_word_id: "",
              edit_word_def: "",
              edit_word_phon: "",
            },
            none,
          )
        }
        None => ({ ..model, edit_word_id: "", }, none)
      }
    }
    // ----- 复习 -----
    ReviewStart => {
      let now = current_now()
      let queue = @lib.build_review_queue(
        model.data.words,
        now,
        model.prefs.daily_new_limit,
      )
      (
        {
          ..model,
          review_queue: queue,
          review_index: 0,
          review_revealed: false,
          review_ok: 0,
          review_total: 0,
        },
        none,
      )
    }
    ReviewReveal => ({ ..model, review_revealed: true, }, none)
    ReviewRate(grade) =>
      if model.review_index >= model.review_queue.length() {
        (model, none)
      } else {
        let wid = model.review_queue[model.review_index]
        let now = current_now()
        let mut data = model.data
        match @lib.find_word(data, wid) {
          Some(w) => {
            let nw = { ..w, srs: @lib.srs_review(w.srs, grade, now), }
            data = @lib.update_word(data, nw)
          }
          None => ()
        }
        let new_logs = @lib.record_review(
          data.review_logs,
          current_today(),
          grade >= 1,
        )
        data = { ..data, review_logs: new_logs, }
        (
          {
            ..model,
            data,
            review_index: model.review_index + 1,
            review_revealed: false,
            review_ok: model.review_ok + (if grade >= 1 { 1 } else { 0 }),
            review_total: model.review_total + 1,
          },
          none,
        )
      }
    // ----- 自测 -----
    QuizScope(scope) => ({ ..model, quiz_scope: scope, }, none)
    QuizCount(n) => ({ ..model, quiz_count: n.clamp(min=1, max=50), }, none)
    QuizStart => {
      let source = if quiz_scope_valid(model) {
        quiz_scope_words(model)
      } else {
        model.data.words
      }
      let items : Array[QuizItem] = []
      for w in source {
        if w.definition != "" && w.word != "" {
          items.push({ word: w.word, definition: w.definition, })
        }
      }
      let qs = @lib.make_self_quiz(
        items,
        model.quiz_count,
        current_now().to_int(),
      )
      let answers : Array[Int32] = []
      for _ in 0..<qs.length() {
        answers.push(-1)
      }
      (
        {
          ..model,
          quiz_questions: qs,
          quiz_answers: answers,
          quiz_saved: false,
          quiz_wrong_words: [],
          quiz_msg: "",
        },
        none,
      )
    }
    QuizAnswer(qi, oi) =>
      if qi < 0 ||
        qi >= model.quiz_questions.length() ||
        model.quiz_answers[qi] != -1 {
        (model, none)
      } else {
        let answers = model.quiz_answers.copy()
        answers[qi] = oi
        let mut all_done = true
        for a in answers {
          if a == -1 {
            all_done = false
          }
        }
        let mut data = model.data
        let mut saved = model.quiz_saved
        let mut wrong_words = model.quiz_wrong_words
        if all_done && !model.quiz_saved {
          let mut score = 0
          for i in 0..<model.quiz_questions.length() {
            if answers[i] == model.quiz_questions[i].answer {
              score += 1
            }
          }
          data = append_quiz_record(
            data,
            "自测练习",
            "单词自测",
            score,
            model.quiz_questions.length(),
          )
          wrong_words = @lib.wrong_words_from_quiz(
            model.quiz_questions,
            answers,
          )
          saved = true
        }
        (
          {
            ..model,
            quiz_answers: answers,
            quiz_saved: saved,
            quiz_wrong_words: wrong_words,
            data,
          },
          none,
        )
      }
    QuizRetry => {
      let wrong = @lib.wrong_question_indices(
        model.quiz_questions,
        model.quiz_answers,
      )
      if wrong.is_empty() {
        (model, none)
      } else {
        let qs = @lib.make_retry_quiz(
          model.quiz_questions,
          wrong,
          current_now().to_int(),
        )
        let answers : Array[Int32] = []
        for _ in 0..<qs.length() {
          answers.push(-1)
        }
        (
          {
            ..model,
            quiz_questions: qs,
            quiz_answers: answers,
            quiz_saved: false,
            quiz_wrong_words: [],
            quiz_msg: "已生成 \{qs.length()} 道错题重练题。",
          },
          none,
        )
      }
    }
    QuizWrongToNotebook => {
      let mut data = model.data
      let mut added = 0
      for w in model.quiz_wrong_words {
        let existing = @lib.find_word_by_text(data, w)
        let entry = match existing {
          Some(old) => old
          None =>
            match dict_lookup(w) {
              Some(d) => @lib.make_word(w, d.p, d.t, "错题本", current_now())
              None => @lib.make_word(w, "", "", "错题本", current_now())
            }
        }
        if !in_notebook(data, entry.id) {
          let (d2, _) = @lib.add_word_to_book(data, @lib.notebook_id(), entry)
          data = d2
          if in_notebook(data, entry.id) {
            added += 1
          }
        }
      }
      (
        {
          ..model,
          data,
          quiz_msg: if added > 0 {
            "已将 \{added} 个错题单词加入生词本。"
          } else {
            "错题单词均已在生词本中。"
          },
        },
        none,
      )
    }
    QuizReset =>
      (
        {
          ..model,
          quiz_questions: [],
          quiz_answers: [],
          quiz_saved: false,
          quiz_wrong_words: [],
          quiz_msg: "",
        },
        none,
      )
    DocQuizStart =>
      match find_doc(model.data, model.doc_id) {
        None => (model, none)
        Some(doc) => {
          let items = @lib.text_quiz_items(model.data, doc.content)
          if items.length() < 4 {
            (model, none)
          } else {
            let qs = @lib.make_self_quiz(
              items,
              model.quiz_count,
              current_now().to_int(),
            )
            let answers : Array[Int32] = []
            for _ in 0..<qs.length() {
              answers.push(-1)
            }
            let custom_words : Array[String] = []
            for it in items {
              custom_words.push(@lib.normalize_word(it.word))
            }
            (
              {
                ..model,
                page: Quiz,
                quiz_questions: qs,
                quiz_answers: answers,
                quiz_saved: false,
                quiz_wrong_words: [],
                quiz_msg: "",
                quiz_scope: "custom",
                quiz_custom_words: custom_words,
                quiz_custom_label: "文档：\{doc.title}",
              },
              none,
            )
          }
        }
      }
    // ----- 阅读器 -----
    DocSelect(id) =>
      (
        {
          ..model,
          doc_id: id,
          doc_translating: -1,
          doc_translate_error: "",
          rq_source_label: "",
          rq_questions: [],
          rq_answers: [],
          rq_error: "",
          rq_saved: false,
        },
        none,
      )
    DocImportTitle(s) => ({ ..model, doc_import_title: s, }, none)
    DocImportText(s) =>
      ({ ..model, doc_import_text: s, doc_import_msg: "", }, none)
    DocImportSubmit => {
      let content = model.doc_import_text.trim().to_owned()
      if content == "" {
        (
          {
            ..model,
            doc_import_msg: "请粘贴英文文本或选择 .txt 文件",
          },
          none,
        )
      } else {
        let paras = @lib.split_paragraphs(content)
        let tr : Array[String] = []
        for _ in 0..<paras.length() {
          tr.push("")
        }
        let title = if model.doc_import_title.trim().to_owned() == "" {
          "未命名文档"
        } else {
          model.doc_import_title.trim().to_owned()
        }
        let (id, data1) = @lib.next_id(model.data, "doc")
        let doc : ReadingDoc = { id, title, content, translations: tr, }
        let docs = data1.docs.copy()
        docs.push(doc)
        let data2 = { ..data1, docs, }
        (
          {
            ..model,
            data: data2,
            doc_id: id,
            doc_import_title: "",
            doc_import_text: "",
            doc_import_msg: "导入成功，共 \{paras.length()} 段。",
          },
          none,
        )
      }
    }
    DocImportPickFile =>
      if model.file_loading {
        (model, none)
      } else {
        let cmd = @rabbita.attempt(r => emit(DocImportFileDone(r)), async fn() {
          read_text_file_async().wait()
        })
        ({ ..model, file_loading: true, }, cmd)
      }
    DocImportFileDone(result) => {
      let m = { ..model, file_loading: false, }
      match result {
        Ok(text) =>
          if text.trim().to_owned() == "" {
            ({ ..m, doc_import_msg: "未选择文件", }, none)
          } else {
            (
              {
                ..m,
                doc_import_text: text,
                doc_import_msg: "已读取文件内容，请点击「导入为阅读文档」",
              },
              none,
            )
          }
        Err(e) =>
          (
            { ..m, doc_import_msg: "读取文件失败：\{err_text(e)}", },
            none,
          )
      }
    }
    DocDelete(id) =>
      match find_doc(model.data, id) {
        Some(doc) if ask_confirm("确定删除文档「\{doc.title}」吗？") => {
          let data2 = {
            ..model.data,
            docs: model.data.docs.filter(d => d.id != id),
          }
          let next_id = if model.doc_id == id {
            if data2.docs.length() > 0 {
              data2.docs[0].id
            } else {
              ""
            }
          } else {
            model.doc_id
          }
          (
            {
              ..model,
              data: data2,
              doc_id: next_id,
              rq_questions: [],
              rq_answers: [],
              rq_source_label: "",
              rq_error: "",
            },
            none,
          )
        }
        _ => (model, none)
      }
    DocTranslatePara(idx) =>
      match find_doc(model.data, model.doc_id) {
        None => (model, none)
        Some(doc) => {
          let paras = @lib.doc_paragraphs(doc)
          if idx < 0 || idx >= paras.length() {
            (model, none)
          } else if !llm_config_ok(model.data.llm) {
            ({ ..model, doc_translate_error: LLM_NOT_CONFIGURED, }, none)
          } else if model.doc_translating >= 0 {
            (model, none)
          } else {
            let msgs = @lib.translate_messages(paras[idx])
            let cmd = llm_cmd(emit, model.data.llm, msgs, r => {
              DocTranslateDone(idx, r)
            })
            ({ ..model, doc_translating: idx, doc_translate_error: "", }, cmd)
          }
        }
      }
    DocTranslateDone(idx, result) => {
      let m = { ..model, doc_translating: -1, }
      match llm_content(result) {
        Ok(content) =>
          match @lib.parse_translation_content(content) {
            Ok(zh) => {
              let data2 = set_doc_translation(model.data, model.doc_id, idx, zh)
              ({ ..m, data: data2, doc_translate_error: "", }, none)
            }
            Err(e) => ({ ..m, doc_translate_error: e, }, none)
          }
        Err(e) => ({ ..m, doc_translate_error: "翻译失败：\{e}", }, none)
      }
    }
    DocQuestionsStart(para_idx) =>
      match find_doc(model.data, model.doc_id) {
        None => (model, none)
        Some(doc) => {
          let paras = @lib.doc_paragraphs(doc)
          let mut text = ""
          let mut label = ""
          if para_idx >= 0 && para_idx < paras.length() {
            text = paras[para_idx]
            label = "\{doc.title}（第 \{para_idx + 1} 段）"
          } else {
            text = paras.join("\n\n")
            label = "\{doc.title}（全文）"
          }
          if text.trim().to_owned() == "" {
            ({ ..model, rq_error: "没有可用的文本", }, none)
          } else if !llm_config_ok(model.data.llm) {
            (
              {
                ..model,
                rq_source_label: label,
                rq_questions: [],
                rq_answers: [],
                rq_loading: false,
                rq_error: LLM_NOT_CONFIGURED,
                rq_saved: false,
              },
              none,
            )
          } else if model.rq_loading {
            (model, none)
          } else {
            let msgs = @lib.questions_messages(text, 4)
            let cmd = llm_cmd(emit, model.data.llm, msgs, r => {
              RqQuestionsDone(r)
            })
            (
              {
                ..model,
                rq_source_label: label,
                rq_questions: [],
                rq_answers: [],
                rq_loading: true,
                rq_error: "",
                rq_saved: false,
              },
              cmd,
            )
          }
        }
      }
    // ----- 阅读理解题 -----
    RqAnswer(qi, oi) =>
      if qi < 0 ||
        qi >= model.rq_questions.length() ||
        model.rq_answers[qi] != -1 {
        (model, none)
      } else {
        let answers = model.rq_answers.copy()
        answers[qi] = oi
        let mut all_done = true
        for a in answers {
          if a == -1 {
            all_done = false
          }
        }
        let mut data = model.data
        let mut saved = model.rq_saved
        if all_done && !model.rq_saved {
          let mut score = 0
          for i in 0..<model.rq_questions.length() {
            if answers[i] == model.rq_questions[i].answer {
              score += 1
            }
          }
          data = append_quiz_record(
            data,
            "阅读理解",
            model.rq_source_label,
            score,
            model.rq_questions.length(),
          )
          saved = true
        }
        ({ ..model, rq_answers: answers, rq_saved: saved, data, }, none)
      }
    RqReset =>
      (
        {
          ..model,
          rq_questions: [],
          rq_answers: [],
          rq_error: "",
          rq_loading: false,
          rq_saved: false,
        },
        none,
      )
    RqQuestionsDone(result) => {
      let m = { ..model, rq_loading: false, }
      match llm_content(result) {
        Ok(content) =>
          match @lib.parse_questions_content(content) {
            Ok(qs) => {
              let answers : Array[Int32] = []
              for _ in 0..<qs.length() {
                answers.push(-1)
              }
              (
                {
                  ..m,
                  rq_questions: qs,
                  rq_answers: answers,
                  rq_error: "",
                  rq_saved: false,
                },
                none,
              )
            }
            Err(e) => ({ ..m, rq_error: e, }, none)
          }
        Err(e) => ({ ..m, rq_error: "生成题目失败：\{e}", }, none)
      }
    }
    RqFromPassage =>
      match model.passage_result {
        None => ({ ..model, rq_error: "请先生成英文短文", }, none)
        Some(p) => {
          let label = "短文：\{p.title}"
          if !llm_config_ok(model.data.llm) {
            (
              {
                ..model,
                rq_source_label: label,
                rq_questions: [],
                rq_answers: [],
                rq_loading: false,
                rq_error: LLM_NOT_CONFIGURED,
                rq_saved: false,
              },
              none,
            )
          } else if model.rq_loading {
            (model, none)
          } else {
            let msgs = @lib.questions_messages(p.passage, 4)
            let cmd = llm_cmd(emit, model.data.llm, msgs, r => {
              RqQuestionsDone(r)
            })
            (
              {
                ..model,
                rq_source_label: label,
                rq_questions: [],
                rq_answers: [],
                rq_loading: true,
                rq_error: "",
                rq_saved: false,
              },
              cmd,
            )
          }
        }
      }
    // ----- 短文生成 -----
    PassageWords(s) => ({ ..model, passage_words: s, }, none)
    PassageTopic(s) => ({ ..model, passage_topic: s, }, none)
    PassageLength(s) => ({ ..model, passage_length: s, }, none)
    PassageGenerate => {
      let words = extract_words_input(model.passage_words)
      if words.is_empty() {
        (
          {
            ..model,
            passage_error: "请至少输入一个目标单词（可多选或输入多个单词）。",
          },
          none,
        )
      } else if !llm_config_ok(model.data.llm) {
        ({ ..model, passage_error: LLM_NOT_CONFIGURED, }, none)
      } else if model.passage_loading {
        (model, none)
      } else {
        let msgs = @lib.passage_messages(
          words,
          model.passage_topic,
          model.passage_length,
        )
        let cmd = llm_cmd(emit, model.data.llm, msgs, r => PassageDone(r))
        ({ ..model, passage_loading: true, passage_error: "", }, cmd)
      }
    }
    PassageDone(result) => {
      let m = { ..model, passage_loading: false, }
      match llm_content(result) {
        Ok(content) =>
          match @lib.parse_passage_content(content) {
            Ok(draft) => {
              let words = extract_words_input(model.passage_words)
              let (id, data1) = @lib.next_id(model.data, "passage")
              let p : Passage = {
                id,
                title: draft.title,
                en: draft.passage,
                zh: draft.zh,
                words,
                created_at: current_now(),
              }
              let passages = data1.passages.copy()
              passages.push(p)
              let data2 = { ..data1, passages, }
              (
                {
                  ..m,
                  data: data2,
                  passage_result: Some(draft),
                  passage_error: "",
                },
                none,
              )
            }
            Err(e) => ({ ..m, passage_error: e, }, none)
          }
        Err(e) => ({ ..m, passage_error: "生成短文失败：\{e}", }, none)
      }
    }
    PassageClear =>
      ({ ..model, passage_result: None, passage_error: "", }, none)
    PassageToDoc =>
      match model.passage_result {
        None => (model, none)
        Some(p) => {
          let paras = @lib.split_paragraphs(p.passage)
          let tr : Array[String] = []
          for _ in 0..<paras.length() {
            tr.push("")
          }
          if tr.length() > 0 && p.zh != "" {
            tr[0] = p.zh
          }
          let (id, data1) = @lib.next_id(model.data, "doc")
          let doc : ReadingDoc = {
            id,
            title: p.title,
            content: p.passage,
            translations: tr,
          }
          let docs = data1.docs.copy()
          docs.push(doc)
          let data2 = { ..data1, docs, }
          ({ ..model, data: data2, doc_id: id, page: Reader, }, none)
        }
      }
    PassageQuestions => apply(model, RqFromPassage, emit)
    // ----- 阅读树 -----
    TreeAddWordRoot(word) => {
      let wid = @lib.normalize_word(word)
      if wid == "" {
        (model, none)
      } else {
        let (id, data1) = @lib.next_id(model.data, "node")
        let node : TreeNode = {
          id,
          parent_id: "",
          root_id: id,
          kind: @lib.WordNode,
          label: wid,
          en: "",
          zh: "",
          created_at: current_now(),
        }
        let nodes = data1.nodes.copy()
        nodes.push(node)
        let data2 = { ..data1, nodes, }
        (
          {
            ..model,
            data: data2,
            tree_root_id: id,
            page: Tree,
            tree_error: "",
            lookup_word: "",
            lookup_msg: "",
          },
          none,
        )
      }
    }
    TreeAddParaRoot(en_text, zh_text) => {
      let text = en_text.trim().to_owned()
      if text == "" {
        (model, none)
      } else {
        let (id, data1) = @lib.next_id(model.data, "node")
        let node : TreeNode = {
          id,
          parent_id: "",
          root_id: id,
          kind: @lib.ParagraphNode,
          label: truncate_label(text),
          en: text,
          zh: zh_text.trim().to_owned(),
          created_at: current_now(),
        }
        let nodes = data1.nodes.copy()
        nodes.push(node)
        let data2 = { ..data1, nodes, }
        (
          {
            ..model,
            data: data2,
            tree_root_id: id,
            page: Tree,
            tree_error: "",
          },
          none,
        )
      }
    }
    TreeSelectRoot(id) => ({ ..model, tree_root_id: id, tree_error: "", }, none)
    TreeExpand(node_id) =>
      match find_node(model.data.nodes, node_id) {
        None => (model, none)
        Some(node) =>
          if !llm_config_ok(model.data.llm) {
            ({ ..model, tree_error: LLM_NOT_CONFIGURED, }, none)
          } else if model.tree_expanding != "" {
            (model, none)
          } else {
            let kind = match node.kind {
              @lib.WordNode => "word"
              _ => "paragraph"
            }
            let selection = if node.en != "" { node.en } else { node.label }
            let ctx = node_context(model.data.nodes, node)
            let msgs = @lib.expand_messages(kind, selection, ctx)
            let cmd = llm_cmd(emit, model.data.llm, msgs, r => {
              TreeExpandDone(node_id, r)
            })
            ({ ..model, tree_expanding: node_id, tree_error: "", }, cmd)
          }
      }
    TreeExpandDone(parent_id, result) => {
      let m = { ..model, tree_expanding: "", }
      match llm_content(result) {
        Ok(content) =>
          match @lib.parse_expansion_content(content) {
            Ok(draft) =>
              match find_node(model.data.nodes, parent_id) {
                None => ({ ..m, tree_error: "父节点已被删除", }, none)
                Some(parent) => {
                  let (id, data1) = @lib.next_id(model.data, "node")
                  let node : TreeNode = {
                    id,
                    parent_id,
                    root_id: parent.root_id,
                    kind: @lib.ParagraphNode,
                    label: draft.title,
                    en: draft.en,
                    zh: draft.zh,
                    created_at: current_now(),
                  }
                  let nodes = data1.nodes.copy()
                  nodes.push(node)
                  let data2 = { ..data1, nodes, }
                  let collapsed = model.tree_collapsed.filter(x => {
                    x != parent_id
                  })
                  (
                    {
                      ..m,
                      data: data2,
                      tree_error: "",
                      tree_collapsed: collapsed,
                    },
                    none,
                  )
                }
              }
            Err(e) => ({ ..m, tree_error: e, }, none)
          }
        Err(e) => ({ ..m, tree_error: "衍生失败：\{e}", }, none)
      }
    }
    ExportTreeMarkdown => {
      let root_id = if model.tree_root_id != "" &&
        find_node(model.data.nodes, model.tree_root_id) is Some(_) {
        model.tree_root_id
      } else {
        first_root_id(model.data.nodes, [])
      }
      if root_id == "" {
        (
          {
            ..model,
            tree_error: "还没有可导出的阅读树，请先创建根节点。",
          },
          none,
        )
      } else {
        let md = @lib.tree_to_markdown(model.data.nodes, root_id)
        if md == "" {
          (
            {
              ..model,
              tree_error: "导出失败：未找到阅读树根节点",
            },
            none,
          )
        } else {
          let filename = "super-word-reading-tree-\{current_today()}.md"
          download_text(filename, md, "text/markdown;charset=utf-8")
          ({ ..model, tree_error: "", }, none)
        }
      }
    }
    TreeDelete(node_id) =>
      match find_node(model.data.nodes, node_id) {
        Some(_) if ask_confirm(
            "确定删除这个节点及其所有子分支吗？",
          ) => {
          let ids = subtree_ids(model.data.nodes, node_id)
          let data2 = {
            ..model.data,
            nodes: model.data.nodes.filter(n => !ids.contains(n.id)),
          }
          let root = if ids.contains(model.tree_root_id) {
            first_root_id(data2.nodes, [])
          } else {
            model.tree_root_id
          }
          let collapsed = model.tree_collapsed.filter(x => !ids.contains(x))
          (
            {
              ..model,
              data: data2,
              tree_root_id: root,
              tree_collapsed: collapsed,
              tree_error: "",
            },
            none,
          )
        }
        _ => (model, none)
      }
    TreeToggle(node_id) => {
      let collapsed = if model.tree_collapsed.contains(node_id) {
        model.tree_collapsed.filter(x => x != node_id)
      } else {
        @lib.array_push_copy(model.tree_collapsed, node_id)
      }
      ({ ..model, tree_collapsed: collapsed, }, none)
    }
    // ----- 设置 -----
    SettingsProxy(s) => ({ ..model, form_proxy: s, settings_msg: "", }, none)
    SettingsBaseUrl(s) =>
      ({ ..model, form_base_url: s, settings_msg: "", }, none)
    SettingsApiKey(s) => ({ ..model, form_api_key: s, settings_msg: "", }, none)
    SettingsModel(s) => ({ ..model, form_model: s, settings_msg: "", }, none)
    SettingsTemperature(s) =>
      ({ ..model, form_temperature: s, settings_msg: "", }, none)
    ExportData => {
      let backup = @lib.make_backup(model.data, model.prefs)
      let filename = "super-word-backup-\{current_today()}.json"
      download_text(filename, backup, "application/json")
      ({ ..model, data_msg: "已导出备份文件：\{filename}", }, none)
    }
    ImportDataPick =>
      if model.data_loading {
        (model, none)
      } else {
        let cmd = @rabbita.attempt(r => emit(ImportDataDone(r)), async fn() {
          read_text_file_async().wait()
        })
        ({ ..model, data_loading: true, data_msg: "", }, cmd)
      }
    ImportDataDone(result) => {
      let m = { ..model, data_loading: false, }
      match result {
        Ok(raw) =>
          if raw.trim().to_owned() == "" {
            ({ ..m, data_msg: "未选择备份文件", }, none)
          } else {
            match @lib.parse_backup(raw) {
              Ok((data, prefs)) =>
                if ask_confirm(
                    "导入备份将覆盖当前全部数据（词库、复习进度、文档、阅读树与设置），确定继续吗？",
                  ) {
                  let data2 = normalize_loaded(data)
                  apply_theme(prefs.theme)
                  let fresh = initial_model(data2, prefs)
                  (
                    {
                      ..fresh,
                      page: Settings,
                      dict_loaded: model.dict_loaded,
                      dict_error: model.dict_error,
                      data_msg: "导入成功：共 \{data2.words.length()} 个词条、\{data2.docs.length()} 个文档、\{data2.nodes.length()} 个阅读树节点。",
                    },
                    none,
                  )
                } else {
                  ({ ..m, data_msg: "已取消导入", }, none)
                }
              Err(e) => ({ ..m, data_msg: "导入失败：\{e}", }, none)
            }
          }
        Err(e) => ({ ..m, data_msg: "读取备份文件失败：\{e}", }, none)
      }
    }
    SpeakWord(word) => {
      let cmd = @rabbita.attempt(r => emit(SpeakDone(r)), async fn() {
        speak_word_async(word).wait()
      })
      (model, cmd)
    }
    SpeakDone(result) =>
      match result {
        Ok(message) =>
          if message == "ok" {
            ({ ..model, speak_msg: "", }, none)
          } else {
            ({ ..model, speak_msg: message, }, none)
          }
        Err(e) =>
          ({ ..model, speak_msg: "发音失败：\{err_text(e)}", }, none)
      }
    SpeakNoticeClose => ({ ..model, speak_msg: "", }, none)
    ToggleImportPanel => ({ ..model, panel_import: !model.panel_import, }, none)
    ToggleDocImportPanel =>
      ({ ..model, panel_doc_import: !model.panel_doc_import, }, none)
    ToggleLlmPanel => ({ ..model, panel_llm: !model.panel_llm, }, none)
    ToggleHelpPanel => ({ ..model, panel_help: !model.panel_help, }, none)
    KeyPressed(key) =>
      if key == "Escape" {
        if model.lookup_word != "" {
          ({ ..model, lookup_word: "", lookup_msg: "", }, none)
        } else if model.edit_word_id != "" {
          (
            {
              ..model,
              edit_word_id: "",
              edit_word_def: "",
              edit_word_phon: "",
            },
            none,
          )
        } else {
          (model, none)
        }
      } else if is_text_input_focused() {
        (model, none)
      } else if model.page == Review {
        let len = model.review_queue.length()
        let start_or_reveal = key == " " || key == "Space" || key == "Enter"
        if model.review_index >= len {
          if start_or_reveal {
            apply(model, ReviewStart, emit)
          } else {
            (model, none)
          }
        } else if start_or_reveal {
          if !model.review_revealed {
            ({ ..model, review_revealed: true, }, none)
          } else {
            (model, none)
          }
        } else if model.review_revealed &&
          (key == "1" || key == "2" || key == "3" || key == "4") {
          let grade = match key {
            "1" => 0
            "2" => 1
            "3" => 2
            _ => 3
          }
          apply(model, ReviewRate(grade), emit)
        } else {
          (model, none)
        }
      } else {
        (model, none)
      }
    SetTheme(theme) => {
      let t = if theme == "dark" { "dark" } else { "light" }
      apply_theme(t)
      ({ ..model, prefs: { ..model.prefs, theme: t, }, }, none)
    }
    SettingsDailyGoal(s) =>
      ({ ..model, form_daily_goal: s, plan_msg: "", }, none)
    SettingsDailyNew(s) => ({ ..model, form_daily_new: s, plan_msg: "", }, none)
    SettingsSavePlan => {
      let goal = parse_goal_input(
        model.form_daily_goal,
        model.prefs.daily_review_goal,
      ).clamp(min=1, max=500)
      let limit = parse_goal_input(
        model.form_daily_new,
        model.prefs.daily_new_limit,
      ).clamp(min=1, max=100)
      let prefs = {
        ..model.prefs,
        daily_review_goal: goal,
        daily_new_limit: limit,
      }
      (
        {
          ..model,
          prefs,
          form_daily_goal: goal.to_string(),
          form_daily_new: limit.to_string(),
          plan_msg: "学习计划已保存：每日复习目标 \{goal} 词，每日新词上限 \{limit} 词。",
        },
        none,
      )
    }
    SettingsSave => {
      let temp = parse_temperature(model.form_temperature)
      let cfg : LlmConfig = {
        proxy_url: if model.form_proxy.trim().to_owned() == "" {
          "/api/chat"
        } else {
          model.form_proxy.trim().to_owned()
        },
        base_url: model.form_base_url.trim().to_owned(),
        api_key: model.form_api_key.trim().to_owned(),
        model: model.form_model.trim().to_owned(),
        temperature: temp,
      }
      let data = { ..model.data, llm: cfg, }
      let msg = if llm_config_ok(cfg) {
        "设置已保存。"
      } else {
        "设置已保存，但 API Base URL / API Key / 模型尚未填写完整，LLM 功能暂不可用。"
      }
      (
        {
          ..model,
          data,
          form_proxy: cfg.proxy_url,
          form_temperature: temp.to_string(),
          settings_msg: msg,
        },
        none,
      )
    }
  }
}

///|
fn update(model : Model, msg : Msg, emit : Emit[Msg]) -> (Model, Cmd) {
  let (next, cmd) = apply(model, msg, emit)
  let cmds : Array[Cmd] = []
  if next.data != model.data {
    cmds.push(save_cmd(next.data))
  }
  if next.prefs != model.prefs {
    cmds.push(save_prefs_cmd(next.prefs))
  }
  if cmds.is_empty() {
    (next, cmd)
  } else {
    cmds.push(cmd)
    (next, batch(cmds))
  }
}
