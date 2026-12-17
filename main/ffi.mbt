///|
/// 浏览器侧 FFI：localStorage、时间、文件选择、确认框。
const STORAGE_KEY : String = "superword:state:v1"

///|
const PREFS_KEY : String = "superword:prefs:v1"

///|
extern "js" fn storage_get(key : String) -> String =
  #|(key) => {
  #|  try { return window.localStorage.getItem(key) || "" } catch (_) { return "" }
  #|}

///|
extern "js" fn storage_set(key : String, value : String) -> Unit =
  #|(key, value) => {
  #|  try { window.localStorage.setItem(key, value) } catch (_) {}
  #|}

///|
extern "js" fn now_ms() -> Double =
  #|() => Date.now()

///|
extern "js" fn today_local() -> String =
  #|() => {
  #|  const d = new Date();
  #|  const p = (n) => String(n).padStart(2, "0");
  #|  return `${d.getFullYear()}-${p(d.getMonth() + 1)}-${p(d.getDate())}`;
  #|}

///|
extern "js" fn confirm_js(message : String) -> Bool =
  #|(message) => window.confirm(message)

///|
extern "js" fn pick_text_file() -> @js_async.Promise[String] =
  #|() => new Promise((resolve, reject) => {
  #|  const input = document.createElement("input");
  #|  input.type = "file";
  #|  input.accept = ".txt,.csv,.md,text/plain,text/csv";
  #|  input.style.display = "none";
  #|  document.body.appendChild(input);
  #|  const cleanup = () => { if (input.parentNode) input.parentNode.removeChild(input); };
  #|  input.onchange = () => {
  #|    const file = input.files && input.files[0];
  #|    cleanup();
  #|    if (!file) { resolve(""); return; }
  #|    file.text().then((t) => resolve(t)).catch((e) => reject(e));
  #|  };
  #|  input.oncancel = () => { cleanup(); resolve(""); };
  #|  input.click();
  #|})

///|
pub fn read_text_file_async() -> @js_async.Promise[String] {
  pick_text_file()
}

///|
pub fn current_now() -> Double {
  now_ms()
}

///|
pub fn current_today() -> String {
  today_local()
}

///|
pub fn ask_confirm(message : String) -> Bool {
  confirm_js(message)
}

///|
pub fn persistent_get() -> String {
  storage_get(STORAGE_KEY)
}

///|
pub fn persistent_set(value : String) -> Unit {
  storage_set(STORAGE_KEY, value)
}

///|
pub fn prefs_get() -> String {
  storage_get(PREFS_KEY)
}

///|
pub fn prefs_set(value : String) -> Unit {
  storage_set(PREFS_KEY, value)
}

///|
extern "js" fn set_theme_js(theme : String) -> Unit =
  #|(theme) => {
  #|  try { document.documentElement.setAttribute("data-theme", theme) } catch (_) {}
  #|}

///|
pub fn apply_theme(theme : String) -> Unit {
  set_theme_js(theme)
}

///|
extern "js" fn is_text_input_js() -> Bool =
  #|() => {
  #|  const el = document.activeElement;
  #|  if (!el) return false;
  #|  const tag = (el.tagName || "").toUpperCase();
  #|  return tag === "INPUT" || tag === "TEXTAREA" || el.isContentEditable === true;
  #|}

///|
pub fn is_text_input_focused() -> Bool {
  is_text_input_js()
}

///|
extern "js" fn speak_word_js(word : String) -> Unit =
  #|(word) => {
  #|  try {
  #|    if (typeof window === "undefined" || !window.speechSynthesis) return;
  #|    window.speechSynthesis.cancel();
  #|    const utter = new SpeechSynthesisUtterance(word);
  #|    utter.lang = "en-US";
  #|    utter.rate = 0.92;
  #|    window.speechSynthesis.speak(utter);
  #|  } catch (_) {}
  #|}

///|
pub fn speak_word(word : String) -> Unit {
  speak_word_js(word)
}

///|
extern "js" fn download_text_js(
  filename : String,
  content : String,
  mime : String,
) -> Unit =
  #|(filename, content, mime) => {
  #|  try {
  #|    const blob = new Blob([content], { type: mime || "application/octet-stream" });
  #|    const url = URL.createObjectURL(blob);
  #|    const a = document.createElement("a");
  #|    a.href = url;
  #|    a.download = filename;
  #|    document.body.appendChild(a);
  #|    a.click();
  #|    document.body.removeChild(a);
  #|    setTimeout(() => URL.revokeObjectURL(url), 1000);
  #|  } catch (_) {}
  #|}

///|
pub fn download_text(
  filename : String,
  content : String,
  mime : String,
) -> Unit {
  download_text_js(filename, content, mime)
}
