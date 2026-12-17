///|
/// 各类 LLM 任务的提示词（system/user 消息）。
pub fn passage_messages(
  words : Array[String],
  topic : String,
  length : String,
) -> Array[(String, String)] {
  let sys = "你是一位专业的英语词汇学习内容作者。请根据用户给出的目标单词创作自然、连贯的英文短文，并给出中文翻译。只输出一个 JSON 对象，不要输出 Markdown 代码块或任何额外说明。JSON 格式：{\"title\":\"短文标题\",\"passage\":\"英文短文\",\"translation\":\"中文翻译\"}。短文必须自然包含所有目标单词（允许合理的词形变化），英文难度适中、语句流畅。"
  let word_list = words.join(", ")
  let words_part = if word_list == "" {
    "（无指定单词，请围绕主题写一段通用英语短文）"
  } else {
    word_list
  }
  let topic_part = if topic.trim().to_owned() == "" {
    "不限，可围绕这些单词自然展开"
  } else {
    topic
  }
  let user = "目标单词：\{words_part}\n主题：\{topic_part}\n长度要求：\{length}"
  [("system", sys), ("user", user)]
}

///|
pub fn questions_messages(
  text : String,
  count : Int32,
) -> Array[(String, String)] {
  let sys = "你是一位英语阅读理解出题老师。请根据用户提供的英文文本生成阅读理解单项选择题。只输出一个 JSON 对象，不要输出 Markdown 代码块或任何额外说明。JSON 格式：{\"questions\":[{\"question\":\"英文题干\",\"options\":[\"选项A\",\"选项B\",\"选项C\",\"选项D\"],\"answer\":0,\"explanation\":\"中文解析\"}]}。每道题必须恰好 4 个选项，answer 是正确选项从 0 开始的下标（0-3），题目数量按用户要求。"
  let user = "阅读文本：\n\{text}\n\n请生成 \{count} 道阅读理解选择题。"
  [("system", sys), ("user", user)]
}

///|
pub fn expand_messages(
  kind : String,
  label : String,
  context : String,
) -> Array[(String, String)] {
  let sys = "你是一位善于引导深度阅读的英语阅读教练。用户正在使用「阅读树」逐层展开阅读：每个节点是一段英文内容，可以选中其中的单词或段落继续衍生出新的分支段落。请结合祖先上下文，为选中的单词或段落生成一段新的英文段落，作为阅读树的下一层分支，并提供中文翻译。只输出一个 JSON 对象，不要输出 Markdown 代码块或任何额外说明。JSON 格式：{\"title\":\"简短标题\",\"en\":\"英文新段落\",\"zh\":\"中文翻译\"}。要求：若选中的是单词，新段落要自然地使用该单词并围绕它展开相关内容；若选中的是段落，要继续或深化该段落的内容；英文保持在 60-120 词左右。"
  let kind_cn = if kind == "word" { "单词" } else { "段落" }
  let ctx_part = if context.trim().to_owned() == "" {
    "（根节点，无祖先上下文）"
  } else {
    context
  }
  let user = "衍生类型：\{kind_cn}\n选中内容：\{label}\n祖先上下文（从根到父节点）：\n\{ctx_part}\n\n请生成新的分支段落。"
  [("system", sys), ("user", user)]
}

///|
pub fn translate_messages(text : String) -> Array[(String, String)] {
  let sys = "你是一位专业英语翻译。请把用户给出的英文段落翻译成自然、通顺的简体中文。只输出一个 JSON 对象，不要输出 Markdown 代码块或任何额外说明。JSON 格式：{\"translation\":\"中文翻译\"}。"
  [("system", sys), ("user", text)]
}

///|
pub fn explain_messages(word : String) -> Array[(String, String)] {
  let sys = "你是一位英语词典编辑。请为给定英语单词给出国际音标、词性和简明中文释义（若常用义较多可列 1-3 条），只输出一个 JSON 对象，不要输出 Markdown 代码块或任何额外说明。JSON 格式：{\"explanation\":\"音标 + 词性 + 中文释义\"}。"
  [("system", sys), ("user", word)]
}
