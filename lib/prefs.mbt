///|
/// 用户偏好设置（与主数据分开持久化，字段读取保持向后兼容）。
#derive(Eq, ToJson)
pub(all) struct Prefs {
  daily_review_goal : Int32
  daily_new_limit : Int32
  theme : String
}

///|
pub fn default_prefs() -> Prefs {
  { daily_review_goal: 20, daily_new_limit: 20, theme: "light", }
}

///|
fn json_int_or(
  obj : Map[String, @json.Json],
  key : String,
  fallback : Int32,
) -> Int32 {
  match obj.get(key) {
    Some(@json.Json::Number(n, ..)) => n.to_int()
    _ => fallback
  }
}

///|
fn json_string_or(
  obj : Map[String, @json.Json],
  key : String,
  fallback : String,
) -> String {
  match obj.get(key) {
    Some(@json.Json::String(s)) => s
    _ => fallback
  }
}

///|
/// 容错解析偏好 JSON：缺失或非法字段回退默认值。
pub fn prefs_from_json(raw : String) -> Prefs {
  let base = default_prefs()
  if raw == "" {
    return base
  }
  let parsed = @json.parse(raw) catch { _ => return base }
  match parsed {
    @json.Json::Object(obj) => {
      let goal = json_int_or(obj, "daily_review_goal", base.daily_review_goal).clamp(
        min=1,
        max=500,
      )
      let limit = json_int_or(obj, "daily_new_limit", base.daily_new_limit).clamp(
        min=1,
        max=100,
      )
      let theme = {
        let t = json_string_or(obj, "theme", base.theme)
        if t == "dark" || t == "light" {
          t
        } else {
          "light"
        }
      }
      { daily_review_goal: goal, daily_new_limit: limit, theme, }
    }
    _ => base
  }
}

///|
pub fn prefs_to_json(prefs : Prefs) -> String {
  @json.to_json(prefs).stringify()
}
