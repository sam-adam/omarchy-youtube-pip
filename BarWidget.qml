import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Bar widget displaying the active YouTube title in the bar and playing the
// video directly inside the popup card using yt-dlp + QtMultimedia.
BarWidget {
  id: root
  moduleName: "samsuh.youtube-pip"

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string ctlPath: {
    var raw = String(Qt.resolvedUrl("bin/yt-pip-ctl"))
    return raw.indexOf("file://") === 0 ? decodeURIComponent(raw.slice(7)) : raw
  }

  readonly property int maxBarTitleChars: Math.round(Model.clampNumber(setting("maxBarTitleChars", 28), 10, 60, 28))
  readonly property string videoQuality: String(setting("videoQuality", "720p"))
  readonly property int playerWidth: Math.round(Model.clampNumber(setting("playerWidth", 420), 320, 720, 420))
  readonly property bool pauseOnClose: setting("pauseOnClose", false) === true

  property string videoTitle: ""
  property string sourcePageUrl: ""
  property string errorMessage: ""
  property bool resolving: false
  property bool hasMedia: false
  property bool hasSeparateAudio: false
  property real resolvedDurationSec: 0
  property real volumePercent: 80
  property bool muted: false

  readonly property bool isPlaying: mediaPlayer.playbackState === MediaPlayer.PlayingState
  readonly property bool isPaused: mediaPlayer.playbackState === MediaPlayer.PausedState
  readonly property bool isBuffering: resolving
    || mediaPlayer.mediaStatus === MediaPlayer.LoadingMedia
    || mediaPlayer.mediaStatus === MediaPlayer.BufferingMedia
    || (hasSeparateAudio && (audioPlayer.mediaStatus === MediaPlayer.LoadingMedia || audioPlayer.mediaStatus === MediaPlayer.BufferingMedia))
  readonly property real positionSec: Math.max(0, mediaPlayer.position / 1000)
  readonly property real durationSec: mediaPlayer.duration > 0 ? (mediaPlayer.duration / 1000) : resolvedDurationSec

  readonly property string stateLabel: {
    if (errorMessage !== "" && !hasMedia && !resolving) return "Error"
    if (resolving) return "Loading"
    if (!hasMedia) return "Idle"
    if (isBuffering && !isPaused) return "Loading"
    return isPlaying ? "Playing" : "Paused"
  }

  readonly property string barGlyph: {
    if (!hasMedia && !resolving) return "󰗃"
    if (isBuffering && !isPaused) return "󰔟"
    return isPlaying ? "󰏤" : "󰐊"
  }

  readonly property string barLabel: {
    if (resolving) return strings.t("panel.badgeLoading")
    if (!hasMedia) return strings.t("bar.idleLabel")
    var t = Model.truncateTitle(videoTitle, maxBarTitleChars)
    return t !== "" ? t : strings.t("panel.badgePlaying")
  }

  readonly property string tooltipText: Model.buildTooltip(videoTitle, stateLabel, positionSec, durationSec)

  function playUrl(rawUrl) {
    var clean = Model.validateYouTubeUrl(rawUrl)
    if (!clean) {
      errorMessage = strings.t("panel.invalidUrl")
      return false
    }
    if (resolveProc.running) resolveProc.running = false
    errorMessage = ""
    resolving = true
    sourcePageUrl = clean
    videoTitle = ""
    resolvedDurationSec = 0
    resolveProc.command = [ctlPath, "resolve", clean, videoQuality]
    resolveProc.running = true
    return true
  }

  function togglePlayPause() {
    if (!hasMedia) {
      togglePanel()
      return
    }
    if (isPlaying) {
      mediaPlayer.pause()
      if (hasSeparateAudio) audioPlayer.pause()
    } else {
      if (hasSeparateAudio) {
        audioPlayer.position = mediaPlayer.position
        audioPlayer.play()
      }
      mediaPlayer.play()
    }
  }

  function seekBy(seconds) {
    if (!hasMedia) return
    seekTo(positionSec + seconds)
  }

  function seekTo(seconds) {
    if (!hasMedia) return
    var maxMs = mediaPlayer.duration > 0 ? mediaPlayer.duration : Math.round(resolvedDurationSec * 1000)
    var targetMs = Math.max(0, Math.round(Number(seconds) * 1000))
    if (maxMs > 0) targetMs = Math.min(maxMs, targetMs)
    mediaPlayer.position = targetMs
    if (hasSeparateAudio) audioPlayer.position = targetMs
  }

  function setVolume(vol) {
    volumePercent = Math.round(Model.clampNumber(vol, 0, 100, 80))
    if (volumePercent > 0 && muted) muted = false
  }

  function adjustVolume(delta) {
    setVolume(volumePercent + delta)
  }

  function toggleMute() {
    muted = !muted
  }

  function stopPlayback() {
    if (resolveProc.running) resolveProc.running = false
    resolving = false
    mediaPlayer.stop()
    mediaPlayer.source = ""
    audioPlayer.stop()
    audioPlayer.source = ""
    hasSeparateAudio = false
    hasMedia = false
    videoTitle = ""
    sourcePageUrl = ""
    resolvedDurationSec = 0
    errorMessage = ""
  }

  function attachVideoOutput() {
    var target = panelLoader.item
    if (target && target.videoOutput) {
      mediaPlayer.videoOutput = target.videoOutput
    }
  }

  // ---- Popup contract for Bar.findPanelWidget / shell.summon routing.
  readonly property bool opened: panelLoader.item ? panelLoader.item.opened === true : false
  readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing === true : false

  function open() {
    attachVideoOutput()
    if (panelLoader.item) panelLoader.item.open()
  }

  function close() {
    if (pauseOnClose && isPlaying) {
      mediaPlayer.pause()
      if (hasSeparateAudio) audioPlayer.pause()
    }
    if (panelLoader.item) panelLoader.item.close()
  }

  function togglePanel() {
    if (opened) close()
    else open()
  }

  function closeForPopoutSwitch() {
    if (pauseOnClose && isPlaying) {
      mediaPlayer.pause()
      if (hasSeparateAudio) audioPlayer.pause()
    }
    if (panelLoader.item) panelLoader.item.closeForPopoutSwitch()
  }

  readonly property real openPanelIndicatorWidth: contentRow.implicitWidth
  readonly property real openPanelIndicatorHeight: Style.bar.iconSlot

  function injectPanel() {
    var target = panelLoader.item
    if (!target) return
    if ("bar" in target) target.bar = root.bar
    if ("settings" in target) target.settings = root.settings
    if ("anchorItem" in target) target.anchorItem = button
    if ("hostWidget" in target) target.hostWidget = root
    if ("playerWidth" in target) target.playerWidth = root.playerWidth
    if ("videoTitle" in target) target.videoTitle = root.videoTitle
    if ("errorMessage" in target) target.errorMessage = root.errorMessage
    if ("hasMedia" in target) target.hasMedia = root.hasMedia
    if ("resolving" in target) target.resolving = root.resolving
    if ("isPlaying" in target) target.isPlaying = root.isPlaying
    if ("isPaused" in target) target.isPaused = root.isPaused
    if ("isBuffering" in target) target.isBuffering = root.isBuffering
    if ("stateLabel" in target) target.stateLabel = root.stateLabel
    if ("positionSec" in target) target.positionSec = root.positionSec
    if ("durationSec" in target) target.durationSec = root.durationSec
    if ("volumePercent" in target) target.volumePercent = root.volumePercent
    if ("muted" in target) target.muted = root.muted
    attachVideoOutput()
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  onBarChanged: injectPanel()
  onSettingsChanged: injectPanel()
  onPlayerWidthChanged: injectPanel()
  onVideoTitleChanged: injectPanel()
  onErrorMessageChanged: injectPanel()
  onHasMediaChanged: injectPanel()
  onResolvingChanged: injectPanel()
  onIsPlayingChanged: injectPanel()
  onIsPausedChanged: injectPanel()
  onIsBufferingChanged: injectPanel()
  onStateLabelChanged: injectPanel()
  onPositionSecChanged: injectPanel()
  onDurationSecChanged: injectPanel()
  onVolumePercentChanged: injectPanel()
  onMutedChanged: injectPanel()

  AudioOutput {
    id: videoAudioOutput
    volume: (root.muted || root.hasSeparateAudio) ? 0 : (root.volumePercent / 100)
    muted: root.muted || root.hasSeparateAudio
  }

  AudioOutput {
    id: dashAudioOutput
    volume: (root.muted || !root.hasSeparateAudio) ? 0 : (root.volumePercent / 100)
    muted: root.muted || !root.hasSeparateAudio
  }

  MediaPlayer {
    id: mediaPlayer
    audioOutput: videoAudioOutput
    onErrorOccurred: function(error, errorString) {
      if (error !== MediaPlayer.NoError) {
        root.errorMessage = String(errorString || "Playback error").slice(0, 200)
      }
    }
    onMediaStatusChanged: {
      if (mediaStatus === MediaPlayer.EndOfMedia) {
        mediaPlayer.pause()
        if (root.hasSeparateAudio) audioPlayer.pause()
      } else if (mediaStatus === MediaPlayer.LoadedMedia && root.hasSeparateAudio && root.isPlaying) {
        audioPlayer.position = mediaPlayer.position
        audioPlayer.play()
      }
    }
  }

  MediaPlayer {
    id: audioPlayer
    audioOutput: dashAudioOutput
    onErrorOccurred: function(error, errorString) {
      if (error !== MediaPlayer.NoError && root.hasSeparateAudio) {
        root.errorMessage = String(errorString || "Audio error").slice(0, 200)
      }
    }
    onMediaStatusChanged: {
      if (mediaStatus === MediaPlayer.LoadedMedia && root.hasSeparateAudio && root.isPlaying) {
        audioPlayer.position = mediaPlayer.position
        audioPlayer.play()
      }
    }
  }

  Timer {
    id: avSyncTimer
    interval: 2000
    repeat: true
    running: root.hasSeparateAudio && root.isPlaying
    onTriggered: {
      if (audioPlayer.playbackState !== MediaPlayer.PlayingState) {
        audioPlayer.position = mediaPlayer.position
        audioPlayer.play()
        return
      }
      var drift = Math.abs(audioPlayer.position - mediaPlayer.position)
      if (drift > 350) audioPlayer.position = mediaPlayer.position
    }
  }

  Process {
    id: resolveProc
    running: false
    stdout: StdioCollector {
      id: resolveOut
      onStreamFinished: {
        var res = Model.parseResolveJson(resolveOut.text)
        root.resolving = false
        if (!res.ok) {
          root.errorMessage = res.error || "Could not resolve YouTube stream."
          return
        }
        root.videoTitle = res.title
        root.resolvedDurationSec = res.duration
        root.sourcePageUrl = res.url
        root.errorMessage = ""
        root.hasSeparateAudio = res.audioUrl !== ""
        root.hasMedia = true
        root.attachVideoOutput()
        mediaPlayer.source = res.streamUrl
        if (root.hasSeparateAudio) {
          audioPlayer.source = res.audioUrl
          audioPlayer.play()
        } else {
          audioPlayer.stop()
          audioPlayer.source = ""
        }
        mediaPlayer.play()
      }
    }
    onExited: function(exitCode) {
      if (root.resolving && exitCode !== 0 && root.errorMessage === "") {
        root.resolving = false
        root.errorMessage = "yt-dlp exited with code " + exitCode
      }
    }
  }

  Loader {
    id: panelLoader
    active: true
    source: Qt.resolvedUrl("Panel.qml")
    visible: false
    onLoaded: {
      root.injectPanel()
      Qt.callLater(root.injectPanel)
    }
  }

  ShellIpc {
    target: "samsuh.youtube-pip"

    function open(): void { root.open() }
    function close(): void { root.close() }
    function show(): void { root.open() }
    function hide(): void { root.close() }
    function toggle(): void { root.togglePanel() }
    function playPause(): void { root.togglePlayPause() }
    function stop(): void { root.stopPlayback() }
  }

  WidgetButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    labelVisible: false
    hasVisualContent: true
    tooltipText: root.tooltipText
    fixedWidth: root.vertical ? root.barSize : (contentRow.implicitWidth + Style.space(14))
    fixedHeight: root.vertical ? Style.bar.iconSlot : root.barSize

    onPressed: function(b) {
      if (b === Qt.RightButton || b === Qt.MiddleButton) root.togglePlayPause()
      else root.togglePanel()
    }

    onWheelMoved: function(delta) {
      if (!root.hasMedia) return
      root.adjustVolume(delta > 0 ? 5 : -5)
    }

    Row {
      id: contentRow
      anchors.centerIn: parent
      spacing: Style.space(6)
      scale: button.pressScale

      PlainText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.barGlyph
        color: root.isPlaying ? "#e05252" : button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.bar.iconFont
        renderType: Text.NativeRendering
      }

      PlainText {
        visible: !root.vertical && root.barLabel !== ""
        anchors.verticalCenter: parent.verticalCenter
        text: root.barLabel
        color: button.foreground
        font.family: button.fontFamily
        font.pixelSize: Style.font.bodySmall
        font.bold: root.hasMedia
        renderType: Text.NativeRendering
      }
    }
  }
}
