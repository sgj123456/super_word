///|
/// 应用状态（Model）、页面枚举与消息（Msg）。
using @lib {
  type PersistedState,
  type Word,
  type WordBook,
  type ReadingDoc,
  type TreeNode,
  type Passage,
  type QuizRecord,
  type LlmConfig,
  type DictEntry,
  type QuizQuestion,
  type PassageDraft,
  type QuizItem,
  type Prefs,
}

///|
using @rabbita {type Val, type Html, type Emit, type Cmd, none, batch}

///|
#derive(Eq)
enum Page {
  Wordbooks
  Review
  Quiz
  Reader
  Passage
  Tree
  Stats
  Settings
}

///|
#derive(Eq)
struct Model {
  data : PersistedState
  prefs : Prefs
  page : Page
  // 词典加载状态
  dict_loaded : Bool
  dict_error : String
  // 全局查词 / 单词面板
  lookup_query : String
  lookup_word : String
  lookup_msg : String
  // LLM 单词解释
  explain_word : String
  explain_loading : Bool
  explain_result : String
  explain_error : String
  // 词库页
  book_id : String
  new_book_name : String
  import_text : String
  import_msg : String
  word_search : String
  word_filter : Int32
  word_sort : String
  word_page : Int32
  file_loading : Bool
  edit_word_id : String
  edit_word_def : String
  edit_word_phon : String
  // 复习页
  review_queue : Array[String]
  review_index : Int32
  review_revealed : Bool
  review_ok : Int32
  review_total : Int32
  // 自测页
  quiz_questions : Array[QuizQuestion]
  quiz_answers : Array[Int32]
  quiz_saved : Bool
  quiz_scope : String
  quiz_count : Int32
  quiz_wrong_words : Array[String]
  quiz_msg : String
  quiz_custom_words : Array[String]
  quiz_custom_label : String
  // 阅读器
  doc_id : String
  doc_import_title : String
  doc_import_text : String
  doc_import_msg : String
  doc_translating : Int32
  doc_translate_error : String
  // 阅读理解题
  rq_source_label : String
  rq_questions : Array[QuizQuestion]
  rq_answers : Array[Int32]
  rq_loading : Bool
  rq_error : String
  rq_saved : Bool
  // 短文生成
  passage_words : String
  passage_topic : String
  passage_length : String
  passage_loading : Bool
  passage_error : String
  passage_result : PassageDraft?
  // 阅读树
  tree_root_id : String
  tree_expanding : String
  tree_error : String
  tree_collapsed : Array[String]
  // 设置表单
  form_proxy : String
  form_base_url : String
  form_api_key : String
  form_model : String
  form_temperature : String
  settings_msg : String
  form_daily_goal : String
  form_daily_new : String
  plan_msg : String
  data_loading : Bool
  data_msg : String
  // 发音提示（失败时给出原因，成功时为 ok）
  speak_msg : String
  // 折叠面板展开状态（一次性表单 / 只读配置默认收起）
  panel_import : Bool
  panel_doc_import : Bool
  panel_llm : Bool
  panel_help : Bool
}

///|
enum Msg {
  Nav(Page)
  DictLoaded(Result[String, Error])
  // 查词
  LookupQuery(String)
  LookupWord(String)
  LookupClose
  LookupAddToNotebook
  LookupMastery(Int32)
  ExplainStart(String)
  ExplainDone(Result[String, Error])
  // 词库
  BookSelect(String)
  NewBookName(String)
  BookCreate
  BookDelete(String)
  ImportText(String)
  ImportSubmit
  ImportPickFile
  ImportFileDone(Result[String, Error])
  ImportClear
  WordSearch(String)
  WordFilter(Int32)
  WordSort(String)
  WordPage(Int32)
  WordDelete(String)
  WordMastery(String, Int32)
  WordEditStart(String)
  WordEditDef(String)
  WordEditPhon(String)
  WordEditSave
  WordEditCancel
  // 复习
  ReviewStart
  ReviewReveal
  ReviewRate(Int32)
  // 自测
  QuizStart
  QuizAnswer(Int32, Int32)
  QuizReset
  QuizScope(String)
  QuizCount(Int32)
  QuizRetry
  QuizWrongToNotebook
  DocQuizStart
  LookupToPassage(String)
  GoReviewNow
  GoWordbooks
  GoWordbooksFilter(Int32)
  // 阅读器
  DocSelect(String)
  DocImportTitle(String)
  DocImportText(String)
  DocImportSubmit
  DocImportPickFile
  DocImportFileDone(Result[String, Error])
  DocDelete(String)
  DocTranslatePara(Int32)
  DocTranslateDone(Int32, Result[String, Error])
  DocQuestionsStart(Int32)
  // 阅读题
  RqAnswer(Int32, Int32)
  RqReset
  RqQuestionsDone(Result[String, Error])
  RqFromPassage
  // 短文
  PassageWords(String)
  PassageTopic(String)
  PassageLength(String)
  PassageGenerate
  PassageDone(Result[String, Error])
  PassageClear
  PassageToDoc
  PassageQuestions
  // 阅读树
  TreeAddWordRoot(String)
  TreeAddParaRoot(String, String)
  TreeSelectRoot(String)
  TreeExpand(String)
  TreeExpandDone(String, Result[String, Error])
  TreeDelete(String)
  TreeToggle(String)
  // 设置
  SettingsProxy(String)
  SettingsBaseUrl(String)
  SettingsApiKey(String)
  SettingsModel(String)
  SettingsTemperature(String)
  SettingsSave
  SettingsDailyGoal(String)
  SettingsDailyNew(String)
  SettingsSavePlan
  SetTheme(String)
  KeyPressed(String)
  SpeakWord(String)
  SpeakDone(Result[String, Error])
  SpeakNoticeClose
  // 折叠面板开关
  ToggleImportPanel
  ToggleDocImportPanel
  ToggleLlmPanel
  ToggleHelpPanel
  ExportData
  ImportDataPick
  ImportDataDone(Result[String, Error])
  ExportTreeMarkdown
}

