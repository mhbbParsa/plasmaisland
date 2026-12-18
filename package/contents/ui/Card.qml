import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

// The black card that springs out below the pill. It shows one of three views:
// "player" (now playing), "weather" (details) or "calendar" (month + world clocks).
// The window follows the current view's size; only the black shape inside animates.
Item {
    id: card

    required property var app      // the PlasmoidItem (player, weather, now, worldClocks, ...)
    property string mode: "player"
    property bool shown: false     // true while the dialog is open
    signal closeRequested()
    signal configureRequested()
    Translator { id: t; language: card.app.language }

    readonly property real u: app.uiScale
    readonly property int topGap: app.glassBackground ? 0 : Math.round(6 * u)
    readonly property real navHeight: app.compactPlayer ? 0 : Math.round(17 * u + 2)

    readonly property Item current: mode === "weather" ? weatherView
                                  : mode === "calendar" ? calendarView : playerView

    width: app.compactPlayer ? Math.round(300 * u) : current.implicitWidth
    height: app.compactPlayer ? Math.round(72 * u) : topGap + current.implicitHeight + navHeight

    function popIn() {
        if (app.player) {
            app.player.updatePosition();
        }
        popAnim.restart();
    }

    Rectangle {
        id: shape
        y: card.topGap
        width: parent.width
        height: parent.height - card.topGap
        radius: 24 * card.u
        color: card.app.glassBackground ? card.app.glassColor : "black"
        border.width: card.app.glassBackground ? 0 : 1
        border.color: card.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)
        transformOrigin: Item.Top

        ParallelAnimation {
            id: popAnim
            NumberAnimation { target: shape; property: "scale"; from: 0.55; to: 1; duration: 520; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            NumberAnimation { target: shape; property: "opacity"; from: 0; to: 1; duration: 160 }
        }

        PlayerView {
            id: playerView
            anchors.fill: parent
            anchors.bottomMargin: card.navHeight
            visible: card.mode === "player" && !card.app.compactPlayer
            active: card.shown && visible
            player: card.app.player
            language: card.app.language
            u: card.u
            onRaiseRequested: card.closeRequested()
            players: card.app.players
            currentPlayerId: card.app.currentPlayerId
            currentLyric: card.app.currentLyric
            keepOpen: card.app.keepPlayerOpen
            compactMode: card.app.compactPlayer
            onSelectPlayer: id => card.app.selectPlayer(id)
            onKeepOpenRequested: card.app.toggleKeepPlayerOpen()
            onCompactRequested: card.app.switchToCompactPlayer()
        }

        WeatherView {
            id: weatherView
            anchors.fill: parent
            anchors.bottomMargin: card.navHeight
            visible: card.mode === "weather" && !card.app.compactPlayer
            weather: card.app.weather
            language: card.app.language
            locale: card.app.uiLocale
            twelveHour: card.app.twelveHour
            u: card.u
        }

        CalendarView {
            id: calendarView
            anchors.fill: parent
            anchors.bottomMargin: card.navHeight
            visible: card.mode === "calendar" && !card.app.compactPlayer
            active: card.shown && visible
            now: card.app.now
            zones: card.app.worldClocks
            language: card.app.language
            locale: card.app.uiLocale
            timeFormat: card.app.shortTimeFormat
            u: card.u
            onConfigureRequested: card.configureRequested()
        }

        Item {
            id: pageButton
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 1 * card.u
            visible: !card.app.compactPlayer
            width: 54 * card.u
            height: 16 * card.u

            Row {
                anchors.centerIn: parent
                spacing: 0
                Repeater {
                    model: ["weather", "player", "calendar"]
                    delegate: Item {
                        required property int index
                        required property string modelData
                        width: 16 * card.u
                        height: 16 * card.u
                        Accessible.name: t.tr("Show %1 page", index === 0 ? t.tr("Music")
                            : index === 1 ? t.tr("Weather") : t.tr("Calendar"))
                        Accessible.role: Accessible.Button
                        Rectangle {
                            anchors.centerIn: parent
                            width: card.mode === modelData ? 7 * card.u : 5 * card.u
                            height: width
                            radius: width / 2
                            color: card.mode === modelData ? "white" : "#77777f"
                            opacity: card.mode === modelData ? 1 : 0.65
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                card.app.cardMode = modelData;
                                card.app.cardOpen = true;
                            }
                        }
                    }
                }
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 9 * card.u
            spacing: 9 * card.u
            visible: card.app.compactPlayer
            Item {
                Layout.preferredWidth: 48 * card.u
                Layout.preferredHeight: 48 * card.u
                Rectangle {
                    anchors.fill: parent
                    radius: 11 * card.u
                    color: "#29292e"
                    Kirigami.ShadowedImage {
                        id: albumArt
                        anchors.fill: parent
                        source: card.app.player ? card.app.player.artUrl : ""
                        fillMode: Image.PreserveAspectCrop
                        radius: 11 * card.u
                        asynchronous: true
                        visible: status === Image.Ready
                    }
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 23 * card.u
                        height: width
                        source: card.app.player ? (card.app.player.iconName || "media-album-cover") : "media-album-cover"
                        isMask: true
                        color: "#aaaaaa"
                        visible: albumArt.status !== Image.Ready
                    }
                }
            }
            Column {
                Layout.fillWidth: true
                spacing: 3 * card.u
                Text { width: parent.width; text: card.app.player ? card.app.player.track : "Nothing playing"; color: "white"; elide: Text.ElideRight; font.pixelSize: 12 * card.u; font.bold: true }
                Text { width: parent.width; text: card.app.player ? (card.app.player.artist || card.app.player.identity || "") : ""; color: "#aaaaaa"; elide: Text.ElideRight; font.pixelSize: 10 * card.u }
            }
            Repeater {
                model: [
                    { icon: card.app.player && card.app.player.playbackStatus === Mpris.PlaybackStatus.Playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic", action: "play" },
                    { icon: "view-fullscreen-symbolic", action: "restore" },
                    { icon: "window-close-symbolic", action: "close" }
                ]
                delegate: Rectangle {
                    required property var modelData
                    Accessible.name: modelData.action === "play" ? "Play or pause" : modelData.action === "restore" ? "Expand player" : "Hide player"
                    Accessible.role: Accessible.Button
                    Layout.preferredWidth: 30 * card.u
                    Layout.preferredHeight: 30 * card.u
                    radius: width / 2
                    color: card.app.glassBackground
                        ? (actionMouse.containsMouse ? Qt.lighter(card.app.glassControlColor, 1.25) : card.app.glassControlColor)
                        : (actionMouse.containsMouse ? "#45454b" : "#29292e")
                    border.width: 1
                    border.color: card.app.glassBackground ? Qt.rgba(1, 1, 1, 0.2) : "#3d3d43"
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 15 * card.u
                        height: width
                        source: modelData.icon
                        isMask: true
                        color: "white"
                    }
                    MouseArea {
                        id: actionMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.action === "play") {
                                if (card.app.player) card.app.player.PlayPause();
                            } else if (modelData.action === "restore") {
                                card.app.expandPlayer();
                            } else {
                                card.app.hidePlayer();
                            }
                        }
                    }
                }
            }
        }

    }
}
