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
    readonly property bool inlineSystemOsdActive: app.systemOsdPreviewActive
        && Plasmoid.configuration.captureSystemOsd
        && Plasmoid.configuration.systemOsdDisplayMode === 0 && !app.notificationToastActive
    readonly property bool islandSystemOsdActive: app.systemOsdPreviewActive
        && Plasmoid.configuration.captureSystemOsd
        && Plasmoid.configuration.systemOsdDisplayMode === 1 && !app.notificationToastActive
    readonly property string systemOsdLabelText: {
        const osd = app.systemOsdPreview;
        if (!osd) return "";
        const labels = {
            volume: t.tr("Volume"),
            brightness: t.tr("Brightness"),
            microphone: t.tr("Microphone"),
            keyboard: t.tr("Keyboard backlight")
        };
        if (!osd.progress) return osd.text || labels[osd.kind] || "";
        const percent = Math.round(100 * osd.value / Math.max(1, osd.maximum));
        return (labels[osd.kind] || "") + " " + percent + "%" + (osd.text ? " · " + osd.text : "");
    }
    readonly property real systemOsdWidth: Math.max(restWidth,
        Math.min(pillHeight * 14, systemOsdLabel.implicitWidth + 2 * pad + pillHeight + gap
            + (app.systemOsdPreview && app.systemOsdPreview.progress ? 54 * app.uiScale + gap : 0)))
    readonly property bool previewActive: toast || inlineNotificationActive || inlineSystemOsdActive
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
    // Left / centre / right order of the three items (setting "windowOrder").
    readonly property var orderPresets: [["weather", "time", "date"], ["date", "time", "weather"],
        ["time", "weather", "date"], ["time", "date", "weather"],
        ["weather", "date", "time"], ["date", "weather", "time"]]
    readonly property var slotItems: orderPresets[Math.max(0, Math.min(5, Plasmoid.configuration.windowOrder))]
    function slotOf(item) { return slotItems.indexOf(item); }
    function itemWidth(item) {
        return item === "time" ? timeLabel.implicitWidth
             : item === "weather" ? weatherRow.implicitWidth : dateLabel.implicitWidth;
    }
    // Horizontal centre of a slot, in pill coordinates. The side slots are centred in the space
    // left either side of the middle item, so they follow the pill's springy width.
    function slotCenter(slot) {
        const half = pill.width / 2;
        if (slot === 1) return half;
        const edge = half - centerWidth / 2;
        return slot === 0 ? edge / 2 : pill.width - edge / 2;
    }
    // 0 while idle (clock in the middle), 1 once expanded (items in their slots). Derived from the
    // pill's animated width, so everything moves on one curve and nothing drifts against the pill.
    readonly property real spread: {
        const lo = timeLabel.implicitWidth + 2 * pad;
        return wideWidth > lo ? Math.max(0, Math.min(1, (pill.width - lo) / (wideWidth - lo))) : (wide ? 1 : 0);
    }

    // Both sides reserve the wider of the two, so the middle item stays dead centre.
    readonly property real centerWidth: itemWidth(slotItems[1])
    readonly property real sideWidth: Math.max(itemWidth(slotItems[0]), itemWidth(slotItems[2]))
    readonly property real restWidth: timeLabel.implicitWidth + 2 * pad + (eqVisible ? eqWidth + eqGap : 0)
    readonly property real wideWidth: centerWidth + 2 * (sideWidth + gap) + 2 * pad
    readonly property string trackPreviewText: app.player
        ? (app.player.track || "") + (app.player.artist ? " — " + app.player.artist : "") : ""
    readonly property real trackPreviewWidth: Math.max(wideWidth,
        Math.min(pillHeight * 14, trackPreviewMetrics.width + 2 * pad
            + (toastArt.visible ? toastArt.width + gap * 0.5 : 0)))
    readonly property real notificationWidth: Math.max(wideWidth,
        Math.min(pillHeight * 14, notificationLabel.implicitWidth + 2 * pad + pillHeight + gap
                 + (notificationActionButton.visible ? notificationActionButton.width + gap * 0.5 : 0)))

    TextMetrics {
        id: trackPreviewMetrics
        text: island.trackPreviewText
        font.pixelSize: island.fontSize
        font.weight: Font.DemiBold
    }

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
        if (Plasmoid.configuration.trackPreviewMode === 1
                || Plasmoid.configuration.trackPreviewMode === 2) {
            if (app.cardOpen && app.cardMode === "player") {
                // The player is already showing: keep its size and state as they are.
                if (previewOpenedCard) expandedPreviewTimer.restart();
                return;
            }
            if (!app.cardOpen) app.cardUnfocused = true;
            previewOpenedCard = previewOpenedCard || !app.cardOpen;
            app.cardMode = "player";
            app.compactPlayer = Plasmoid.configuration.trackPreviewMode === 2;
            app.cardOpen = true;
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
            // Never close the card under the pointer; leaving it restarts this timer.
            if (cardContent.interacting) return;
            if (island.previewOpenedCard && !island.app.keepPlayerOpen) {
                island.app.cardOpen = false;
                island.app.compactPlayer = false;
            }
            island.previewOpenedCard = false;
        }
    }
    // The user clicked the self-opened preview: it is theirs now, exactly as if they had opened it,
    // so it stays until they click somewhere else (no timer).
    function takeOverPreview() {
        if (!previewOpenedCard && !app.cardUnfocused) return;
        expandedPreviewTimer.stop();
        previewOpenedCard = false;
        if (app.cardUnfocused) {
            app.cardUnfocused = false;   // back to a normal, focusable popup
            Qt.callLater(function () { card.requestActivate(); });   // so a click elsewhere closes it
        }
    }
    Connections {
        target: cardContent
        function onInteractingChanged() {
            if (!island.previewOpenedCard) return;
            if (cardContent.interacting) expandedPreviewTimer.stop();
            else expandedPreviewTimer.restart();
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
        const half = pill.width / 2;
        let slot = 1;
        if (x < half - centerWidth / 2 - gap / 2) {
            slot = 0;
        } else if (x > half + centerWidth / 2 + gap / 2) {
            slot = 2;
        }
        const item = slotItems[slot];
        return item === "time" ? "player" : item === "weather" ? "weather" : "calendar";
    }
    function configure() {
        app.hidePlayer();
        Plasmoid.internalAction("configure").trigger();
    }
    function handleClick(x) {
        expandedPreviewTimer.stop();
        previewOpenedCard = false;   // the user has taken over; don't auto-close their card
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
        width: island.wide
            ? Math.max(island.wideWidth, island.inlineNotificationActive ? island.notificationWidth
                : island.inlineSystemOsdActive ? island.systemOsdWidth : 0)
            : island.inlineNotificationActive ? island.notificationWidth
            : island.inlineSystemOsdActive ? island.systemOsdWidth
            : island.toast ? island.trackPreviewWidth : island.restWidth
        radius: height / 2
        color: island.bare ? "transparent"
            : island.app.glassBackground ? island.app.glassColor : "black"
        border.width: island.bare ? 0 : 1
        border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)
        clip: true

        Behavior on width {
            NumberAnimation { duration: 210; easing.type: Easing.OutCubic }
        }

        Text {
            id: timeLabel
            anchors.verticalCenter: parent.verticalCenter
            // Make room for the equalizer on the right while resting.
            property real eqShift: island.eqVisible ? -(island.eqWidth + island.eqGap) / 2 : 0
            Behavior on eqShift { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
            // Idle: centred. Expanded: glides to its slot.
            x: Math.round(island.slotCenter(1) * (1 - island.spread)
               + island.slotCenter(island.slotOf("time")) * island.spread - width / 2 + eqShift)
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
            x: Math.round(island.slotCenter(island.slotOf("weather")) - width / 2)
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
            x: Math.round(island.slotCenter(island.slotOf("date")) - width / 2)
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
                                island.trackPreviewWidth - 2 * island.pad - (toastArt.visible ? toastArt.width + parent.spacing : 0))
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

        Row {
            id: systemOsdContent
            anchors.centerIn: parent
            z: 3
            spacing: island.gap * 0.55
            opacity: island.inlineSystemOsdActive ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

            Kirigami.Icon {
                anchors.verticalCenter: parent.verticalCenter
                width: island.pillHeight - 8
                height: width
                source: island.app.systemOsdPreview ? island.app.systemOsdPreview.icon : ""
                color: island.mainColor
            }
            Text {
                id: systemOsdLabel
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, Math.min(implicitWidth, island.systemOsdWidth - 2 * island.pad
                    - (island.pillHeight - 8) - parent.spacing
                    - (systemOsdProgress.visible ? systemOsdProgress.width + parent.spacing : 0)))
                text: island.systemOsdLabelText
                color: island.mainColor
                font.pixelSize: island.fontSize
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            Item {
                id: systemOsdProgress
                anchors.verticalCenter: parent.verticalCenter
                visible: !!island.app.systemOsdPreview && island.app.systemOsdPreview.progress
                width: visible ? 54 * island.app.uiScale : 0
                height: 4 * island.app.uiScale

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: "#55555d"
                }
                Rectangle {
                    height: parent.height
                    width: parent.width * (island.app.systemOsdPreview
                        ? Math.max(0, Math.min(1, island.app.systemOsdPreview.value
                            / Math.max(1, island.app.systemOsdPreview.maximum))) : 0)
                    radius: height / 2
                    color: island.mainColor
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
        // KWin lets AppletPopup windows take keyboard focus whatever the flags say; the
        // Notification role honours WindowDoesNotAcceptFocus, so self-opened previews use it.
        type: island.app.cardUnfocused ? PlasmaCore.Dialog.Notification : PlasmaCore.Dialog.AppletPopup
        backgroundHints: PlasmaCore.Dialog.NoBackground
        flags: Qt.WindowDoesNotAcceptFocus
            | (island.app.keepPlayerOpen && !island.app.systemOsdPreviewActive
                ? Qt.WindowStaysOnTopHint : 0)
        hideOnWindowDeactivate: !island.app.keepPlayerOpen && !island.app.notificationCardSuppressed
        visible: (island.app.cardOpen || island.app.keepPlayerOpen)
            && !island.app.notificationCardSuppressed

        onVisibleChanged: {
            if (!visible) {
                // A notification temporarily covers the player; preserve its open state
                // so the dialog can return when the notification preview ends.
                if (island.app.notificationCardSuppressed) return;
                island.app.cardUnfocused = false;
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
            shown: card.visible && !island.app.notificationCardSuppressed && !systemOsdPopup.visible
            enabled: !island.app.notificationCardSuppressed && !systemOsdPopup.visible
            opacity: island.app.notificationCardSuppressed || systemOsdPopup.visible ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            onUserPressed: island.takeOverPreview()
            onCloseRequested: island.app.hidePlayer()
            onConfigureRequested: island.configure()
        }
    }

    PlasmaCore.Dialog {
        id: systemOsdPopup
        visualParent: pill
        location: Plasmoid.location
        type: PlasmaCore.Dialog.Notification
        backgroundHints: PlasmaCore.Dialog.NoBackground
        flags: Qt.WindowDoesNotAcceptFocus
        hideOnWindowDeactivate: false
        visible: island.islandSystemOsdActive
        mainItem: Item {
            // Transparent margin so the pop-in overshoot isn't cut off at the window edge.
            readonly property real pad: Math.round(10 * island.app.uiScale)
            width: osdSurface.width + 2 * pad
            height: osdSurface.height + 2 * pad
            Rectangle {
                anchors.centerIn: parent
                id: osdSurface

            width: Math.round(304 * island.app.uiScale)
            height: Math.round((island.app.systemOsdPreview
                && island.app.systemOsdPreview.progress ? 86 : 70) * island.app.uiScale)
            radius: Math.round(24 * island.app.uiScale)
            opacity: systemOsdPopup.visible ? 1 : 0
            scale: systemOsdPopup.visible ? 1 : 0.9
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 240; easing.type: Easing.OutBack } }
            color: island.app.glassBackground ? island.app.glassColor : "black"
            border.width: 1
            border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)

            Row {
                anchors.fill: parent
                anchors.margins: 14 * island.app.uiScale
                spacing: 12 * island.app.uiScale
                Kirigami.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 42 * island.app.uiScale
                    height: width
                    source: island.app.systemOsdPreview ? island.app.systemOsdPreview.icon : ""
                    color: "white"
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 54 * island.app.uiScale
                    spacing: 7 * island.app.uiScale
                    Text {
                        width: parent.width
                        text: island.systemOsdLabelText
                        color: "white"
                        font.pixelSize: 14 * island.app.uiScale
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Item {
                        width: parent.width
                        height: 4 * island.app.uiScale
                        visible: !!island.app.systemOsdPreview && island.app.systemOsdPreview.progress
                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: "#55555d"
                        }
                        Rectangle {
                            height: parent.height
                            width: parent.width * (island.app.systemOsdPreview
                                ? Math.max(0, Math.min(1, island.app.systemOsdPreview.value
                                    / Math.max(1, island.app.systemOsdPreview.maximum))) : 0)
                            radius: height / 2
                            color: "white"
                        }
                    }
                }
            }
        }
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
        mainItem: Item {
            // Transparent margin so the pop-in overshoot isn't cut off at the window edge.
            readonly property real pad: Math.round(10 * island.app.uiScale)
            width: notificationSurface.width + 2 * pad
            height: notificationSurface.height + 2 * pad
            Rectangle {
                anchors.centerIn: parent

            id: notificationSurface
            width: Math.round(340 * island.app.uiScale)
            height: Math.round(2 * margin + contentHeight + (hasActions ? 10 * u + buttonHeight : 0))
            radius: Math.round(24 * island.app.uiScale)
            opacity: notificationPopup.visible ? 1 : 0
            scale: notificationPopup.visible ? 1 : 0.88
            Behavior on opacity { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack } }
            color: island.app.glassBackground ? island.app.glassColor : "black"
            border.width: 1
            border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.28) : Qt.rgba(1, 1, 1, 0.16)

            // Keep showing the last toast while the bubble fades out, so it doesn't change shape.
            property var toast: island.app.currentNotificationToast
            property var shownToast: null
            onToastChanged: if (toast) shownToast = toast
            readonly property real u: island.app.uiScale
            readonly property real margin: 14 * u
            readonly property real iconSize: 38 * u
            readonly property real gapX: 12 * u
            readonly property bool hasActions: !!shownToast && shownToast.actions.length > 0
            readonly property real contentHeight: Math.max(iconSize, textBlock.implicitHeight)
            readonly property real buttonHeight: 28 * u
            readonly property real buttonsY: height - margin - buttonHeight

            Kirigami.Icon {
                x: notificationSurface.margin
                y: notificationSurface.margin + (notificationSurface.contentHeight - height) / 2
                width: notificationSurface.iconSize
                height: width
                source: notificationSurface.shownToast
                    ? notificationSurface.shownToast.icon : "preferences-desktop-notification"
                color: notificationSurface.shownToast && notificationSurface.shownToast.accent
                    ? notificationSurface.shownToast.accent : "white"
            }
            Column {
                id: textBlock
                x: notificationSurface.margin + notificationSurface.iconSize + notificationSurface.gapX
                y: notificationSurface.margin + (notificationSurface.contentHeight - implicitHeight) / 2
                width: notificationSurface.width - x - notificationSurface.margin
                spacing: 2 * notificationSurface.u
                Text {
                    width: parent.width
                    text: notificationSurface.shownToast
                        ? (notificationSurface.shownToast.title || notificationSurface.shownToast.app || "") : ""
                    color: "white"
                    font.pixelSize: 13 * notificationSurface.u
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: notificationSurface.shownToast
                        ? String(notificationSurface.shownToast.body || "").replace(/<[^>]*>/g, " ").replace(/\s+/g, " ").trim() : ""
                    color: "#c8c8c8"
                    font.pixelSize: 11.5 * notificationSurface.u
                    wrapMode: Text.WordWrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                }
            }
            MouseArea {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.right: parent.right
                height: notificationSurface.hasActions ? notificationSurface.buttonsY - 4 * notificationSurface.u : parent.height
                z: 1
                onClicked: island.app.activateNotificationToast()
            }
            // Action buttons share the width equally, so the bubble stays balanced.
            Row {
                id: actionRow
                x: notificationSurface.margin
                y: notificationSurface.buttonsY
                z: 2
                width: notificationSurface.width - 2 * notificationSurface.margin
                spacing: 8 * notificationSurface.u
                visible: notificationSurface.hasActions
                Repeater {
                    model: notificationSurface.hasActions ? notificationSurface.shownToast.actions : []
                    delegate: Rectangle {
                        required property var modelData
                        width: (actionRow.width - actionRow.spacing * (Math.max(1, notificationSurface.shownToast.actions.length) - 1))
                            / Math.max(1, notificationSurface.shownToast.actions.length)
                        height: notificationSurface.buttonHeight
                        radius: height / 2
                        color: island.app.glassBackground
                            ? (actionArea.containsMouse ? Qt.lighter(island.app.glassControlColor, 1.25) : island.app.glassControlColor)
                            : (actionArea.containsMouse ? "#45454b" : "#29292e")
                        border.width: 1
                        border.color: island.app.glassBackground ? Qt.rgba(1, 1, 1, 0.2) : "#424248"
                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 16 * notificationSurface.u
                            text: modelData.label
                            color: "white"
                            font.pixelSize: 11.5 * notificationSurface.u
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                        }
                        MouseArea {
                            id: actionArea
                            anchors.fill: parent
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
}
