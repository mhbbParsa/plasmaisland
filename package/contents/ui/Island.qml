import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.mpris as Mpris

// The pill in the panel.
// - Resting: the time, plus a small equalizer while music plays.
// - Hover (or card open): springs wider; weather on the left, date on the right.
// - Click: the time opens the player card, the weather opens weather details,
//   the date opens the calendar with world clocks.
// - New track: briefly widens to show its title, then settles back.
Item {
    id: island

    required property var app   // the PlasmoidItem from main.qml

    Translator { id: t; language: island.app.language }

    // Colours: white on the black pill, or the panel theme's text colour without it.
    readonly property bool bare: app.transparentBackground
    readonly property color mainColor: bare ? Kirigami.Theme.textColor : "white"
    readonly property color sideColor: bare ? Qt.alpha(Kirigami.Theme.textColor, 0.75) : "#c8c8c8"
    readonly property color dimColor: bare ? Qt.alpha(Kirigami.Theme.textColor, 0.6) : "#9a9a9a"

    readonly property bool hovered: hover.containsMouse
    readonly property bool wide: hovered || app.cardOpen
    readonly property bool playing: !!app.player && app.player.playbackStatus === Mpris.PlaybackStatus.Playing
    readonly property bool hasCity: app.weather.hasCity
    readonly property bool inlineNotificationActive: app.notificationToastActive
        && Plasmoid.configuration.notificationPreviewMode === 1
    readonly property bool previewActive: toast || inlineNotificationActive
    readonly property string notificationText: {
        const n = app.currentNotificationToast;
        if (!n) return "";
        const title = n.title || n.app || "";
        const body = String(n.body || "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim();
        return title + (body && body !== title ? " — " + body : "");
    }
    readonly property var notificationAction: app.currentNotificationToast
        && app.currentNotificationToast.actions.length ? app.currentNotificationToast.actions[0] : null

    readonly property real pillHeight: app.pillSize
    readonly property real fontSize: Math.round(pillHeight * 0.46)
    readonly property real pad: Math.round(pillHeight * 0.55)
    readonly property real gap: Math.round(pillHeight * 0.45)

    // Equalizer next to the time while playing (resting state only).
    readonly property bool eqVisible: playing && !wide && !previewActive
    readonly property real eqWidth: Math.round(fontSize * 0.95)
    readonly property real eqGap: Math.round(fontSize * 0.5)

    // Both sides reserve the wider of the two, so the time stays dead centre.
    readonly property real sideWidth: Math.max(weatherRow.implicitWidth, dateLabel.implicitWidth)
    readonly property real restWidth: timeLabel.implicitWidth + 2 * pad + (eqVisible ? eqWidth + eqGap : 0)
    readonly property real wideWidth: timeLabel.implicitWidth + 2 * (sideWidth + gap) + 2 * pad
    readonly property real notificationWidth: Math.max(wideWidth,
        Math.min(pillHeight * 14, notificationLabel.implicitWidth + 2 * pad + pillHeight + gap
                 + (notificationActionButton.visible ? notificationActionButton.width + gap * 0.5 : 0)))

    // By default the slot follows the pill: as narrow as the time at rest, growing as the pill
    // springs open. With "reserve space" it is always as wide as the open pill, so neighbouring
    // widgets never move. (Flexible spacers on both sides keep the pill centred either way.)
    readonly property real slotWidth: app.reserveSpace ? wideWidth : Math.ceil(pill.width)
    Layout.minimumWidth: slotWidth
    Layout.preferredWidth: slotWidth
    Layout.maximumWidth: slotWidth
    Layout.fillHeight: true
    implicitHeight: pillHeight

    // --- New-track toast ----------------------------------------------------
    property bool toast: false
    property string lastTrackKey: ""
    property bool toastArmed: false   // not in the first seconds after login/load
    property bool previewOpenedCard: false

    function trackKey() {
        const p = app.player;
        return p && p.track ? p.track + "\u0001" + (p.artist || "") : "";
    }
    function maybeToast() {
        const key = trackKey();
        if (key === "" || key === lastTrackKey) {
            return;
        }
        lastTrackKey = key;
        if (!toastArmed || !Plasmoid.configuration.showTrackToast) {
            return;
        }
        toastTimer.stop();
        expandedPreviewTimer.stop();
        toast = false;
        if (Plasmoid.configuration.trackPreviewMode === 1) {
            previewOpenedCard = !app.cardOpen;
            app.openCard("player");
            expandedPreviewTimer.restart();
            return;
        }
        if (previewOpenedCard) {
            app.cardOpen = false;
            previewOpenedCard = false;
        }
        if (wide) return;
        toast = true;
        toastTimer.restart();
    }
    Timer {
        interval: 3000
        running: true
        onTriggered: {
            island.lastTrackKey = island.trackKey();
            island.toastArmed = true;
        }
    }
    Timer {
        id: toastTimer
        interval: Plasmoid.configuration.trackPreviewDuration * 1000
        onTriggered: island.toast = false
    }
    Timer {
        id: expandedPreviewTimer
        interval: Plasmoid.configuration.trackPreviewDuration * 1000
        onTriggered: {
            if (island.previewOpenedCard) island.app.cardOpen = false;
            island.previewOpenedCard = false;
        }
    }
    Connections {
        target: island.app.player
        ignoreUnknownSignals: true
        function onTrackChanged() { island.maybeToast() }
    }
    onWideChanged: if (wide) toast = false

    // --- Click routing --------------------------------------------------------
    // Clicking the pill while the card is open first takes focus away from the card, which
    // closes it. Remember what closed and when, so that click doesn't reopen the same view.
    property double cardClosedAt: 0
    property string closedMode: ""

    function zoneAt(x) {
        if (!wide) {
            return "player";
        }
        if (x < timeLabel.x - gap / 2) {
            return "weather";
        }
        if (x > timeLabel.x + timeLabel.width + gap / 2) {
            return "calendar";
        }
        return "player";
    }
    function configure() {
        app.hidePlayer();
        Plasmoid.internalAction("configure").trigger();
    }
    function handleClick(x) {
        expandedPreviewTimer.stop();
        if (app.notificationToastActive) {
            app.activateNotificationToast();
            return;
        }
        if (app.compactPlayer) {
            app.expandPlayer();
            return;
        }
        if (app.keepPlayerOpen) {
            app.hidePlayer();
            return;
        }
        const zone = zoneAt(x);
        if (zone === "weather" && !hasCity) {
            configure();
            return;
        }
        if (app.cardOpen) {
            if (app.cardMode === zone) {
                app.cardOpen = false;
            } else {
                app.cardMode = zone;
            }
            return;
        }
        if (Date.now() - cardClosedAt < 300 && closedMode === zone) {
            return;
        }
        app.openCard(zone);
    }

    Rectangle {
        id: pill
        anchors.centerIn: parent
        height: island.pillHeight
        width: island.wide ? Math.max(island.wideWidth, island.inlineNotificationActive ? island.notificationWidth : 0)
            : island.inlineNotificationActive ? island.notificationWidth
            : island.toast ? island.wideWidth : island.restWidth
        radius: height / 2
        color: island.bare ? "transparent"
            : island.app.glassBackground ? island.app.glassColor : "black"
        border.width: island.bare ? 0 : 1
        border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)
        clip: true
        opacity: island.notificationPopup.visible ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

        Behavior on width {
            SpringAnimation { spring: 3.5; damping: 0.32; epsilon: 0.3 }
        }

        Text {
            id: timeLabel
            anchors.centerIn: parent
            // Make room for the equalizer on the right while resting.
            anchors.horizontalCenterOffset: island.eqVisible ? -(island.eqWidth + island.eqGap) / 2 : 0
            Behavior on anchors.horizontalCenterOffset { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            text: island.app.timeText
            color: island.mainColor
            font.pixelSize: island.fontSize
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }   // tabular digits: the pill doesn't wobble each second
            opacity: island.previewActive ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        Equalizer {
            anchors.left: timeLabel.right
            anchors.leftMargin: island.eqGap
            anchors.verticalCenter: parent.verticalCenter
            width: island.eqWidth
            height: Math.round(island.fontSize * 0.85)
            running: island.eqVisible
            color: island.sideColor
            opacity: island.eqVisible ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 180 } }
        }

        Row {
            id: weatherRow
            x: (timeLabel.x - width) / 2   // centred between the pill edge and the time
            anchors.verticalCenter: parent.verticalCenter
            spacing: Math.round(island.fontSize * 0.35)
            opacity: island.wide && !island.previewActive ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.round(island.fontSize * 1.35)
                height: width
                source: island.app.weather.iconName
                visible: island.app.weather.available
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: island.hasCity ? island.app.weather.text : t.tr("Set city")
                color: island.sideColor
                font.pixelSize: island.fontSize
                font.weight: Font.Medium
            }
        }

        Text {
            id: dateLabel
            anchors.right: parent.right
            anchors.rightMargin: island.pad
            anchors.verticalCenter: parent.verticalCenter
            text: island.app.dateText
            color: island.sideColor
            font.pixelSize: island.fontSize
            font.weight: Font.Medium
            opacity: island.wide && !island.previewActive ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 220 } }
        }

        // New-track toast: small art + "Title — Artist".
        Row {
            anchors.centerIn: parent
            z: 2
            spacing: Math.round(island.fontSize * 0.5)
            opacity: island.toast && !island.app.notificationToastActive ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 220 } }

            Kirigami.ShadowedImage {
                id: toastArt
                anchors.verticalCenter: parent.verticalCenter
                width: island.pillHeight - 8
                height: width
                radius: Math.round(width * 0.25)
                source: island.app.player ? island.app.player.artUrl : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: width * 2
                sourceSize.height: height * 2
                asynchronous: true
                visible: status === Image.Ready
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth,
                                island.wideWidth - 2 * island.pad - (toastArt.visible ? toastArt.width + parent.spacing : 0))
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: {
                    const p = island.app.player;
                    if (!p) {
                        return "";
                    }
                    const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;");
                    return p.artist ? esc(p.track) + " <font color='" + island.dimColor + "'>— " + esc(p.artist) + "</font>" : esc(p.track);
                }
                color: island.mainColor
                font.pixelSize: island.fontSize
                font.weight: Font.DemiBold
            }
        }

        // A new desktop notification briefly expands the pill; clicking it invokes the app's
        // default action when one is available.
        Row {
            anchors.centerIn: parent
            z: 2
            spacing: island.gap * 0.6
            opacity: island.inlineNotificationActive ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 180 } }

            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: island.pillHeight - 8
                height: width
                source: island.app.currentNotificationToast ? island.app.currentNotificationToast.icon : "preferences-desktop-notification"
                color: island.app.currentNotificationToast && island.app.currentNotificationToast.accent
                    ? island.app.currentNotificationToast.accent : island.mainColor
            }
            Text {
                id: notificationLabel
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, island.notificationWidth - 2 * island.pad
                                - (island.pillHeight - 8) - parent.spacing
                                - (notificationActionButton.visible ? notificationActionButton.width + parent.spacing * 0.5 : 0)))
                text: island.notificationText
                color: island.mainColor
                font.pixelSize: island.fontSize
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            Rectangle {
                id: notificationActionButton
                anchors.verticalCenter: parent.verticalCenter
                visible: !!island.notificationAction
                width: visible ? Math.min(100 * island.app.uiScale, notificationActionText.implicitWidth + 16 * island.app.uiScale) : 0
                height: Math.max(20, Math.round(island.pillHeight * 0.68))
                radius: height / 2
                color: island.app.glassBackground
                    ? (actionMouse.containsMouse ? Qt.lighter(island.app.glassControlColor, 1.25) : island.app.glassControlColor)
                    : (actionMouse.containsMouse ? "#45454b" : "#29292e")
                Text {
                    id: notificationActionText
                    anchors.centerIn: parent
                    text: island.notificationAction ? island.notificationAction.label : ""
                    color: "white"
                    font.pixelSize: Math.max(9, island.fontSize * 0.72)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: actionMouse
                    anchors.fill: parent
                    z: 5
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: island.app.activateNotificationAction(island.notificationAction.name)
                }
            }
        }

        // Ctrl+scroll resizes the pill (saved to the widget settings).
        WheelHandler {
            acceptedModifiers: Qt.ControlModifier
            onWheel: event => {
                const step = event.angleDelta.y > 0 ? 2 : -2;
                Plasmoid.configuration.size = Math.max(16, Math.min(72, island.app.pillSize + step));
            }
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.MiddleButton) {
                    const player = island.app.player;
                    if (player && player.canControl) {
                        player.PlayPause();
                    }
                    return;
                }
                island.handleClick(mouse.x);
            }
        }
    }

    PlasmaCore.Dialog {
        id: card
        visualParent: pill
        location: Plasmoid.location
        type: PlasmaCore.Dialog.AppletPopup
        backgroundHints: PlasmaCore.Dialog.NoBackground
        flags: Qt.WindowStaysOnTopHint | Qt.WindowDoesNotAcceptFocus
        hideOnWindowDeactivate: !island.app.keepPlayerOpen
        visible: island.app.cardOpen || island.app.keepPlayerOpen

        onVisibleChanged: {
            if (!visible) {
                if (island.app.cardOpen) {
                    // Closed by losing focus (a click elsewhere, or on the pill).
                    island.cardClosedAt = Date.now();
                    island.closedMode = island.app.cardMode;
                }
                island.app.cardOpen = false;
                island.app.keepPlayerOpen = false;
                island.app.compactPlayer = false;
            } else {
                cardContent.popIn();
            }
        }

        mainItem: Card {
            id: cardContent
            app: island.app
            mode: island.app.cardMode
            shown: card.visible && !island.notificationPopup.visible
            enabled: !island.notificationPopup.visible
            opacity: island.notificationPopup.visible ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            onCloseRequested: island.app.hidePlayer()
            onConfigureRequested: island.configure()
        }
    }

    PlasmaCore.Dialog {
        id: notificationPopup
        visualParent: pill
        location: Plasmoid.location
        type: PlasmaCore.Dialog.Notification
        backgroundHints: PlasmaCore.Dialog.NoBackground
        flags: Qt.WindowDoesNotAcceptFocus
        hideOnWindowDeactivate: false
        visible: island.app.notificationToastActive
            && Plasmoid.configuration.notificationPreviewMode === 0
        mainItem: Rectangle {
            id: notificationSurface
            width: Math.round(340 * island.app.uiScale)
            height: Math.round((island.app.currentNotificationToast
                && island.app.currentNotificationToast.actions.length ? 110 : 76) * island.app.uiScale)
            radius: Math.round(24 * island.app.uiScale)
            opacity: notificationPopup.visible ? 1 : 0
            scale: notificationPopup.visible ? 1 : 0.88
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            color: island.app.glassBackground ? island.app.glassColor : "black"
            border.width: 1
            border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)

            Row {
                id: notificationContent
                anchors.fill: parent
                anchors.margins: 12 * island.app.uiScale
                anchors.bottomMargin: island.app.currentNotificationToast
                    && island.app.currentNotificationToast.actions.length ? 38 * island.app.uiScale : 12 * island.app.uiScale
                spacing: 10 * island.app.uiScale
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36 * island.app.uiScale
                    height: width
                    source: island.app.currentNotificationToast
                        ? island.app.currentNotificationToast.icon : "preferences-desktop-notification"
                    color: island.app.currentNotificationToast && island.app.currentNotificationToast.accent
                        ? island.app.currentNotificationToast.accent : "white"
                }
                Column {
                    width: parent.width - 48 * island.app.uiScale
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3 * island.app.uiScale
                    Text {
                        width: parent.width
                        text: island.app.currentNotificationToast
                            ? (island.app.currentNotificationToast.title || island.app.currentNotificationToast.app || "") : ""
                        color: "white"
                        font.pixelSize: 13 * island.app.uiScale
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: island.app.currentNotificationToast
                            ? String(island.app.currentNotificationToast.body || "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim() : ""
                        color: "#c8c8c8"
                        font.pixelSize: 11 * island.app.uiScale
                        elide: Text.ElideRight
                        maximumLineCount: 2
                    }
                }
            }
            MouseArea {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.right: parent.right
                height: island.app.currentNotificationToast
                    && island.app.currentNotificationToast.actions.length
                    ? parent.height - 38 * island.app.uiScale : parent.height
                z: 1
                onClicked: island.app.activateNotificationToast()
            }
            Row {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                z: 2
                anchors.rightMargin: 12 * island.app.uiScale
                anchors.bottomMargin: 8 * island.app.uiScale
                spacing: 6 * island.app.uiScale
                visible: island.app.currentNotificationToast
                    && island.app.currentNotificationToast.actions.length > 0
                Repeater {
                    model: island.app.currentNotificationToast ? island.app.currentNotificationToast.actions : []
                    delegate: Rectangle {
                        required property var modelData
                        width: Math.min(130 * island.app.uiScale, actionLabel.implicitWidth + 20 * island.app.uiScale)
                        height: 26 * island.app.uiScale
                        radius: height / 2
                        color: island.app.glassBackground
                            ? (actionArea.containsMouse ? Qt.lighter(island.app.glassControlColor, 1.25) : island.app.glassControlColor)
                            : (actionArea.containsMouse ? "#45454b" : "#29292e")
                        border.width: 1
                        border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.2) : "#424248"
                        Text {
                            id: actionLabel
                            anchors.centerIn: parent
                            width: parent.width - 12 * island.app.uiScale
                            text: modelData.label
                            color: "white"
                            font.pixelSize: 11 * island.app.uiScale
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: actionArea
                            anchors.fill: parent
                            z: 2
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: island.app.activateNotificationAction(modelData.name)
                        }
                    }
                }
            }
        }
    }
}
