import QtQuick
import QtMultimedia
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

// Embedded YouTube player popup card. Renders the video directly inside
// KeyboardPanel via QtMultimedia VideoOutput (no separate window).
Panel {
  id: root
  moduleName: "samsuh.youtube-pip"
  ipcTarget: "samsuh.youtube-pip"
  manageIpc: false

  property var anchorItem: null
  property var hostWidget: null
  readonly property var barIdentity: hostWidget || root
  readonly property alias videoOutput: videoSurface

  property int playerWidth: 420
  property string videoTitle: ""
  property string errorMessage: ""
  property bool hasMedia: false
  property bool resolving: false
  property bool isPlaying: false
  property bool isPaused: false
  property bool isBuffering: false
  property string stateLabel: "Idle"
  property real positionSec: 0
  property real durationSec: 0
  property real volumePercent: 80
  property bool muted: false

  readonly property color fg: Commons.Color.popups.text
  readonly property color dimFg: Qt.rgba(fg.r, fg.g, fg.b, 0.65)
  readonly property color ytRed: "#e05252"

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string badgeText: {
    if (stateLabel === "Error") return strings.t("panel.badgeError")
    if (stateLabel === "Loading") return strings.t("panel.badgeLoading")
    if (stateLabel === "Playing") return strings.t("panel.badgePlaying")
    if (stateLabel === "Paused") return strings.t("panel.badgePaused")
    return strings.t("panel.badgeIdle")
  }

  readonly property string heroTitle: {
    if (hasMedia && videoTitle !== "") return videoTitle
    return strings.t("panel.titleIdle")
  }

  readonly property string heroMeta: {
    if (resolving) return strings.t("panel.metaLoading")
    if (!hasMedia) return strings.t("panel.metaIdle")
    if (durationSec > 0) {
      return strings.t("panel.metaDuration")
        .arg(Model.formatTime(positionSec))
        .arg(Model.formatTime(durationSec))
    }
    return Model.formatTime(positionSec)
  }

  function submitUrl() {
    if (!hostWidget || typeof hostWidget.playUrl !== "function") return
    if (hostWidget.playUrl(urlInput.text)) urlInput.text = ""
  }

  KeyboardPanel {
    id: panel
    anchorItem: root.anchorItem
    bar: root.bar
    owner: root.barIdentity
    open: root.opened
    focusTarget: urlInput
    contentWidth: Style.space(Math.round(Model.clampNumber(root.playerWidth, 320, 720, 420)))
    contentHeight: contentColumn.implicitHeight + padding * 2 + Border.top(borderSpec) + Border.bottom(borderSpec)
    onOpenChanged: if (!open && root.opened) root.close()

    PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      blocked: urlInput.activeFocus
      onCloseRequested: root.close()
      onTextKey: function(text) {
        if (text === " " && root.hostWidget) root.hostWidget.togglePlayPause()
        else if (text === "m" || text === "M") { if (root.hostWidget) root.hostWidget.toggleMute() }
      }

      Column {
        id: contentColumn
        width: parent.width
        spacing: Style.space(10)

        PanelHero {
          width: parent.width
          foreground: root.fg
          fontFamily: root.bar ? root.bar.fontFamily : Style.font.family
          title: root.heroTitle
          meta: root.heroMeta
          detail: root.badgeText

          iconComponent: Rectangle {
            implicitWidth: Style.space(26)
            implicitHeight: Style.space(26)
            width: implicitWidth
            height: implicitHeight
            radius: Math.max(Style.space(6), Style.cornerRadius)
            color: root.hasMedia ? root.ytRed : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.14)

            PlainText {
              anchors.centerIn: parent
              text: root.hasMedia ? (root.isPlaying ? "󰏤" : "󰐊") : "󰗃"
              color: root.hasMedia ? "#ffffff" : root.fg
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.subtitle
            }
          }
        }

        // URL input + Play button.
        Row {
          width: parent.width
          spacing: Style.space(8)

          TextField {
            id: urlInput
            width: parent.width - playBtn.implicitWidth - Style.space(8)
            foreground: root.fg
            placeholderText: strings.t("panel.urlPlaceholder")
            onAccepted: root.submitUrl()
            Keys.onEscapePressed: root.close()
          }

          Button {
            id: playBtn
            text: strings.t("panel.playButton")
            bordered: true
            foreground: root.fg
            anchors.verticalCenter: parent.verticalCenter
            onClicked: root.submitUrl()
          }
        }

        // Embedded 16:9 video frame rendered right inside the popup card.
        Rectangle {
          id: videoFrame
          width: parent.width
          height: Math.round(width * 9 / 16)
          radius: Math.max(Style.space(6), Style.cornerRadius)
          color: "#090c12"
          border.width: 1
          border.color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.16)
          clip: true

          VideoOutput {
            id: videoSurface
            anchors.fill: parent
            fillMode: VideoOutput.PreserveAspectFit
            visible: root.hasMedia
          }

          // Placeholder shown when idle or resolving stream.
          Column {
            visible: !root.hasMedia || root.resolving
            anchors.centerIn: parent
            spacing: Style.space(6)

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: root.resolving ? "󰔟" : "󰗃"
              color: root.resolving ? root.ytRed : Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.35)
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.space(28)
            }

            PlainText {
              anchors.horizontalCenter: parent.horizontalCenter
              text: root.resolving
                ? strings.t("panel.videoPlaceholderLoading")
                : strings.t("panel.videoPlaceholderIdle")
              color: root.dimFg
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.bodySmall
            }
          }

          // Subtle pause badge when paused or hovering over live video.
          Rectangle {
            visible: root.hasMedia && !root.resolving && (!root.isPlaying || videoMouse.containsMouse)
            anchors.centerIn: parent
            width: Style.space(44)
            height: Style.space(44)
            radius: width / 2
            color: Qt.rgba(0, 0, 0, 0.58)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.25)

            PlainText {
              anchors.centerIn: parent
              text: root.isPlaying ? "󰏤" : "󰐊"
              color: "#ffffff"
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.space(20)
            }
          }

          MouseArea {
            id: videoMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: root.hasMedia && !root.resolving
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: if (root.hostWidget) root.hostWidget.togglePlayPause()
          }
        }

        PlainText {
          visible: root.errorMessage !== ""
          width: parent.width
          text: root.errorMessage
          color: root.ytRed
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.bodySmall
          wrapMode: Text.WordWrap
        }

        // Playback controls (seek, transport, volume).
        Column {
          visible: root.hasMedia
          width: parent.width
          spacing: Style.space(8)

          // Seek slider + timestamps.
          Column {
            width: parent.width
            spacing: Style.space(2)

            PanelSlider {
              id: seekSlider
              width: parent.width
              bar: root.bar
              minimum: 0
              maximum: Math.max(1, root.durationSec)
              value: root.positionSec
              step: 5
              onReleased: function(v) {
                if (root.hostWidget) root.hostWidget.seekTo(v)
              }
            }

            Item {
              width: parent.width
              implicitHeight: posLabel.implicitHeight
              height: implicitHeight

              PlainText {
                id: posLabel
                anchors.left: parent.left
                text: Model.formatTime(seekSlider.dragging ? seekSlider.liveValue : root.positionSec)
                color: root.dimFg
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.caption
              }

              PlainText {
                anchors.right: parent.right
                text: Model.formatTime(root.durationSec)
                color: root.dimFg
                font.family: root.bar ? root.bar.fontFamily : Style.font.family
                font.pixelSize: Style.font.caption
              }
            }
          }

          // Transport row.
          Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: Style.space(8)

            Button {
              text: strings.t("panel.seekBack")
              bordered: true
              foreground: root.fg
              onClicked: if (root.hostWidget) root.hostWidget.seekBy(-10)
            }

            Button {
              text: root.isPlaying ? strings.t("panel.pause") : strings.t("panel.resume")
              bordered: true
              selected: root.isPlaying
              foreground: root.fg
              onClicked: if (root.hostWidget) root.hostWidget.togglePlayPause()
            }

            Button {
              text: strings.t("panel.seekForward")
              bordered: true
              foreground: root.fg
              onClicked: if (root.hostWidget) root.hostWidget.seekBy(10)
            }

            Button {
              text: strings.t("panel.stop")
              bordered: true
              foreground: root.ytRed
              onClicked: if (root.hostWidget) root.hostWidget.stopPlayback()
            }
          }

          // Volume row.
          Row {
            width: parent.width
            spacing: Style.space(8)

            Button {
              id: muteBtn
              text: root.muted ? strings.t("panel.unmute") : strings.t("panel.mute")
              bordered: true
              foreground: root.fg
              verticalPadding: Style.space(2)
              horizontalPadding: Style.space(6)
              fontSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
              onClicked: if (root.hostWidget) root.hostWidget.toggleMute()
            }

            PanelSlider {
              id: volSlider
              width: parent.width - muteBtn.implicitWidth - volValueText.width - Style.space(16)
              bar: root.bar
              minimum: 0
              maximum: 100
              step: 5
              integer: true
              value: root.volumePercent
              anchors.verticalCenter: parent.verticalCenter
              onReleased: function(v) {
                if (root.hostWidget) root.hostWidget.setVolume(v)
              }
              onRightClicked: if (root.hostWidget) root.hostWidget.toggleMute()
            }

            PlainText {
              id: volValueText
              width: Style.space(38)
              horizontalAlignment: Text.AlignRight
              anchors.verticalCenter: parent.verticalCenter
              text: root.muted
                ? strings.t("panel.mute")
                : strings.t("panel.volumeValue").arg(Math.round(volSlider.dragging ? volSlider.liveValue : root.volumePercent))
              color: root.dimFg
              font.family: root.bar ? root.bar.fontFamily : Style.font.family
              font.pixelSize: Style.font.caption
            }
          }
        }

        PanelSeparator { foreground: root.fg }

        PlainText {
          width: parent.width
          horizontalAlignment: Text.AlignRight
          text: strings.t("panel.hintControls")
          color: Qt.rgba(root.fg.r, root.fg.g, root.fg.b, 0.45)
          font.family: root.bar ? root.bar.fontFamily : Style.font.family
          font.pixelSize: Style.font.caption
        }
      }
    }
  }
}
