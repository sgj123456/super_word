///|
/// LLM 接口：请求体构造、响应解析、容错 JSON 抽取。
/// 浏览器端把请求发给本地代理（默认 /api/chat），代理再转发给 OpenAI 兼容接口。
pub fn chat_body(
  base_url : String,
  api_key : String,
  model : String,
  temperature : Double,
  messages : Array[(String, String)],
) -> @json.Json {
  let msg_arr : Array[@json.Json] = []
  for m in messages {
    msg_arr.push(
      @json.Json::object({
        "role": @json.Json::string(m.0),
        "content": @json.Json::string(m.1),
      }),
    )
  }
  @json.Json::object({
    "baseUrl": @json.Json::string(base_url),
    "apiKey": @json.Json::string(api_key),
    "model": @json.Json::string(model),
    "temperature": @json.Json::number(temperature),
    "messages": @json.Json::array(msg_arr),
  })
}

///|
fn json_field(j : @json.Json, key : String) -> @json.Json? {
  match j {
    @json.Json::Object(map) => map.get(key)
    _ => None
  }
}

///|
pub fn json_string_field(j : @json.Json, key : String) -> String {
  match json_field(j, key) {
    Some(@json.Json::String(s)) => s
    _ => ""
  }
}

///|
pub fn json_int_field(j : @json.Json, key : String) -> Int32? {
  match json_field(j, key) {
    Some(@json.Json::Number(n, ..)) => Some(n.to_int())
    Some(@json.Json::String(s)) => Some(parse_int_text(s))
    _ => None
  }
}

///|
fn parse_int_text(s : String) -> Int32 {
  let t = s.trim().to_owned()
  let mut n = 0
  let mut neg = false
  let mut i = 0
  while i < t.length() {
    match t.get_char(i) {
      Some(c) =>
        if c == '-' {
          neg = true
        } else {
          let d = c.to_int() - '0'.to_int()
          if d >= 0 && d <= 9 {
            n = n * 10 + d
          }
        }
      None => ()
    }
    i += 1
  }
  if neg {
    -n
  } else {
    n
  }
}

///|
/// 解析聊天接口响应正文，取出 choices[0].message.content。
pub fn parse_chat_response(body : String) -> Result[String, String] {
  let json = @json.parse(body) catch {
    _ => return Err("LLM 响应不是合法 JSON：\{short_snippet(body)}")
  }
  match json_field(json, "error") {
    Some(err_json) => {
      let msg = json_string_field(err_json, "message")
      let msg2 = if msg == "" { short_snippet(body) } else { msg }
      return Err("LLM 接口返回错误：\{msg2}")
    }
    None => ()
  }
  let choices : Array[@json.Json] = match json_field(json, "choices") {
    Some(@json.Json::Array(arr)) => arr
    _ => []
  }
  if choices.is_empty() {
    return Err("LLM 响应缺少 choices：\{short_snippet(body)}")
  }
  let first = choices[0]
  let msg_json = match json_field(first, "message") {
    Some(m) => m
    None => first
  }
  let content = json_string_field(msg_json, "content")
  if content == "" {
    let reasoning = json_string_field(msg_json, "reasoning_content")
    if reasoning != "" {
      return Ok(reasoning)
    }
    return Err("LLM 响应内容为空")
  }
  Ok(content)
}

///|
fn short_snippet(s : String) -> String {
  let t = s.trim().to_owned()
  if t.length() > 160 {
    "\{t[:160]}…"
  } else {
    t
  }
}

