///|
/// 文本处理：英文分词、单词规范化、段落切分、词表导入解析。
pub fn is_ascii_letter(c : Char) -> Bool {
  let n = c.to_int()
  (n >= 65 && n <= 90) || (n >= 97 && n <= 122)
}

///|
/// 规范化单词：转小写、仅保留字母与内部撇号/连字符，去掉首尾非字母。
pub fn normalize_word(raw : String) -> String {
  let chars : Array[Char] = []
  for c in raw.to_lower() {
    let cc = if c == '’' { '\'' } else { c }
    if is_ascii_letter(cc) || cc == '\'' || cc == '-' {
      chars.push(cc)
    }
  }
  let mut start = 0
  let mut end = chars.length()
  while start < end && !is_ascii_letter(chars[start]) {
    start += 1
  }
  while end > start && !is_ascii_letter(chars[end - 1]) {
    end -= 1
  }
  let sb = StringBuilder()
  for i in start..<end {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
#derive(Eq)
pub(all) struct Token {
  text : String
  key : String
  is_word : Bool
}

///|
fn chars_to_string(chars : Array[Char], start : Int32, end : Int32) -> String {
  let sb = StringBuilder()
  for i in start..<end {
    sb.write_char(chars[i])
  }
  sb.to_string()
}

///|
/// 将文本拆成 token：英文单词（可点击）与其余字符（空白/标点）交替。
pub fn tokenize(text : String) -> Array[Token] {
  let chars : Array[Char] = []
  for c in text {
    chars.push(c)
  }
  let tokens : Array[Token] = []
  let n = chars.length()
  let mut i = 0
  while i < n {
    if is_ascii_letter(chars[i]) {
      let start = i
      i += 1
      while i < n {
        let c = chars[i]
        if is_ascii_letter(c) {
          i += 1
        } else if (c == '\'' || c == '’' || c == '-') &&
          i + 1 < n &&
          is_ascii_letter(chars[i + 1]) {
          i += 1
        } else {
          break
        }
      }
      let word_text = chars_to_string(chars, start, i)
      tokens.push({
        text: word_text,
        key: normalize_word(word_text),
        is_word: true,
      })
    } else {
      let start = i
      while i < n && !is_ascii_letter(chars[i]) {
        i += 1
      }
      tokens.push({
        text: chars_to_string(chars, start, i),
        key: "",
        is_word: false,
      })
    }
  }
  tokens
}

///|
/// 将文章切分为段落：有空行时按空行分块并合并块内换行；否则每行一段。
pub fn split_paragraphs(text : String) -> Array[String] {
  let lines : Array[String] = []
  let mut has_blank = false
  for line in text.split("\n") {
    let t = line.trim().to_owned().trim().to_owned()
    if t == "" {
      has_blank = true
    }
    lines.push(t)
  }
  let paras : Array[String] = []
  if has_blank {
    let sb = StringBuilder()
    for line in lines {
      if line == "" {
        let p = sb.to_string().trim().to_owned()
        if p != "" {
          paras.push(p)
        }
        sb.reset()
      } else {
        if sb.to_string() != "" {
          sb.write_char(' ')
        }
        sb.write_string(line)
      }
    }
    let p = sb.to_string().trim().to_owned()
    if p != "" {
      paras.push(p)
    }
  } else {
    for line in lines {
      if line != "" {
        paras.push(line)
      }
    }
  }
  paras
}

///|
#derive(Eq)
pub(all) struct ImportedWord {
  word : String
  phonetic : String
  definition : String
}

///|
fn clean_field(raw : String) -> String {
  let mut t = raw.trim().to_owned()
  if t.length() >= 2 && t.has_prefix("\"") && t.has_suffix("\"") {
    t = t[1:t.length() - 1].to_owned()
  }
  t.trim().to_owned()
}

///|
fn looks_like_phonetic(s : String) -> Bool {
  let t = s.trim().to_owned()
  if t == "" {
    return false
  }
  if t.has_prefix("/") || t.has_prefix("[") || t.has_prefix("ˈ") {
    return true
  }
  for c in t {
    match c {
      'ə'
      | 'æ'
      | 'ɑ'
      | 'ɔ'
      | 'ɪ'
      | 'ʊ'
      | 'ʌ'
      | 'ɜ'
      | 'θ'
      | 'ð'
      | 'ʃ'
      | 'ʒ'
      | 'ŋ'
      | 'ˈ'
      | 'ˌ'
      | 'ː' => return true
      _ => ()
    }
  }
  false
}

///|
fn split_fields(line : String, sep : String) -> Array[String] {
  let out : Array[String] = []
  for part in line.split(sep.to_string_view()) {
    out.push(part.to_owned())
  }
  out
}

///|
/// 解析 CSV 行：双引号内的逗号不作为分隔符，"" 转义为字面双引号。
fn split_csv_fields(line : String) -> Array[String] {
  let chars : Array[Char] = []
  for c in line {
    chars.push(c)
  }
  let out : Array[String] = []
  let sb = StringBuilder()
  let mut in_quotes = false
  let mut has_content = false
  let mut i = 0
  let n = chars.length()
  while i < n {
    let c = chars[i]
    if in_quotes {
      if c == '"' {
        if i + 1 < n && chars[i + 1] == '"' {
          sb.write_char('"')
          i += 2
          continue
        }
        in_quotes = false
        i += 1
        continue
      }
      sb.write_char(c)
      has_content = true
      i += 1
    } else {
      if c == '"' && !has_content {
        in_quotes = true
        i += 1
        continue
      }
      if c == ',' {
        out.push(sb.to_string())
        sb.reset()
        has_content = false
        i += 1
        continue
      }
      sb.write_char(c)
      has_content = true
      i += 1
    }
  }
  out.push(sb.to_string())
  out
}

///|
/// 把指定起始列起的字段用逗号重新拼回，避免释义中的逗号造成字段错位。
fn join_fields(fields : Array[String], start : Int32) -> String {
  if start >= fields.length() {
    return ""
  }
  let sb = StringBuilder()
  for i in start..<fields.length() {
    if i > start {
      sb.write_string(", ")
    }
    sb.write_string(fields[i])
  }
  sb.to_string()
}

///|
/// 解析导入的词表文本。
/// 支持每行：`word`、`word,释义`、`word,音标,释义`、`word,释义,音标`，也支持 Tab 分隔；
/// CSV 字段可用双引号包裹，释义中的逗号（含英文逗号）不会破坏列结构。
pub fn parse_word_list(input : String) -> Array[ImportedWord] {
  let result : Array[ImportedWord] = []
  for raw_line in input.split("\n") {
    let line = raw_line.to_owned().trim().to_owned()
    if line == "" || line.has_prefix("#") || line.has_prefix("//") {
      continue
    }
    let fields : Array[String] = if line.contains("\t") {
      split_fields(line, "\t")
    } else if line.contains(",") {
      split_csv_fields(line)
    } else {
      [line]
    }
    let cleaned : Array[String] = []
    for f in fields {
      cleaned.push(clean_field(f))
    }
    if cleaned.is_empty() {
      continue
    }
    let word = normalize_word(cleaned[0])
    if word == "" {
      continue
    }
    let mut phonetic = ""
    let mut definition = ""
    if cleaned.length() == 2 {
      let second = cleaned[1]
      if looks_like_phonetic(second) {
        phonetic = second.trim(chars="/").to_owned().trim().to_owned()
      } else {
        definition = second
      }
    } else if cleaned.length() >= 3 {
      let second = cleaned[1]
      let third = cleaned[2]
      if looks_like_phonetic(second) && !looks_like_phonetic(third) {
        phonetic = second
        definition = join_fields(cleaned, 2)
      } else if looks_like_phonetic(third) {
        phonetic = third
        let sb = StringBuilder()
        sb.write_string(second)
        if cleaned.length() > 3 {
          sb.write_string(", ")
          sb.write_string(join_fields(cleaned, 3))
        }
        definition = sb.to_string()
      } else {
        // 默认约定：word,音标,释义
        phonetic = second
        definition = join_fields(cleaned, 2)
      }
      phonetic = phonetic.trim(chars="/[]").to_owned().trim().to_owned()
    }
    result.push({ word, phonetic, definition, })
  }
  result
}

///|
/// 解析一行内是否存在单词（供文件名/标题推断等使用）。
pub fn first_word(text : String) -> String {
  for tok in tokenize(text) {
    if tok.is_word {
      return tok.key
    }
  }
  ""
}
