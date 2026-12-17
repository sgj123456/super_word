/// 数据备份：将主数据与偏好一起导出为 JSON，并容错解析恢复。

///|
#derive(ToJson)
pub(all) struct BackupEnvelope {
  version : Int32
  data : PersistedState
  prefs : Prefs
}

///|
pub fn make_backup(data : PersistedState, prefs : Prefs) -> String {
  let env : BackupEnvelope = { version: 1, data, prefs, }
  @json.to_json(env).stringify(indent=2)
}

///|
/// 解析备份文件：支持带 {version,data,prefs} 外壳的格式，也兼容直接导出
/// PersistedState 的 JSON。
pub fn parse_backup(raw : String) -> Result[(PersistedState, Prefs), String] {
  let parsed = @json.parse(raw) catch {
    e => return Err("备份文件不是合法 JSON：\{e}")
  }
  match parsed {
    @json.Json::Object(obj) => {
      let data_json = match obj.get("data") {
        Some(v) => v
        None => parsed
      }
      let data : PersistedState = @json.from_json(data_json) catch {
        e => return Err("备份数据结构无效：\{e}")
      }
      let prefs = match obj.get("prefs") {
        Some(p) => prefs_from_json(p.stringify())
        None => default_prefs()
      }
      Ok((data, prefs))
    }
    _ => Err("备份文件格式不正确：应为 JSON 对象")
  }
}
