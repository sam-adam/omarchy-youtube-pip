// Pure helpers for samsuh.youtube-pip (Qt-free, locale-free).
// Tested directly under Node in tests/model-test.mjs.

var MAX_URL_LEN = 512
var MAX_STREAM_URL_LEN = 4096
var MAX_TITLE_LEN = 160

var ALLOWED_HOSTS = {
  "youtube.com": true,
  "www.youtube.com": true,
  "m.youtube.com": true,
  "music.youtube.com": true,
  "youtu.be": true,
  "www.youtube-nocookie.com": true
}

// Prefer single muxed streams (audio + video together) so QtMultimedia
// MediaPlayer plays smoothly inside the popup without a separate window.
var QUALITY_FORMATS = {
  "360p": "best[ext=mp4][acodec!=none][vcodec!=none][height<=360]/best[acodec!=none][vcodec!=none][height<=360]/best[acodec!=none][vcodec!=none]",
  "720p": "best[ext=mp4][acodec!=none][vcodec!=none][height<=720]/best[acodec!=none][vcodec!=none][height<=720]/best[acodec!=none][vcodec!=none]",
  "Best": "best[ext=mp4][acodec!=none][vcodec!=none]/best[acodec!=none][vcodec!=none]"
}

function clampNumber(value, minVal, maxVal, fallback) {
  var n = Number(value)
  if (!isFinite(n)) return fallback
  if (n < minVal) return minVal
  if (n > maxVal) return maxVal
  return n
}

function neutralizeMarkup(value) {
  var s = String(value === undefined || value === null ? "" : value)
  return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
}

function cleanText(value, maxLen) {
  var limit = maxLen > 0 ? maxLen : MAX_TITLE_LEN
  var s = String(value === undefined || value === null ? "" : value)
    .replace(/[\r\n\t]+/g, " ")
    .replace(/\s+/g, " ")
    .replace(/^\s+|\s+$/g, "")
  if (s.length > limit) s = s.slice(0, limit)
  return s
}

function truncateTitle(title, maxChars) {
  var limit = Math.floor(clampNumber(maxChars, 10, 60, 28))
  var cleaned = cleanText(title, MAX_TITLE_LEN)
  if (cleaned === "") return ""
  if (cleaned.length <= limit) return cleaned
  return cleaned.slice(0, Math.max(1, limit - 1)).replace(/\s+$/g, "") + "…"
}

// Strict HTTPS YouTube URL validation. Returns normalized URL string or "".
function validateYouTubeUrl(raw) {
  if (raw === undefined || raw === null) return ""
  var s = String(raw).replace(/^\s+|\s+$/g, "")
  if (s.length === 0 || s.length > MAX_URL_LEN) return ""
  if (/[\x00-\x20\x7f]/.test(s)) return ""
  if (!/^https:\/\//i.test(s)) return ""

  var afterScheme = s.slice(8)
  var authEnd = afterScheme.search(/[/?#]/)
  var authority = authEnd === -1 ? afterScheme : afterScheme.slice(0, authEnd)
  if (authority === "" || authority.indexOf("@") !== -1 || authority.indexOf("\\") !== -1) return ""
  if (authority.indexOf(":") !== -1) return ""

  var host = authority.toLowerCase()
  if (!ALLOWED_HOSTS[host]) return ""

  var rest = authEnd === -1 ? "/" : afterScheme.slice(authEnd)
  if (rest.indexOf("\\") !== -1) return ""
  return "https://" + host + rest
}

// Validate a resolved direct HTTPS media stream URL returned by yt-dlp.
function validateStreamUrl(raw) {
  if (raw === undefined || raw === null) return ""
  var s = String(raw).replace(/^\s+|\s+$/g, "")
  if (s.length === 0 || s.length > MAX_STREAM_URL_LEN) return ""
  if (/[\x00-\x20\x7f\\]/.test(s)) return ""
  if (!/^https:\/\//i.test(s)) return ""
  var afterScheme = s.slice(8)
  var authEnd = afterScheme.search(/[/?#]/)
  var authority = authEnd === -1 ? afterScheme : afterScheme.slice(0, authEnd)
  if (authority === "" || authority.indexOf("@") !== -1) return ""
  return s
}

function ytdlFormatFor(quality) {
  var key = String(quality || "720p")
  return QUALITY_FORMATS[key] || QUALITY_FORMATS["720p"]
}

function formatTime(seconds) {
  var total = Math.floor(Number(seconds))
  if (!isFinite(total) || total < 0) return "0:00"
  var hours = Math.floor(total / 3600)
  var mins = Math.floor((total % 3600) / 60)
  var secs = total % 60
  var padSecs = (secs < 10 ? "0" : "") + secs
  if (hours > 0) {
    var padMins = (mins < 10 ? "0" : "") + mins
    return hours + ":" + padMins + ":" + padSecs
  }
  return mins + ":" + padSecs
}

function parseResolveJson(raw) {
  var empty = { ok: false, title: "", streamUrl: "", audioUrl: "", duration: 0, url: "", error: "Failed to resolve stream." }
  var text = String(raw || "").replace(/^\s+|\s+$/g, "")
  if (!text || text.length > 32768) return empty
  try {
    var parsed = JSON.parse(text)
    if (!parsed || typeof parsed !== "object") return empty
    var streamUrl = validateStreamUrl(parsed.streamUrl || "")
    var audioUrl = parsed.audioUrl ? validateStreamUrl(parsed.audioUrl) : ""
    var ok = parsed.ok === true && streamUrl !== ""
    return {
      ok: ok,
      title: cleanText(parsed.title || "", MAX_TITLE_LEN),
      streamUrl: ok ? streamUrl : "",
      audioUrl: ok ? audioUrl : "",
      duration: clampNumber(parsed.duration, 0, 86400 * 7, 0),
      url: validateYouTubeUrl(parsed.url || ""),
      error: cleanText(parsed.error || (ok ? "" : "No playable stream URL found."), 240)
    }
  } catch (e) {
    return empty
  }
}

function buildTooltip(title, stateLabel, positionSec, durationSec) {
  if (!stateLabel || stateLabel === "Idle") {
    return "YouTube Player · Idle\nClick to paste a YouTube URL"
  }
  var lines = ["YouTube Player · " + stateLabel]
  if (title) lines.push(cleanText(title, MAX_TITLE_LEN))
  if (durationSec > 0) lines.push(formatTime(positionSec) + " / " + formatTime(durationSec))
  lines.push("Left-click: video · Right-click: play/pause · Scroll: volume")
  return neutralizeMarkup(lines.join("\n"))
}