///|
/// 从模型输出中抽取 JSON（去掉 ``` 代码块围栏并匹配最外层花括号）。
pub fn extract_json_text(content : String) -> Result[@json.Json, String] {
  let cleaned = content
    .replace_all(old="```json", new="")
    .replace_all(old="```JSON", new="")
    .replace_all(old="```", new="")
  let maybe = find_balanced_object(cleaned)
  match maybe {
    Some(text) => {
      let parsed = @json.parse(text) catch {
        err => return Err("解析 LLM 返回的 JSON 失败：\{err}")
      }
      Ok(parsed)
    }
    None => {
      // 也可能直接返回了数组
      let trimmed = cleaned.trim().to_owned()
      let t2 = if trimmed.has_prefix("{") || trimmed.has_prefix("[") {
        trimmed
      } else {
        let maybe_arr = find_balanced_array(cleaned)
        match maybe_arr {
          Some(a) => a
          None => ""
        }
      }
      if t2 == "" {
        return Err("LLM 返回中未找到 JSON 内容")
      }
      let parsed = @json.parse(t2) catch {
        err => return Err("解析 LLM 返回的 JSON 失败：\{err}")
      }
      Ok(parsed)
    }
  }
}

///|
fn find_balanced_object(text : String) -> String? {
  find_balanced(text, '{', '}')
}

///|
fn find_balanced_array(text : String) -> String? {
  find_balanced(text, '[', ']')
}

///|
fn find_balanced(text : String, open_c : Char, close_c : Char) -> String? {
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let mut start = -1
  let mut depth = 0
  let mut in_str = false
  let mut escape = false
  let mut i = 0
  let n = chars.length()
  while i < n {
    let c = chars[i]
    if in_str {
      if escape {
        escape = false
      } else if c == '\\' {
        escape = true
      } else if c == '"' {
        in_str = false
      }
    } else if c == '"' {
      in_str = true
    } else if c == open_c {
      if depth == 0 {
        start = i
      }
      depth += 1
    } else if c == close_c && depth > 0 {
      depth -= 1
      if depth == 0 && start >= 0 {
        let sb = StringBuilder()
        for k in start..<(i + 1) {
          sb.write_char(chars[k])
        }
        return Some(sb.to_string())
      }
    }
    i += 1
  }
  None
}

///|
#derive(Eq)
pub(all) struct PassageDraft {
  title : String
  passage : String
  zh : String
}

///|
pub fn parse_passage_content(content : String) -> Result[PassageDraft, String] {
  let json = match extract_json_text(content) {
    Ok(j) => j
    Err(e) => return Err(e)
  }
  let title = json_string_field(json, "title")
  let mut passage = json_string_field(json, "passage")
  if passage == "" {
    passage = json_string_field(json, "en")
  }
  if passage == "" {
    passage = json_string_field(json, "text")
  }
  if passage == "" {
    return Err("LLM 返回缺少 passage 字段")
  }
  let mut zh = json_string_field(json, "translation")
  if zh == "" {
    zh = json_string_field(json, "zh")
  }
  Ok({
    title: if title == "" {
      "Generated Passage"
    } else {
      title
    },
    passage,
    zh,
  })
}

///|
#derive(Eq)
pub(all) struct QuizQuestion {
  prompt : String
  options : Array[String]
  answer : Int32
  explanation : String
  direction : String
}

///|
#derive(Eq)
pub(all) struct ExpansionDraft {
  title : String
  en : String
  zh : String
}

///|
fn parse_answer_field(v : @json.Json, options : Array[String]) -> Int32 {
  match v {
    @json.Json::Number(n, ..) => n.to_int().max(0).min(options.length() - 1)
    @json.Json::String(s) => {
      let t = s.trim().to_owned()
      if t.length() == 1 {
        let c = t.get_char(0).unwrap_or('A')
        let code = c.to_int()
        let idx = if code >= 97 && code <= 122 { code - 97 } else { code - 65 }
        if idx >= 0 && idx < options.length() {
          return idx
        }
      }
      for i in 0..<options.length() {
        if options[i] == t {
          return i
        }
      }
      0
    }
    _ => 0
  }
}

