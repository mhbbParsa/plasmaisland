import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.mpris as Mpris
import org.kde.plasma.plasma5support as P5Support
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.workspace.dbus as PlasmaDBus

PlasmoidItem {
    id: root
    Component.onCompleted: lyricsDelay.start()

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    activationTogglesExpanded: false

    // The island is its own tooltip; an empty tooltip keeps Plasma's from covering it.
    toolTipMainText: ""
    toolTipSubText: ""

    // UI language: "" follows the system, otherwise "en", "ru", "es", "de" or "el".
    // Dates, month and weekday names follow it too (times keep the system/12h/24h setting).
    readonly property string language: Plasmoid.configuration.language
    readonly property var uiLocale: language === "" ? Qt.locale() : Qt.locale(language)

    // No black pill: just the text, in the panel theme's colour.
    readonly property bool transparentBackground: Plasmoid.configuration.transparentBackground
    readonly property bool glassBackground: Plasmoid.configuration.backgroundStyle === 1
    readonly property real glassOpacity: Plasmoid.configuration.glassOpacity / 100
    readonly property color glassTint: {
        const custom = Plasmoid.configuration.customGlassTint || "";
        if (Plasmoid.configuration.useCustomGlassTint && /^#[0-9a-fA-F]{6}$/.test(custom)) return custom;
        return Plasmoid.configuration.glassTint === 1 ? "#1b2b3d"
            : Plasmoid.configuration.glassTint === 2 ? "#30263a" : "#202329";
    }
    readonly property color glassColor: Qt.rgba(glassTint.r, glassTint.g, glassTint.b, glassOpacity)
    readonly property color glassControlColor: Qt.rgba(glassTint.r, glassTint.g, glassTint.b, Math.min(0.9, glassOpacity + 0.25))
    // Reserve the expanded width in the panel (neighbours never move) instead of growing on hover.
    readonly property bool reserveSpace: Plasmoid.configuration.reserveSpace

    // Pill height in px (settings, or Ctrl+scroll on the pill). Everything else scales with it.
    readonly property int pillSize: Plasmoid.configuration.size
    readonly property real uiScale: pillSize / 32

    // The card under the pill: whether it is open and which view it shows
    // ("player", "weather" or "calendar").
    property bool cardOpen: false
    property string cardMode: "player"
    property bool keepPlayerOpen: false
    // True while the card was opened by itself (new-song preview): it must not take keyboard focus.
    property bool cardUnfocused: false
    property bool compactPlayer: false
    readonly property bool compactTrackPreview: Plasmoid.configuration.trackPreviewMode === 2

    function openCard(mode) {
        cardMode = mode;
        cardOpen = true;
    }
    function toggleKeepPlayerOpen() {
        if (keepPlayerOpen) {
            keepPlayerOpen = false;
            cardOpen = false;
        } else {
            cardMode = "player";
            keepPlayerOpen = true;
            cardOpen = true;
        }
    }
    function togglePlayerSize() {
        cardMode = "player";
        compactPlayer = !compactPlayer;
        cardOpen = true;
    }
    function expandPlayer() {
        compactPlayer = false;
        keepPlayerOpen = true;
        cardMode = "player";
        cardOpen = true;
    }
    function hidePlayer() {
        compactPlayer = false;
        keepPlayerOpen = false;
        cardOpen = false;
    }

    // --- Clock -----------------------------------------------------------
    property date now: new Date()
    readonly property bool showSeconds: Plasmoid.configuration.showSeconds
    // Clock format: 0 = follow system locale, 1 = 12-hour, 2 = 24-hour, 3 = custom Qt format.
    readonly property int clockMode: Plasmoid.configuration.clockFormat
    readonly property string customTimeFormat: Plasmoid.configuration.customTimeFormat.trim()
    readonly property string shortTimeFormat: clockMode === 1 ? "h:mm AP"
        : clockMode === 2 ? "HH:mm"
        : clockMode === 3 ? (customTimeFormat || "HH:mm")
        : Qt.locale().timeFormat(Locale.ShortFormat)
    readonly property bool twelveHour: /a/i.test(shortTimeFormat)
    readonly property string timeText: {
        let fmt = shortTimeFormat;
        // A custom format says itself whether it has seconds.
        if (showSeconds && clockMode !== 3 && fmt.indexOf("ss") < 0) {
            fmt = fmt.replace("mm", "mm:ss");
        }
        return uiLocale.toString(now, fmt);
    }
    // Date format shown on the right of the pill (see the settings for the choices).
    readonly property var dateFormats: [
        "ddd, MMM d", "ddd, d MMM", "dd/MM/yyyy", "MM/dd/yyyy", "yyyy-MM-dd", "d MMMM yyyy"
    ]
    readonly property string dateText: {
        const i = Plasmoid.configuration.dateFormat;
        if (i === 6) {
            return uiLocale.toString(now, Locale.ShortFormat);
        }
        if (i === 7) {
            return uiLocale.toString(now, Plasmoid.configuration.customDateFormat.trim() || "yyyy-MM-dd");
        }
        return uiLocale.toString(now, dateFormats[i] || dateFormats[0]);
    }

    Timer {
        // Fire just after each second boundary so the display never lags.
        interval: 1000 - (new Date().getMilliseconds()) + 5
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            root.now = new Date();
            interval = 1000 - root.now.getMilliseconds() + 5;
        }
    }

    // --- World clocks ----------------------------------------------------
    // Any number of IANA zone ids from the settings, e.g. "America/New_York".
    readonly property var timeZones: Plasmoid.configuration.timeZones
    P5Support.DataSource {
        id: timeSource
        engine: "time"
        connectedSources: root.timeZones
        interval: 60000
        intervalAlignment: P5Support.Types.AlignToMinute
    }
    // [{ city, delta }] where delta = zone offset − local offset, in seconds.
    // Only reassigned when something actually changes, so the list in the calendar card keeps
    // its scroll position; each row computes its own time from `now` and `delta`.
    property var worldClocks: []
    function rebuildWorldClocks() {
        const localOffset = -new Date().getTimezoneOffset() * 60;
        const out = [];
        for (const tz of timeZones) {
            const d = timeSource.data[tz];
            if (!d || d["Offset"] === undefined) {
                continue;
            }
            out.push({
                city: (d["Timezone City"] || tz.split("/").pop()).replace(/_/g, " "),
                delta: d["Offset"] - localOffset
            });
        }
        if (JSON.stringify(out) !== JSON.stringify(worldClocks)) {
            worldClocks = out;
        }
    }
    onTimeZonesChanged: rebuildWorldClocks()
    Connections {
        target: timeSource
        function onNewData() { root.rebuildWorldClocks() }
    }

    // --- Weather ---------------------------------------------------------
    Weather {
        id: weather
        city: Plasmoid.configuration.city
        language: root.language
    }
    readonly property alias weather: weather

    // --- Media -----------------------------------------------------------
    // Row 0 of the model is Plasma's multiplexer: it follows whichever player is active.
    Mpris.Mpris2Model {
        id: mpris
    }
    readonly property var player: mpris.currentPlayer
    onPlayerChanged: lyricsDelay.restart()
    // Keep MPRIS position moving independently of whether a popup view has its
    // active flag set. Progress and synced lyrics both follow this position.
    Timer {
        interval: 500
        repeat: true
        running: !!root.player && root.player.playbackStatus === Mpris.PlaybackStatus.Playing
        onTriggered: {
            if (root.player) root.player.updatePosition();
        }
    }
    property var players: []
    readonly property string currentPlayerId: {
        const list = players;
        const current = playerEntries.objectAt(mpris.currentIndex);
        if (current && current.multiplexer) {
            const followed = list.find(p => p.name === current.identity);
            if (followed) return followed.id;
        }
        return String(mpris.currentIndex);
    }
    Instantiator {
        id: playerEntries
        model: mpris
        delegate: QtObject {
            readonly property int entryIndex: index
            readonly property string identity: model.identity || ""
            readonly property bool multiplexer: model.isMultiplexer === true
        }
        onObjectAdded: Qt.callLater(root.updatePlayers)
        onObjectRemoved: Qt.callLater(root.updatePlayers)
    }
    function updatePlayers() {
        const list = [];
        for (let i = 0; i < playerEntries.count; ++i) {
            const p = playerEntries.objectAt(i);
            if (p && !p.multiplexer) list.push({ id: String(p.entryIndex), name: p.identity });
        }
        players = list;
    }
    function selectPlayer(id) { mpris.currentIndex = parseInt(id, 10); }
    property var lyrics: []
    property string lyricsKey: ""
    readonly property bool lyricsAvailable: Plasmoid.configuration.lyricsEnabled && !!player && lyrics.length > 0
    readonly property string currentLyric: {
        if (!Plasmoid.configuration.lyricsEnabled || !player || !lyrics.length) return "";
        const position = player.position || 0;
        let line = "";
        for (let i = 0; i < lyrics.length && lyrics[i].time <= position + 300000; ++i) line = lyrics[i].text;
        return line;
    }
    // The upcoming lyric line while nothing is sung (intro, break); empty otherwise or if there is none.
    readonly property string nextLyric: {
        if (!lyricsAvailable || currentLyric !== "") return "";
        const position = (player.position || 0) + 300000;
        for (let i = 0; i < lyrics.length; ++i) {
            if (lyrics[i].time > position && lyrics[i].text !== "") return lyrics[i].text;
        }
        return "";
    }
    Timer { id: lyricsDelay; interval: 700; onTriggered: root.fetchLyrics() }
    Connections {
        target: root.player
        ignoreUnknownSignals: true
        function onTrackChanged() { lyricsDelay.restart(); }
        function onArtistChanged() { lyricsDelay.restart(); }
        function onLengthChanged() { lyricsDelay.restart(); }
    }
    Connections {
        target: Plasmoid.configuration
        function onLyricsEnabledChanged() { lyricsDelay.restart(); }
    }
    function parseLrc(text) {
        const out = [];
        for (const raw of (text || "").split("\n")) {
            const m = /^\[(\d+):(\d+(?:\.\d+)?)\](.*)$/.exec(raw.trim());
            if (m) out.push({ time: (parseInt(m[1], 10) * 60 + parseFloat(m[2])) * 1e6, text: m[3].trim() });
        }
        return out;
    }
    function fetchLyrics() {
        const title = player ? (player.track || "") : "";
        const artist = player ? (player.artist || "") : "";
        const key = artist + "\u0001" + title;
        if (!Plasmoid.configuration.lyricsEnabled || !title) {
            lyrics = [];
            lyricsKey = "";
            return;
        }
        if (key === lyricsKey) return;
        lyricsKey = key;
        lyrics = [];
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200 || root.lyricsKey !== key) return;
            try {
                const results = JSON.parse(xhr.responseText);
                const seconds = (root.player && root.player.length || 0) / 1e6;
                let best = null;
                for (const result of results) {
                    if (result.syncedLyrics && (!best || (seconds > 0
                            && Math.abs(result.duration - seconds) < Math.abs(best.duration - seconds)))) best = result;
                }
                if (best && (seconds <= 0 || Math.abs(best.duration - seconds) <= 5)) {
                    root.lyrics = root.parseLrc(best.syncedLyrics);
                }
            } catch (e) { }
        };
        let url = "https://lrclib.net/api/search?track_name=" + encodeURIComponent(title);
        if (artist) url += "&artist_name=" + encodeURIComponent(artist);
        xhr.open("GET", url);
        xhr.setRequestHeader("Lrclib-Client", "plasma-island");
        xhr.send();
    }
    // --- Notifications ---------------------------------------------------
    NotificationManager.Notifications {
        id: notifications
        showExpired: false
        // Keep dismissed notifications in the model so their copied actions remain usable.
        showDismissed: true
        showJobs: false
        sortMode: NotificationManager.Notifications.SortByDate
        groupMode: NotificationManager.Notifications.GroupDisabled
    }
    property bool notificationCaptureReady: false
    property var systemOsdPreview: null
    readonly property bool systemOsdPreviewActive: systemOsdPreview !== null

    Timer {
        id: systemOsdTimer
        interval: 1800
        onTriggered: root.systemOsdPreview = null
    }

    Timer {
        id: systemOsdHideRetry
        interval: 80
        repeat: false
        onTriggered: root.hidePlasmaOsd()
    }

    PlasmaDBus.SignalWatcher {
        busType: PlasmaDBus.BusType.Session
        service: "org.kde.plasmashell"
        path: "/org/kde/osdService"
        iface: "org.kde.osdService"
        enabled: Plasmoid.configuration.captureSystemOsd
        function dbusosdProgress(icon, value, maximum, additionalText) {
            root.captureSystemOsdSignal("osdProgress", [icon, value, maximum, additionalText]);
        }
        function dbusosdText(icon, text) {
            root.captureSystemOsdSignal("osdText", [icon, text]);
        }
    }

    function captureSystemOsdSignal(member, args) {
        if (member !== "osdProgress" && member !== "osdText") return;
        const icon = String(args[0] || "");
        const text = member === "osdText" ? String(args[1] || "") : String(args[3] || "");
        const iconLower = icon.toLowerCase();
        const textLower = text.toLowerCase();
        const kind = iconLower.indexOf("audio-volume-") === 0 ? "volume"
            : iconLower === "video-display-brightness" ? "brightness"
            : iconLower.indexOf("microphone-sensitivity-") === 0 ? "microphone"
            : iconLower === "input-keyboard-brightness" ? "keyboard"
            : "";
        if (!kind) return;

        const preview = {
            icon: icon,
            kind: kind,
            progress: member === "osdProgress",
            value: member === "osdProgress" ? Number(args[1]) || 0 : 0,
            maximum: member === "osdProgress" ? Number(args[2]) || 100 : 100,
            text: text
        };
        systemOsdPreview = preview;
        systemOsdTimer.restart();

        // Replace Plasma's centered OSD with the selected preview style.
        hidePlasmaOsd();
        // The OSD signal is emitted immediately before Plasma shows its window. Retry once
        // after that method finishes so a fast first hide cannot race the show.
        systemOsdHideRetry.restart();
    }

    function hidePlasmaOsd() {
        const reply = PlasmaDBus.SessionBus.asyncCall(PlasmaDBus.dbusMessage({
                service: "org.kde.plasmashell",
                path: "/org/kde/osdService",
                iface: "org.kde.osdService",
                member: "hide",
                arguments: []
        }));
        if (reply) {
            reply.finished.connect(() => {
                if (reply.isError) console.warn("PlasmaIsland: could not hide Plasma OSD:", reply.error.message);
                reply.destroy();
            });
        } else {
            console.warn("PlasmaIsland: could not send Plasma OSD hide request");
        }
    }
    property var seenNotifications: ({})
    property var notificationQueue: []
    property var currentNotificationToast: null
    property bool notificationCardSuppressed: false
    readonly property bool notificationToastActive: currentNotificationToast !== null

    Timer {
        interval: 1500
        running: true
        onTriggered: root.notificationCaptureReady = true
    }
    Timer {
        id: notificationTimer
        interval: Plasmoid.configuration.notificationDuration * 1000
        onTriggered: root.finishNotificationToast()
    }
    Instantiator {
        model: notifications
        delegate: QtObject {
            readonly property int row: index
            readonly property var notificationId: model.notificationId
            readonly property bool hasDefaultAction: model.hasDefaultAction || false
            // Hide Plasma's own popup by marking it dismissed. This is local only: unlike close(),
            // it does not tell the app the notification is gone, so its action buttons keep working.
            function dismissPopup() { model.dismissed = true; }
            Component.onCompleted: root.captureNotification(this, model)
        }
    }

    function captureNotification(entry, model) {
        const id = String(entry.notificationId);
        if (seenNotifications[id]) {
            return;
        }
        seenNotifications[id] = true;
        if (model.dismissed || !Plasmoid.configuration.captureNotifications || !notificationCaptureReady
                || model.type !== NotificationManager.Notifications.NotificationType) {
            return;
        }
        const names = model.actionNames || [];
        const labels = model.actionLabels || [];
        const actions = [];
        for (let i = 0; i < names.length && actions.length < 2; ++i) {
            if (names[i] && names[i] !== "default" && labels[i]) {
                actions.push({ name: names[i], label: labels[i] });
            }
        }
        notificationQueue = notificationQueue.concat([{
            entry: entry,
            app: model.applicationName || "",
            title: model.summary || model.applicationName || "",
            body: model.body || "",
            actions: actions,
            icon: model.iconName || model.applicationIconName || "preferences-desktop-notification",
            accent: model.urgency === NotificationManager.Notifications.CriticalUrgency ? "#ff453a" : ""
        }]);
        // The widget provides its own preview, so hide Plasma's original popup right away. The
        // notification itself stays alive (not closed) so the app still honours its actions.
        try { entry.dismissPopup(); } catch (e) { console.warn("PlasmaIsland: could not hide popup:", e); }
        showNextNotification();
    }
    function notificationIndex(entry) {
        try {
            return entry && entry.row >= 0 ? notifications.index(entry.row, 0) : null;
        } catch (e) {
            return null;
        }
    }
    function expireNotification(entry) {
        const idx = notificationIndex(entry);
        if (idx) {
            notifications.expire(idx);
        }
    }
    function showNextNotification() {
        if (currentNotificationToast || notificationQueue.length === 0) {
            return;
        }
        // Only the popup style covers the card; the in-pill preview leaves it alone.
        notificationCardSuppressed = Plasmoid.configuration.notificationPreviewMode === 0;
        currentNotificationToast = notificationQueue.shift();
        notificationTimer.restart();
    }
    function clearCurrentNotification() {
        currentNotificationToast = null;
        if (notificationQueue.length > 0) {
            showNextNotification();
        } else {
            notificationCardSuppressed = false;
        }
    }
    function finishNotificationToast() {
        const toast = currentNotificationToast;
        if (toast && toast.entry) {
            try {
                expireNotification(toast.entry);
            } catch (e) {
                console.warn("PlasmaIsland: could not expire captured notification:", e);
            }
        }
        clearCurrentNotification();
    }
    function activateNotificationToast() {
        const toast = currentNotificationToast;
        notificationTimer.stop();
        const idx = toast ? notificationIndex(toast.entry) : null;
        if (idx) {
            if (toast.entry.hasDefaultAction) {
                notifications.invokeDefaultAction(idx, NotificationManager.Notifications.Close);
            } else {
                notifications.expire(idx);
            }
        }
        clearCurrentNotification();
    }
    function activateNotificationAction(actionName) {
        const toast = currentNotificationToast;
        notificationTimer.stop();
        const idx = toast ? notificationIndex(toast.entry) : null;
        if (idx) notifications.invokeAction(idx, actionName, NotificationManager.Notifications.Close);
        clearCurrentNotification();
    }

    compactRepresentation: Island { app: root }
    fullRepresentation: Item {}

    // A global shortcut or the keyboard can still "activate" the applet; treat it as a click.
    onExpandedChanged: {
        if (expanded) {
            expanded = false;
            if (keepPlayerOpen || compactPlayer) {
                hidePlayer();
            } else if (cardOpen) {
                cardOpen = false;
            } else {
                openCard("player");
            }
        }
    }
}
