import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris
import org.kde.taskmanager as TaskManager

// Now playing: art, title/artist, a seekable progress bar and transport controls.
// Scroll over it to change the player's volume (Plasma shows its volume OSD).
Item {
    id: view

    property var player: null      // an MPRIS PlayerContainer, or null
    property real u: 1             // size multiplier
    property string language: ""  // "" = system
    property var players: []
    property string currentPlayerId: ""
    property string currentLyric: ""
    property bool keepOpen: false
    property bool compactMode: false
    onCurrentLyricChanged: {
        lyricViewport.scrollX = 0;
        lyricScroll.restart();
    }
    signal raiseRequested()
    signal selectPlayer(string id)
    signal keepOpenRequested()
    signal compactRequested()

    Translator { id: t; language: view.language }

    readonly property bool hasTrack: !!player && (player.track || "") !== ""
    readonly property bool playing: !!player && player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool canSeek: !!player && player.canSeek && player.length > 0
    readonly property bool canControl: !!player && player.canControl

    implicitWidth: Math.round(360 * u)
    implicitHeight: hasTrack
        ? Math.max(Math.round(202 * u), playerContent.implicitHeight + 52 * u)
        : Math.round(152 * u)

    // MPRIS Raise() often only marks the task as demanding attention. Plasma's task model
    // can activate the matching window directly, including on Wayland.
    TaskManager.TasksModel {
        id: tasksModel
        groupMode: TaskManager.TasksModel.GroupDisabled
        // Search every window, including minimized windows on other virtual desktops.
        filterByVirtualDesktop: false
        filterByCurrentVirtualDesktop: false
        filterByScreen: false
        filterByActivity: false
        filterMinimized: false
        filterHidden: false
    }
    Repeater {
        id: taskItems
        model: tasksModel
        delegate: Item {
            required property int index
            readonly property string appId: model.AppId || ""
            readonly property string appName: model.AppName || ""
            readonly property int appPid: model.AppPid || 0
            readonly property string launcherUrl: model.LauncherUrlWithoutIcon || ""
            visible: false
            width: 0
            height: 0
        }
    }

    function formatTime(us) {
        if (!us || us < 0) {
            return "0:00";
        }
        const s = Math.floor(us / 1e6);
        const m = Math.floor(s / 60);
        const h = Math.floor(m / 60);
        const ss = String(s % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m % 60).padStart(2, "0") + ":" + ss : m + ":" + ss;
    }

    function focusPlayer() {
        const activePlayer = view.player;
        if (!activePlayer) {
            view.raiseRequested();
            return;
        }
        view.raiseRequested();
        // Close the applet popup first so its deactivation cannot steal focus back after
        // Plasma activates the matching task.
        Qt.callLater(() => {
            const entry = (activePlayer.desktopEntry || "").toLowerCase().replace(/\.desktop$/, "");
            const identity = (activePlayer.identity || "").toLowerCase();
            const playerPid = Number(activePlayer.instancePid || activePlayer.kdePid || 0);
            for (let i = 0; i < taskItems.count; i++) {
                const task = taskItems.itemAt(i);
                const appId = task.appId.toLowerCase().replace(/\.desktop$/, "");
                const appName = task.appName.toLowerCase();
                const launcher = task.launcherUrl.toLowerCase();
                const identityMatches = identity && appName
                    && (appName === identity || appName.includes(identity) || identity.includes(appName));
                if ((playerPid && task.appPid === playerPid)
                        || (entry && (appId === entry || launcher.includes(entry)))
                        || identityMatches) {
                    tasksModel.requestActivate(tasksModel.index(i, 0));
                    return;
                }
            }
            // No matching Plasma window was found; ask the MPRIS player as a fallback.
            activePlayer.Raise();
        });
    }

    WheelHandler {
        enabled: !!view.player && view.player.canControl
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: event => {
            const steps = event.angleDelta.y / 120;
            if (steps !== 0) {
                view.player.changeVolume(steps * 0.05, true);
            }
        }
    }

    // --- Nothing playing ---------------------------------------------------
    ColumnLayout {
        anchors.centerIn: parent
        visible: !view.hasTrack
        spacing: 8 * view.u
        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 28 * view.u
            implicitHeight: 28 * view.u
            source: "media-playback-stopped-symbolic"
            isMask: true
            color: "#8a8a8a"
        }
        Text {
            Layout.alignment: Qt.AlignHCenter
            text: t.tr("Nothing playing")
            color: "#8a8a8a"
            font.pixelSize: Math.round(14 * view.u)
            font.weight: Font.Medium
        }
    }

    // --- Now playing -------------------------------------------------------
    ColumnLayout {
        id: playerContent
        anchors.fill: parent
        anchors.margins: 14 * view.u
        spacing: 6 * view.u
        visible: view.hasTrack

        RowLayout {
            Layout.fillWidth: true
            spacing: 12 * view.u

            Item {
                implicitWidth: 56 * view.u
                implicitHeight: 56 * view.u

                Rectangle {
                    anchors.fill: parent
                    radius: 12 * view.u
                    color: "#26262c"
                    visible: art.status !== Image.Ready
                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 26 * view.u
                        height: 26 * view.u
                        source: "media-album-cover"
                        isMask: true
                        color: "#9a9a9a"
                    }
                }
                Kirigami.ShadowedImage {
                    id: art
                    anchors.fill: parent
                    radius: 12 * view.u
                    source: view.player ? view.player.artUrl : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: Math.round(112 * view.u)
                    sourceSize.height: Math.round(112 * view.u)
                    asynchronous: true
                    visible: status === Image.Ready
                }
                TapHandler {
                    enabled: !!view.player
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onTapped: view.focusPlayer()
                }
            }

            ColumnLayout {
                id: trackInfo
                Layout.fillWidth: true
                Layout.rightMargin: view.compactMode ? 0 : 68 * view.u
                spacing: 2 * view.u
                Text {
                    Layout.fillWidth: true
                    text: view.player ? view.player.track : ""
                    color: "white"
                    font.pixelSize: Math.round(15 * view.u)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    Layout.fillWidth: true
                    text: view.player ? (view.player.artist || view.player.identity || "") : ""
                    color: "#9a9a9a"
                    font.pixelSize: Math.round(13 * view.u)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
                TapHandler {
                    enabled: !!view.player
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onTapped: view.focusPlayer()
                }
            }
        }

        Flow {
            Layout.fillWidth: true
            Layout.preferredHeight: visible ? 24 * view.u : 0
            spacing: 5 * view.u
            visible: view.players.length > 1
            Repeater {
                model: view.players
                delegate: Rectangle {
                    required property var modelData
                    width: Math.min(150 * view.u, label.implicitWidth + 14 * view.u)
                    height: 22 * view.u
                    radius: height / 2
                    color: modelData.id === view.currentPlayerId ? "#245fa8" : "#34343a"
                    Text {
                        id: label
                        anchors.centerIn: parent
                        text: modelData.name
                        color: "white"
                        font.pixelSize: 10 * view.u
                        elide: Text.ElideRight
                    }
                    MouseArea { anchors.fill: parent; onClicked: view.selectPlayer(modelData.id) }
                }
            }
        }

        // Progress: elapsed, bar (click or drag to seek), total.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8 * view.u
            visible: !!view.player && view.player.length > 0

            // While dragging, show where the drop will land instead of the live position.
            readonly property real fraction: seekArea.pressed
                ? seekArea.dragFraction
                : (view.player && view.player.length > 0
                   ? Math.min(1, Math.max(0, view.player.position / view.player.length)) : 0)

            Text {
                text: view.formatTime(parent.fraction * (view.player ? view.player.length : 0))
                color: "#8a8a8a"
                font.pixelSize: Math.max(8, Math.round(10 * view.u))
                font.features: { "tnum": 1 }
            }
            Item {
                id: track
                Layout.fillWidth: true
                implicitHeight: 14 * view.u   // taller than the bar, so it's easy to hit

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 12 * view.u
                    height: (seekArea.containsMouse || seekArea.pressed ? 6 : 4) * view.u
                    radius: height / 2
                    color: "#333338"
                    Behavior on height { NumberAnimation { duration: 120 } }

                    Rectangle {
                        height: parent.height
                        radius: parent.radius
                        color: "white"
                        width: parent.width * track.parent.fraction
                    }
                }

                MouseArea {
                    id: seekArea
                    anchors.fill: parent
                    enabled: view.canSeek
                    hoverEnabled: true
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    property real dragFraction: 0
                    function fractionAt(x) {
                        return Math.min(1, Math.max(0, x / width));
                    }
                    onPressed: mouse => dragFraction = fractionAt(mouse.x)
                    onPositionChanged: mouse => {
                        if (pressed) {
                            dragFraction = fractionAt(mouse.x);
                        }
                    }
                    onReleased: mouse => {
                        dragFraction = fractionAt(mouse.x);
                        view.player.position = Math.round(dragFraction * view.player.length);
                    }
                }
            }
            Text {
                text: view.formatTime(view.player ? view.player.length : 0)
                color: "#8a8a8a"
                font.pixelSize: Math.max(8, Math.round(10 * view.u))
                font.features: { "tnum": 1 }
            }
        }

        Item {
            id: lyricViewport
            Layout.fillWidth: true
            Layout.preferredHeight: lyricText.implicitHeight
            visible: view.currentLyric !== ""
            clip: true
            property real scrollX: 0
            onWidthChanged: lyricScroll.restart()

            Text {
                id: lyricText
                x: implicitWidth <= lyricViewport.width
                    ? Math.max(0, (lyricViewport.width - implicitWidth) / 2) : lyricViewport.scrollX
                anchors.verticalCenter: parent.verticalCenter
                width: implicitWidth
                text: view.currentLyric
                color: "#d5bb68"
                font.pixelSize: Math.round(13 * view.u)
                font.weight: Font.Medium
                wrapMode: Text.NoWrap
                elide: Text.ElideNone
            }

            SequentialAnimation {
                id: lyricScroll
                running: lyricViewport.visible && lyricText.implicitWidth > lyricViewport.width + 2
                loops: Animation.Infinite
                PauseAnimation { duration: 650 }
                NumberAnimation {
                    target: lyricViewport
                    property: "scrollX"
                    to: Math.min(0, lyricViewport.width - lyricText.implicitWidth)
                    duration: Math.max(1000, (lyricText.implicitWidth - lyricViewport.width) * 28)
                    easing.type: Easing.Linear
                }
                PauseAnimation { duration: 650 }
                NumberAnimation {
                    target: lyricViewport
                    property: "scrollX"
                    to: 0
                    duration: Math.max(1000, (lyricText.implicitWidth - lyricViewport.width) * 28)
                    easing.type: Easing.Linear
                }
            }
        }

        // Controls.
        RowLayout {
            Layout.fillWidth: true
            spacing: 12 * view.u

            ControlButton {
                iconName: "media-playlist-shuffle"
                size: Math.round(18 * view.u)
                active: !!view.player && view.player.shuffle === Mpris.ShuffleStatus.On
                visible: !!view.player
                enabled: view.canControl
                onClicked: view.player.shuffle = view.player.shuffle === Mpris.ShuffleStatus.On
                    ? Mpris.ShuffleStatus.Off : Mpris.ShuffleStatus.On
            }
            Item { Layout.fillWidth: true }

            ControlButton {
                iconName: "media-skip-backward-symbolic"
                size: Math.round(22 * view.u)
                enabled: !!view.player && view.player.canGoPrevious
                onClicked: view.player.Previous()
            }
            ControlButton {
                iconName: view.playing ? "media-playback-pause-symbolic" : "media-playback-start-symbolic"
                size: Math.round(28 * view.u)
                enabled: !!view.player && (view.playing ? view.player.canPause : view.player.canPlay)
                onClicked: view.player.PlayPause()
            }
            ControlButton {
                iconName: "media-skip-forward-symbolic"
                size: Math.round(22 * view.u)
                enabled: !!view.player && view.player.canGoNext
                onClicked: view.player.Next()
            }
            Item { Layout.fillWidth: true }
            ControlButton {
                iconName: "media-playlist-repeat"
                size: Math.round(18 * view.u)
                active: !!view.player && [Mpris.LoopStatus.Playlist, Mpris.LoopStatus.Track].indexOf(view.player.loopStatus) >= 0
                visible: !!view.player
                enabled: view.canControl
                onClicked: {
                    if (view.player.loopStatus === Mpris.LoopStatus.Unknown
                            || view.player.loopStatus === Mpris.LoopStatus.None) {
                        view.player.loopStatus = Mpris.LoopStatus.Playlist;
                    } else if (view.player.loopStatus === Mpris.LoopStatus.Playlist) {
                        view.player.loopStatus = Mpris.LoopStatus.Track;
                    } else {
                        view.player.loopStatus = Mpris.LoopStatus.None;
                    }
                }
            }
        }
    }

    Row {
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: 7 * view.u + 9
        anchors.rightMargin: 7 * view.u + 7
        z: 5
        spacing: 4 * view.u
        visible: view.hasTrack && !view.compactMode
        ControlButton {
            iconName: "pin"
            size: Math.round(18 * view.u)
            buttonBackground: true
            iconOffsetX: -1
            active: view.keepOpen
            accessibleName: t.tr("Keep the expanded player open")
            onClicked: view.keepOpenRequested()
        }
        ControlButton {
            iconName: "window-minimize-pip"
            size: Math.round(18 * view.u)
            buttonBackground: true
            iconOffsetX: -1
            accessibleName: t.tr("Switch to compact player")
            onClicked: view.compactRequested()
        }
    }

    component ControlButton: Item {
        id: btn
        property string iconName
        property string accessibleName: ""
        property int size: 22
        property bool active: false
        property bool buttonBackground: false
        property real iconOffsetX: 0
        Accessible.name: btn.accessibleName
        Accessible.role: Accessible.Button
        signal clicked()
        implicitWidth: size + Math.round(size * 0.45)
        implicitHeight: size + Math.round(size * 0.45)
        opacity: enabled ? 1 : 0.35

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            visible: btn.buttonBackground
            color: area.containsMouse ? "#414149" : (btn.active ? "#2d3b4e" : "#25252a")
            border.width: 1
            border.color: "#48484f"
        }
        Kirigami.Icon {
            anchors.centerIn: parent
            anchors.horizontalCenterOffset: btn.iconOffsetX
            width: btn.size
            height: btn.size
            source: btn.iconName
            isMask: true
            color: btn.active ? "#7ab8ff" : "white"
            scale: area.pressed ? 0.82 : (area.containsMouse ? 1.08 : 1)
            Behavior on scale { NumberAnimation { duration: 120 } }
        }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