///|
fn parse_options_field(v : @json.Json) -> Array[String] {
  let out : Array[String] = []
  match v {
    @json.Json::Array(arr) =>
      for item in arr {
        match item {
          @json.Json::String(s) => out.push(s)
          @json.Json::Object(map) =>
            match map.get("text") {
              Some(@json.Json::String(s)) => out.push(s)
              _ =>
                match map.get("option") {
                  Some(@json.Json::String(s)) => out.push(s)
                  _ => ()
                }
            }
          _ => ()
        }
      }
    _ => ()
  }
  out
}

///|
/// 解析阅读理解题 JSON：{"questions":[{question, options, answer, explanation}]}
pub fn parse_questions_content(
  content : String,
) -> Result[Array[QuizQuestion], String] {
  let json = match extract_json_text(content) {
    Ok(j) => j
    Err(e) => return Err(e)
  }
  let raw_questions : Array[@json.Json] = match json {
    @json.Json::Array(arr) => arr
    @json.Json::Object(_) =>
      match json_field(json, "questions") {
        Some(@json.Json::Array(arr)) => arr
        _ => []
      }
    _ => []
  }
  if raw_questions.is_empty() {
    return Err("LLM 返回中没有 questions")
  }
  let questions : Array[QuizQuestion] = []
  for qj in raw_questions {
    let prompt = {
      let p = json_string_field(qj, "question")
      if p == "" {
        json_string_field(qj, "prompt")
      } else {
        p
      }
    }
    let options = match json_field(qj, "options") {
      Some(v) => parse_options_field(v)
      None => []
    }
    if prompt == "" || options.length() < 2 {
      continue
    }
    let answer = match json_field(qj, "answer") {
      Some(v) => parse_answer_field(v, options)
      None => 0
    }
    let explanation = json_string_field(qj, "explanation")
    questions.push({
      prompt,
      options,
      answer,
      explanation,
      direction: "reading",
    })
  }
  if questions.is_empty() {
    return Err("LLM 返回的题目格式不完整")
  }
  Ok(questions)
}

///|
/// 解析阅读树衍生段落 JSON：{title, en, zh}
pub fn parse_expansion_content(
  content : String,
) -> Result[ExpansionDraft, String] {
  let json = match extract_json_text(content) {
    Ok(j) => j
    Err(e) => return Err(e)
  }
  let title = json_string_field(json, "title")
  let mut en = json_string_field(json, "en")
  if en == "" {
    en = json_string_field(json, "passage")
  }
  if en == "" {
    en = json_string_field(json, "text")
  }
  if en == "" {
    return Err("LLM 返回缺少 en 字段")
  }
  let mut zh = json_string_field(json, "zh")
  if zh == "" {
    zh = json_string_field(json, "translation")
  }
  Ok({ title: if title == "" { "New Branch" } else { title }, en, zh, })
}

///|
/// 解析段落翻译 JSON：{"translation": "..."}
pub fn parse_translation_content(content : String) -> Result[String, String] {
  match extract_json_text(content) {
    Ok(json) => {
      let mut t = json_string_field(json, "translation")
      if t == "" {
        t = json_string_field(json, "zh")
      }
      if t == "" {
        t = json_string_field(json, "text")
      }
      if t == "" {
        Err("翻译结果缺少 translation 字段")
      } else {
        Ok(t)
      }
    }
    Err(_) => {
      let t = content.trim().to_owned()
      if t == "" {
        Err("翻译结果为空")
      } else {
        Ok(t)
      }
    }
  }
}

///|
/// 解析单词扩展解释（纯文本即可）。
pub fn parse_explain_content(content : String) -> String {
  let t = content.trim().to_owned()
  // 若模型返回 JSON {"explanation": "..."} 则取出字段
  match extract_json_text(content) {
    Ok(json) => {
      let e = json_string_field(json, "explanation")
      if e != "" {
        e
      } else {
        let z = json_string_field(json, "zh")
        if z != "" {
          z
        } else {
          t
        }
      }
    }
    Err(_) => t
  }
}
