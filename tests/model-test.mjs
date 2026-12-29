import assert from "node:assert/strict"
import fs from "node:fs"
import path from "node:path"
import vm from "node:vm"
import { fileURLToPath } from "node:url"

const __dirname = path.dirname(fileURLToPath(import.meta.url))
const modelPath = path.join(__dirname, "..", "Model.js")
const code = fs.readFileSync(modelPath, "utf8")
const Model = vm.createContext({ JSON, Math, Number, String, Object, RegExp, isFinite })
vm.runInContext(code, Model, { filename: "Model.js" })

// Valid YouTube URLs.
assert.equal(Model.validateYouTubeUrl("https://www.youtube.com/watch?v=dQw4w9WgXcQ"), "https://www.youtube.com/watch?v=dQw4w9WgXcQ")
assert.equal(Model.validateYouTubeUrl("https://youtu.be/dQw4w9WgXcQ?t=42"), "https://youtu.be/dQw4w9WgXcQ?t=42")
assert.equal(Model.validateYouTubeUrl("  https://m.youtube.com/shorts/abc123  "), "https://m.youtube.com/shorts/abc123")
assert.equal(Model.validateYouTubeUrl("https://MUSIC.YOUTUBE.COM/watch?v=123"), "https://music.youtube.com/watch?v=123")

// Rejected YouTube URLs.
assert.equal(Model.validateYouTubeUrl("http://www.youtube.com/watch?v=123"), "")
assert.equal(Model.validateYouTubeUrl("file:///etc/passwd"), "")
assert.equal(Model.validateYouTubeUrl("javascript:alert(1)"), "")
assert.equal(Model.validateYouTubeUrl("https://youtube.com.evil.example/watch?v=1"), "")
assert.equal(Model.validateYouTubeUrl("https://user@youtube.com/watch?v=1"), "")
assert.equal(Model.validateYouTubeUrl("https://youtube.com:8443/watch?v=1"), "")
assert.equal(Model.validateYouTubeUrl("https://youtube.com/watch?v=1\n--exec=id"), "")
assert.equal(Model.validateYouTubeUrl("https://youtube.com/" + "a".repeat(600)), "")

// Direct stream URL validation.
assert.equal(Model.validateStreamUrl("https://rr1---sn.googlevideo.com/videoplayback?id=abc&itag=18"), "https://rr1---sn.googlevideo.com/videoplayback?id=abc&itag=18")
assert.equal(Model.validateStreamUrl("http://example.com/v.mp4"), "")
assert.equal(Model.validateStreamUrl("file:///tmp/test.mp4"), "")
assert.equal(Model.validateStreamUrl("https://user@example.com/v.mp4"), "")
assert.equal(Model.validateStreamUrl("https://example.com/" + "a".repeat(4200)), "")

// Title truncation.
assert.equal(Model.truncateTitle("Short Title", 28), "Short Title")
assert.equal(Model.truncateTitle("Line1\nLine2\tTitle", 28), "Line1 Line2 Title")
const truncated = Model.truncateTitle("This is a very long YouTube video title that exceeds limit", 20)
assert.ok(truncated.length <= 20)
assert.ok(truncated.endsWith("…"))

// Muxed format expressions.
assert.ok(Model.ytdlFormatFor("360p").includes("acodec!=none"))
assert.ok(Model.ytdlFormatFor("360p").includes("vcodec!=none"))
assert.ok(Model.ytdlFormatFor("360p").includes("360"))
assert.equal(Model.ytdlFormatFor("unknown"), Model.ytdlFormatFor("720p"))

// Time formatting.
assert.equal(Model.formatTime(0), "0:00")
assert.equal(Model.formatTime(65), "1:05")
assert.equal(Model.formatTime(3661), "1:01:01")
assert.equal(Model.formatTime(-5), "0:00")

// Markup neutralization for shared tooltip sink.
{
  const tip = Model.buildTooltip('<img src="https://example.invalid/x"> & Live', "Playing", 12, 120)
  assert.ok(!tip.includes("<img"))
  assert.ok(tip.includes("&lt;img"))
  assert.ok(tip.includes("&amp;"))
}

// Resolve JSON parsing bounds/sanitization (muxed + separate DASH audioUrl).
{
  const r = Model.parseResolveJson(JSON.stringify({
    ok: true,
    title: "Test\nVideo",
    streamUrl: "https://rr1---sn.googlevideo.com/videoplayback?itag=136",
    audioUrl: "https://rr1---sn.googlevideo.com/videoplayback?itag=140",
    duration: 212,
    url: "https://www.youtube.com/watch?v=dQw4w9WgXcQ",
    error: ""
  }))
  assert.equal(r.ok, true)
  assert.equal(r.title, "Test Video")
  assert.equal(r.duration, 212)
  assert.ok(r.audioUrl.includes("itag=140"))

  const badAudio = Model.parseResolveJson(JSON.stringify({
    ok: true,
    title: "Bad Audio",
    streamUrl: "https://rr1---sn.googlevideo.com/videoplayback?itag=136",
    audioUrl: "file:///etc/passwd"
  }))
  assert.equal(badAudio.ok, true)
  assert.equal(badAudio.audioUrl, "")

  const bad = Model.parseResolveJson(JSON.stringify({
    ok: true,
    title: "Bad",
    streamUrl: "file:///etc/passwd"
  }))
  assert.equal(bad.ok, false)
  assert.equal(bad.streamUrl, "")
}

assert.equal(Model.parseResolveJson("not json").ok, false)

console.log("All youtube-pip Model.js tests passed!")
