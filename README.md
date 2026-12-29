# YouTube Player

An Omarchy shell bar widget that shows the active YouTube video title in the bar and plays the video **directly inside the popup panel** using `yt-dlp` and `QtMultimedia` — no separate browser or video window required.

![YouTube Player preview](preview.png)

## Features

- Live truncated video title and play/pause indicator right in the bar
- Embedded `16:9` video player (`QtMultimedia` `VideoOutput` + `MediaPlayer`) inside the `KeyboardPanel` popup card
- Supports both **muxed single streams** and **separate DASH video + audio streams** (360p, 720p, and up to 1080p) with dedicated `AudioOutput` instances and drift syncing
- Click the video frame to play/pause
- Seek slider with timestamps, `-10s` / `Play/Pause` / `+10s` / `Stop` controls, and volume slider with `Mute`
- Bar interactions:
  - **Left-click:** open/close player popup
  - **Right-click / middle-click:** play/pause
  - **Scroll wheel:** adjust volume (`±5%`)
- IPC target: `omarchy-shell samsuh.youtube-pip <open|close|toggle|playPause|stop>`
- Background audio continues when closing the popup (configurable via `pauseOnClose`)
- Omarchy 4.5+ compatible (`PluginBarApi`, `Text.PlainText`, `Style.duration()`, `Commons.Translations`)

## Requirements / Dependencies

- Omarchy `4.5+` (with `omarchy-shell`)
- `yt-dlp` (resolves YouTube stream URLs)
- `python3` (runs the lightweight `bin/yt-pip-ctl` resolver)
- `qt6-multimedia` with FFmpeg backend (for embedded `VideoOutput` / `MediaPlayer` playback)
- Optional (development only): Node.js to run `tests/model-test.mjs`

## Installation

Install directly from GitHub:

```bash
omarchy plugin add https://github.com/sam-adam/omarchy-youtube-pip --enable
```

Move it to your preferred bar section if desired:

```bash
omarchy bar move samsuh.youtube-pip --section centerBegin
```

## Configuration

Configure options in `~/.config/omarchy/shell.json` under the `samsuh.youtube-pip` entry:

```json
{
  "id": "samsuh.youtube-pip",
  "maxBarTitleChars": 28,
  "videoQuality": "720p",
  "playerWidth": 420,
  "pauseOnClose": false
}
```

| Key | Type | Default | Description |
| --- | --- | --- | --- |
| `maxBarTitleChars` | integer (`10–60`) | `28` | Max characters shown for the title in the bar |
| `videoQuality` | `360p` \| `720p` \| `Best` | `"720p"` | Target maximum stream resolution |
| `playerWidth` | integer (`320–720`) | `420` | Popup player width in logical pixels |
| `pauseOnClose` | boolean | `false` | Pause playback automatically when closing the popup |

## Validation & Tests

```bash
node tests/model-test.mjs
omarchy plugin validate .
```

## Removal

```bash
omarchy plugin remove samsuh.youtube-pip
```

## Security & Privacy

- Only accepts `https://` URLs on allowlisted YouTube domains (`youtube.com`, `www.youtube.com`, `m.youtube.com`, `music.youtube.com`, `youtu.be`, `www.youtube-nocookie.com`).
- Resolved media stream URLs must be `https://` without userinfo, backslashes, or control characters and are length-bounded.
- `bin/yt-pip-ctl` invokes `yt-dlp` strictly via an argv list with `--` before the URL (never `shell=True`).
- All dynamic titles and error text are rendered as `Text.PlainText` and markup-neutralized before being passed to shared bar tooltips.
- Network requests occur only when you submit a YouTube URL and during active playback.

## License

[MIT](LICENSE)