///|
fn initial_model(data : PersistedState, prefs : Prefs) -> Model {
  let llm = data.llm
  let mut first_book = @lib.notebook_id()
  for b in data.books {
    if !b.builtin && first_book == @lib.notebook_id() {
      first_book = b.id
    }
  }
  if first_book == @lib.notebook_id() && data.books.length() > 0 {
    first_book = data.books[0].id
  }
  let first_doc = if data.docs.length() > 0 { data.docs[0].id } else { "" }
  let mut first_root = ""
  for n in data.nodes {
    if n.parent_id == "" {
      first_root = n.id
      break
    }
  }
  {
    data,
    prefs,
    page: Wordbooks,
    dict_loaded: false,
    dict_error: "",
    lookup_query: "",
    lookup_word: "",
    lookup_msg: "",
    explain_word: "",
    explain_loading: false,
    explain_result: "",
    explain_error: "",
    book_id: first_book,
    new_book_name: "",
    import_text: "",
    import_msg: "",
    word_search: "",
    word_filter: -1,
    word_sort: "alpha",
    word_page: 0,
    file_loading: false,
    edit_word_id: "",
    edit_word_def: "",
    edit_word_phon: "",
    review_queue: [],
    review_index: 0,
    review_revealed: false,
    review_ok: 0,
    review_total: 0,
    quiz_questions: [],
    quiz_answers: [],
    quiz_saved: false,
    quiz_scope: "all",
    quiz_count: 10,
    quiz_wrong_words: [],
    quiz_msg: "",
    quiz_custom_words: [],
    quiz_custom_label: "",
    doc_id: first_doc,
    doc_import_title: "",
    doc_import_text: "",
    doc_import_msg: "",
    doc_translating: -1,
    doc_translate_error: "",
    rq_source_label: "",
    rq_questions: [],
    rq_answers: [],
    rq_loading: false,
    rq_error: "",
    rq_saved: false,
    passage_words: "",
    passage_topic: "",
    passage_length: "约 120 词",
    passage_loading: false,
    passage_error: "",
    passage_result: None,
    tree_root_id: first_root,
    tree_expanding: "",
    tree_error: "",
    tree_collapsed: [],
    form_proxy: llm.proxy_url,
    form_base_url: llm.base_url,
    form_api_key: llm.api_key,
    form_model: llm.model,
    form_temperature: llm.temperature.to_string(),
    settings_msg: "",
    form_daily_goal: prefs.daily_review_goal.to_string(),
    form_daily_new: prefs.daily_new_limit.to_string(),
    plan_msg: "",
    data_loading: false,
    data_msg: "",
    speak_msg: "",
    panel_import: false,
    panel_doc_import: false,
    panel_llm: false,
    panel_help: false,
  }
}

///|
fn page_title(page : Page) -> String {
  match page {
    Wordbooks => "词库与生词本"
    Review => "间隔重复复习"
    Quiz => "自测练习"
    Reader => "英文阅读与解析"
    Passage => "选词生成短文"
    Tree => "无限阅读树"
    Stats => "学习数据统计"
    Settings => "LLM 与代理设置"
  }
}

///|
fn page_subtitle(page : Page) -> String {
  match page {
    Wordbooks =>
      "管理词库与生词本，导入、整理并标记掌握程度。"
    Review =>
      "按间隔重复算法复习到期单词，留住每一次记忆。"
    Quiz => "从词库中随机抽题，检验这一阶段的记忆效果。"
    Reader => "导入英文文档，点词即查，按段翻译。"
    Passage =>
      "选定目标单词，让 LLM 生成自然融入这些词的英文短文。"
    Tree => "从单词或段落出发，逐层衍生阅读分支。"
    Stats => "查看学习进度、复习活动与测试记录。"
    Settings => "配置 LLM 接口、学习计划与界面主题。"
  }
}

///|
fn mastery_label(mastery : Int32) -> String {
  @lib.mastery_label(mastery)
}

///|
/// 当前自测范围是否有效：自定义范围需有词表，词库范围需存在。
fn quiz_scope_valid(model : Model) -> Bool {
  model.quiz_scope == "all" ||
  (model.quiz_scope == "custom" && !model.quiz_custom_words.is_empty()) ||
  @lib.find_book(model.data, model.quiz_scope) is Some(_)
}

///|
/// 当前自测范围对应的词条列表（全部词条 / 文档词汇 / 指定词库）。
fn quiz_scope_words(model : Model) -> Array[Word] {
  if model.quiz_scope == "all" {
    model.data.words
  } else if model.quiz_scope == "custom" {
    let out : Array[Word] = []
    for id in model.quiz_custom_words {
      match @lib.find_word(model.data, id) {
        Some(w) => out.push(w)
        None => ()
      }
    }
    out
  } else {
    @lib.book_words(model.data, model.quiz_scope)
  }
}
