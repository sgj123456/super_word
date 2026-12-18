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
/// 朗读单词。成功时 resolve "ok"，失败时 resolve 一句中文原因（不再静默失败）。
/// 关键点：
/// 1. 语音列表可能异步加载，getVoices() 首次为空时等待 voiceschanged 再重试；
/// 2. 显式挑选 en-* 音色，避免引擎默认用中文或其它语言读英文；
/// 3. onerror 的错误码翻译成可操作的提示（如 Linux 缺 speech-dispatcher）。
extern "js" fn speak_word_js(word : String) -> @js_async.Promise[String] =
  #|(word) => new Promise((resolve) => {
  #|  try {
  #|    if (typeof window === "undefined" || !window.speechSynthesis || typeof SpeechSynthesisUtterance === "undefined") {
  #|      resolve("当前浏览器不支持语音合成，无法发音。");
  #|      return;
  #|    }
  #|    const synth = window.speechSynthesis;
  #|    let settled = false;
  #|    const finish = (msg) => { if (!settled) { settled = true; resolve(msg); } };
  #|    const hint = (code) => {
  #|      const c = String(code || "unknown");
  #|      if (c === "canceled" || c === "interrupted") return "ok";
  #|      if (c === "not-allowed") return "浏览器拦截了语音播放，请再点一次发音按钮。";
  #|      if (c === "synthesis-unavailable" || c === "synthesis-failed") {
  #|        return "系统没有可用的语音引擎，无法发音。Linux 上的 Chromium 需要启用 speech-dispatcher 且安装 espeak-ng。";
  #|      }
  #|      if (c === "voice-unavailable") return "所选英文音色不可用，请更换系统语音包。";
  #|      return "发音失败（" + c + "）。";
  #|    };
  #|    const pickVoice = () => {
  #|      const voices = synth.getVoices() || [];
  #|      if (voices.length === 0) return null;
  #|      const lang = (v) => String(v.lang || "").toLowerCase();
  #|      return voices.find((v) => lang(v).startsWith("en-us"))
  #|        || voices.find((v) => lang(v).startsWith("en-gb"))
  #|        || voices.find((v) => lang(v).startsWith("en"))
  #|        || null;
  #|    };
  #|    const speakNow = (round) => {
  #|      if (settled) return;
  #|      const voices = synth.getVoices() || [];
  #|      if (voices.length === 0 && round < 4) {
  #|        setTimeout(() => speakNow(round + 1), 250);
  #|        return;
  #|      }
  #|      if (voices.length === 0) {
  #|        finish("没有可用的语音引擎，无法发音。Linux 上的 Chromium 需以 --enable-speech-dispatcher 启动，并安装 espeak-ng 与 pipewire-pulse。");
  #|        return;
  #|      }
  #|      synth.cancel();
  #|      const utter = new SpeechSynthesisUtterance(word);
  #|      utter.lang = "en-US";
  #|      utter.rate = 0.92;
  #|      const voice = pickVoice();
  #|      if (voice) utter.voice = voice;
  #|      utter.onend = () => finish("ok");
  #|      utter.onerror = (e) => finish(hint(e && e.error));
  #|      try {
  #|        synth.speak(utter);
  #|      } catch (err) {
  #|        finish("发音调用失败：" + String(err));
  #|        return;
  #|      }
  #|      setTimeout(() => {
  #|        if (!settled && !synth.speaking) finish("ok");
  #|        else if (!settled) finish("语音引擎无响应（可能缺少音频后端），请检查系统语音服务。");
  #|      }, 4000);
  #|    };
  #|    if (synth.getVoices().length === 0) {
  #|      const onVoices = () => { synth.removeEventListener("voiceschanged", onVoices); speakNow(0); };
  #|      synth.addEventListener("voiceschanged", onVoices);
  #|      setTimeout(() => { synth.removeEventListener("voiceschanged", onVoices); speakNow(0); }, 600);
  #|    } else {
  #|      speakNow(0);
  #|    }
  #|  } catch (err) {
  #|    resolve("发音失败：" + String(err));
  #|  }
  #|})

///|
pub fn speak_word_async(word : String) -> @js_async.Promise[String] {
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
