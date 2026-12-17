///|
/// 内置英汉词典：加载 assets/dict.json 到全局只读映射，供查词/导入补全使用。
let empty_dict : Map[String, DictEntry] = Map([])

///|
let dict_ref : @ref.Ref[Map[String, DictEntry]] = @ref.Ref(empty_dict)

///|
fn dict_field_str(fields : Map[String, @json.Json], key : String) -> String {
  match fields.get(key) {
    Some(@json.Json::String(s)) => s
    _ => ""
  }
}

///|
/// 解析 dict.json 文本并写入全局词典；返回词条数量。
pub fn dict_load_raw(raw : String) -> Int32 {
  let parsed = @json.parse(raw) catch { _ => return -1 }
  let out : Map[String, DictEntry] = Map([])
  match parsed {
    @json.Json::Object(obj) =>
      obj.each(fn(k, v) {
        match v {
          @json.Json::Object(fields) => {
            let t = dict_field_str(fields, "t")
            if t != "" {
              let p = dict_field_str(fields, "p")
              out.set(k, { p, t, })
            }
          }
          _ => ()
        }
      })
    _ => return -1
  }
  let count = out.length()
  dict_ref.val = out
  count
}

///|
pub fn dict_lookup(word : String) -> DictEntry? {
  let key = @lib.normalize_word(word)
  if key == "" {
    return None
  }
  dict_ref.val.get(key)
}

///|
pub fn dict_size() -> Int32 {
  dict_ref.val.length()
}
