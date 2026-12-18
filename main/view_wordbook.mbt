///|
/// 词库与生词本页面：词库管理、词表导入、词条列表。
fn view_wordbook(model : Model, emit : Emit[Msg]) -> Html {
  let books = model.data.books
  let book_chips : Array[Html] = []
  for b in books {
    let active = b.id == model.book_id
    let count = b.word_ids.length()
    book_chips.push(
      @html.div(class=if active { "book-item active" } else { "book-item" }, [
        @html.button(class="book-select", on_click=emit(BookSelect(b.id)), [
          @html.span(class="book-name", b.name),
          @html.span(class="book-count", "\{count}"),
        ]),
        if !b.builtin {
          @html.button(
            class="icon-btn small",
            title="删除词库",
            on_click=emit(BookDelete(b.id)),
            "×",
          )
        } else {
          @html.nothing
        },
      ]),
    )
  }
  let current_book = @lib.find_book(model.data, model.book_id)
  let book_name = match current_book {
    Some(b) => b.name
    None => "未选择词库"
  }
  let all_words = @lib.book_words(model.data, model.book_id)
  let filtered : Array[Word] = []
  let query = model.word_search.trim().to_owned().to_lower()
  for w in all_words {
    if model.word_filter >= 0 && w.mastery != model.word_filter {
      continue
    }
    if query != "" &&
      !w.word.to_lower().contains(query) &&
      !w.definition.to_lower().contains(query) {
      continue
    }
    filtered.push(w)
  }
  // 按掌握度统计
  let mut c0 = 0
  let mut c1 = 0
  let mut c2 = 0
  let mut c3 = 0
  for w in all_words {
    match w.mastery {
      0 => c0 += 1
      1 => c1 += 1
      2 => c2 += 1
      3 => c3 += 1
      _ => c0 += 1
    }
  }
  let filter_chips : Array[Html] = [
    chip(
      "全部 \{all_words.length()}",
      model.word_filter == -1,
      emit(WordFilter(-1)),
    ),
    chip("生词 \{c0}", model.word_filter == 0, emit(WordFilter(0))),
    chip("眼熟 \{c1}", model.word_filter == 1, emit(WordFilter(1))),
    chip("熟悉 \{c2}", model.word_filter == 2, emit(WordFilter(2))),
    chip("掌握 \{c3}", model.word_filter == 3, emit(WordFilter(3))),
  ]
  let sort_chips : Array[Html] = []
  let sort_options : Array[(String, String)] = [
    ("alpha", "字母顺序"),
    ("added", "最近添加"),
    ("mastery", "掌握度低→高"),
    ("due", "到期时间"),
  ]
  for opt in sort_options {
    let (mode, label) = opt
    sort_chips.push(chip(label, model.word_sort == mode, emit(WordSort(mode))))
  }
  let sorted_words = @lib.sort_words(filtered, model.word_sort)
  let page_size = 50
  let total_pages = if filtered.is_empty() {
    1
  } else {
    (filtered.length() + page_size - 1) / page_size
  }
  let current_page = if model.word_page >= total_pages {
    total_pages - 1
  } else if model.word_page < 0 {
    0
  } else {
    model.word_page
  }
  let page_words : Array[Word] = []
  let start_idx = current_page * page_size
  let end_idx = (start_idx + page_size).min(sorted_words.length())
  for idx in start_idx..<end_idx {
    page_words.push(sorted_words[idx])
  }
  // 词条行
  let rows : Array[Html] = []
  for i in 0..<page_words.length() {
    let w = page_words[i]
    let next_m = (w.mastery + 1) % 4
    let due_txt = if w.srs.reps == 0 {
      "新词"
    } else {
      "已复习 \{w.srs.reps} 次，间隔 \{w.srs.interval} 天"
    }
    let editing = model.edit_word_id == w.id
    let main_children : Array[Html] = [
      @html.div(class="word-line", [
        @html.button(
          class="word-link",
          on_click=emit(LookupWord(w.word)),
          w.word,
        ),
        phonetic_text(w.phonetic),
        @html.button(
          class="icon-btn small",
          title="播放英文发音",
          on_click=emit(SpeakWord(w.word)),
          "音",
        ),
      ]),
    ]
    let action_children : Array[Html] = []
    if editing {
      main_children.push(
        @html.input(
          class="text-input edit-input",
          value=model.edit_word_def,
          placeholder="中文释义…",
          on_input=emit.map(s => WordEditDef(s)),
        ),
      )
      main_children.push(
        @html.input(
          class="text-input edit-input",
          value=model.edit_word_phon,
          placeholder="音标（可选）…",
          on_input=emit.map(s => WordEditPhon(s)),
        ),
      )
      action_children.push(
        @html.button(
          class="btn btn-primary small-btn",
          on_click=emit(WordEditSave),
          "保存",
        ),
      )
      action_children.push(
        @html.button(
          class="btn btn-ghost small-btn",
          on_click=emit(WordEditCancel),
          "取消",
        ),
      )
    } else {
      main_children.push(
        @html.div(
          class=if w.definition == "" { "word-def muted" } else { "word-def" },
          if w.definition == "" {
            "（暂无释义，可点击单词查看词典或手动导入）"
          } else {
            w.definition
          },
        ),
      )
      main_children.push(@html.div(class="word-meta", due_txt))
      action_children.push(
        @html.button(
          class="chip mastery-chip mastery-\{mastery_slot(w.mastery)}",
          title="点击切换掌握度",
          on_click=emit(WordMastery(w.id, next_m)),
          mastery_label(w.mastery),
        ),
      )
      action_children.push(
        @html.button(
          class="icon-btn small",
          title="编辑释义",
          on_click=emit(WordEditStart(w.id)),
          "改",
        ),
      )
      action_children.push(
        @html.button(
          class="icon-btn small",
          title="从当前词库移除",
          on_click=emit(WordDelete(w.id)),
          "×",
        ),
      )
    }
    rows.push(
      @html.div(class="word-row", [
        @html.div(class="word-main", main_children),
        @html.div(class="word-actions", action_children),
      ]),
    )
  }
  let list_children : Array[Html] = []
  if filtered.is_empty() {
    list_children.push(
      empty_hint(
        if all_words.is_empty() {
          "当前词库还没有单词。可以在上方导入词表，或在阅读/查词页面把单词加入生词本。"
        } else {
          "没有符合筛选条件的单词，试试调整搜索或掌握度筛选。"
        },
      ),
    )
  } else {
    list_children.push(@html.div(class="word-list", rows))
    if filtered.length() > page_size {
      list_children.push(
        @html.div(class="pager", [
          @html.button(
            class="btn btn-ghost small-btn",
            disabled=current_page <= 0,
            on_click=emit(WordPage(current_page - 1)),
            "上一页",
          ),
          @html.span(
            class="muted small-note",
            "第 \{current_page + 1} / \{total_pages} 页，共 \{filtered.length()} 个结果",
          ),
          @html.button(
            class="btn btn-ghost small-btn",
            disabled=current_page >= total_pages - 1,
            on_click=emit(WordPage(current_page + 1)),
            "下一页",
          ),
        ]),
      )
    }
  }
  // 导入区：一次性操作，默认收起，避免常驻的大文本框挤掉词条列表
  let import_body : Array[Html] = [
    @html.div(
      class="muted small-note",
      "每行一个词，或用逗号分隔：word、word,释义、word,音标,释义。未提供释义时会自动从内置词典补全。",
    ),
    @html.div(class="row wrap", [
      if model.file_loading {
        @html.span(class="muted", "读取文件中…")
      } else {
        @html.button(
          class="btn btn-ghost",
          on_click=emit(ImportPickFile),
          "选择文件",
        )
      },
    ]),
    @html.textarea(
      class="textarea",
      value=model.import_text,
      rows=5,
      placeholder="例如：\nabandon\nbenefit,利益; 有益于\ncurious,/ˈkjuəriəs/,好奇的",
      on_input=emit.map(s => ImportText(s)),
      "",
    ),
    @html.div(class="row wrap", [
      @html.button(
        class="btn btn-primary",
        on_click=emit(ImportSubmit),
        "导入到「\{book_name}」",
      ),
      @html.button(class="btn btn-ghost", on_click=emit(ImportClear), "清空"),
    ]),
    ok_line(model.import_msg),
  ]
  let import_panel = disclosure(
    "导入词表",
    if model.file_loading {
      "读取文件中…"
    } else {
      "粘贴文本或选择文件"
    },
    model.panel_import,
    emit(ToggleImportPanel),
    import_body,
  )
  @html.div(class="page-stack", [
    // 词库选择
    @html.div(class="card", [
      section_head("词库", [
        @html.form(class="inline-form", on_submit=emit(BookCreate), [
          @html.input(
            class="text-input",
            value=model.new_book_name,
            placeholder="新词库名称…",
            on_input=emit.map(s => NewBookName(s)),
          ),
          @html.button(class="btn btn-primary", type_="submit", "创建词库"),
        ]),
      ]),
      @html.div(class="book-bar", book_chips),
    ]),
    // 词条列表（本页主任务）
    primary_card(
      "词条列表（\{book_name}）",
      [
        @html.input(
          class="text-input search-input",
          value=model.word_search,
          placeholder="搜索单词或释义…",
          on_input=emit.map(s => WordSearch(s)),
        ),
      ],
      [
        @html.div(class="list-toolbar", [
          @html.div(class="row wrap", filter_chips),
          select_field(
            "排序",
            model.word_sort,
            sort_options,
            emit.map(s => WordSort(s)),
          ),
        ]),
        import_panel,
        @html.div(class="list-wrap", list_children),
      ],
    ),
  ])
}
