import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: page

    // "" follows the system language; otherwise one of languageCodes below.
    property string cfg_language
    property alias cfg_city: cityField.text
    property alias cfg_showSeconds: secondsBox.checked
    property int cfg_clockFormat
    property int cfg_dateFormat
    property int cfg_backgroundStyle
    property alias cfg_glassOpacity: glassOpacityBox.value
    property int cfg_glassTint
    property alias cfg_useCustomGlassTint: customGlassTintBox.checked
    property alias cfg_customGlassTint: customGlassTintField.text
    property alias cfg_size: sizeBox.value
    property int cfg_windowOrder
    property alias cfg_showTrackToast: toastBox.checked
    property int cfg_trackPreviewMode
    property alias cfg_captureNotifications: notificationBox.checked
    property alias cfg_captureSystemOsd: systemOsdBox.checked
    property int cfg_systemOsdDisplayMode
    property int cfg_notificationPreviewMode
    property alias cfg_notificationDuration: notificationDurationBox.value
    property alias cfg_trackPreviewDuration: trackDurationBox.value
    property alias cfg_lyricsEnabled: lyricsBox.checked
    property alias cfg_customTimeFormat: customTimeField.text
    property alias cfg_customDateFormat: customDateField.text
    property alias cfg_transparentBackground: transparentBox.checked
    property alias cfg_reserveSpace: reserveBox.checked

    readonly property var languageCodes: ["", "en", "ru", "es", "de", "el"]
    readonly property var loc: cfg_language === "" ? Qt.locale() : Qt.locale(cfg_language)

    // The page itself switches language as soon as one is chosen.
    Translator { id: t; language: page.cfg_language }

    // The combo boxes use ListModels whose labels are updated in place: replacing a plain
    // array model would reset their current index and clobber the saved choice.
    ListModel {
        id: languageModel
        ListElement { label: "" }
        ListElement { label: "English" }
        ListElement { label: "Русский" }
        ListElement { label: "Español" }
        ListElement { label: "Deutsch" }
        ListElement { label: "Ελληνικά" }
    }
    ListModel {
        id: clockModel
        ListElement { label: "System default" }
        ListElement { label: "12-hour" }
        ListElement { label: "24-hour" }
        ListElement { label: "Custom" }
    }
    ListModel {
        id: dateModel
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: windowOrderModel
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: trackPreviewModel
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: notificationPreviewModel
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: systemOsdDisplayModel
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: backgroundStyleModel
        ListElement { label: "" }
        ListElement { label: "" }
    }
    ListModel {
        id: glassTintModel
        ListElement { label: "" }
        ListElement { label: "" }
        ListElement { label: "" }
    }

    // A ComboBox keeps showing the old text of its current item when that item's label changes;
    // clearing and re-binding the index makes it read the new one.
    function refreshBox(box, valueFn) {
        box.currentIndex = -1;
        box.currentIndex = Qt.binding(valueFn);
    }

    function retranslate() {
        const now = new Date();
        languageModel.setProperty(0, "label", t.tr("System default"));
        clockModel.setProperty(0, "label", t.tr("System default"));
        clockModel.setProperty(1, "label", t.tr("12-hour"));
        clockModel.setProperty(2, "label", t.tr("24-hour"));
        clockModel.setProperty(3, "label", t.tr("Custom"));
        const fmts = ["ddd, MMM d", "ddd, d MMM", "dd/MM/yyyy", "MM/dd/yyyy", "yyyy-MM-dd", "d MMMM yyyy"];
        for (let i = 0; i < fmts.length; i++) {
            dateModel.setProperty(i, "label", loc.toString(now, fmts[i]));
        }
        dateModel.setProperty(6, "label", t.tr("System short date") + " (" + loc.toString(now, Locale.ShortFormat) + ")");
        dateModel.setProperty(7, "label", t.tr("Custom"));
        const wName = {weather: t.tr("Weather"), time: t.tr("Clock"), date: t.tr("Date")};
        const orders = [["weather", "time", "date"], ["date", "time", "weather"], ["time", "weather", "date"],
                        ["time", "date", "weather"], ["weather", "date", "time"], ["date", "weather", "time"]];
        for (let i = 0; i < orders.length; ++i) {
            windowOrderModel.setProperty(i, "label", orders[i].map(k => wName[k]).join("  ·  "));
        }
        trackPreviewModel.setProperty(0, "label", t.tr("Pill preview"));
        trackPreviewModel.setProperty(1, "label", t.tr("Expanded player"));
        trackPreviewModel.setProperty(2, "label", t.tr("Compact player"));
        notificationPreviewModel.setProperty(0, "label", t.tr("Expanded notification"));
        notificationPreviewModel.setProperty(1, "label", t.tr("Pill preview"));
        systemOsdDisplayModel.setProperty(0, "label", t.tr("Pill preview"));
        systemOsdDisplayModel.setProperty(1, "label", t.tr("Island popup"));
        backgroundStyleModel.setProperty(0, "label", t.tr("Opaque black"));
        backgroundStyleModel.setProperty(1, "label", t.tr("Liquid glass"));
        glassTintModel.setProperty(0, "label", t.tr("Graphite"));
        glassTintModel.setProperty(1, "label", t.tr("Cool blue"));
        glassTintModel.setProperty(2, "label", t.tr("Violet"));
        refreshBox(languageBox, () => Math.max(0, page.languageCodes.indexOf(page.cfg_language)));
        refreshBox(clockBox, () => page.cfg_clockFormat);
        refreshBox(dateBox, () => page.cfg_dateFormat);
        refreshBox(windowOrderBox, () => page.cfg_windowOrder);
        refreshBox(trackPreviewBox, () => page.cfg_trackPreviewMode);
        refreshBox(notificationPreviewBox, () => page.cfg_notificationPreviewMode);
        refreshBox(systemOsdDisplayBox, () => page.cfg_systemOsdDisplayMode);
        refreshBox(backgroundStyleBox, () => page.cfg_backgroundStyle);
        refreshBox(glassTintBox, () => page.cfg_glassTint);
    }
    Component.onCompleted: retranslate()
    // Deferred: this handler can run before `t` and `loc` have picked up the new language.
    onCfg_languageChanged: Qt.callLater(retranslate)

    Kirigami.FormLayout {
        QQC2.ComboBox {
            id: languageBox
            Kirigami.FormData.label: t.tr("Language:")
            model: languageModel
            textRole: "label"
            currentIndex: Math.max(0, page.languageCodes.indexOf(page.cfg_language))
            onActivated: index => page.cfg_language = page.languageCodes[index]
        }

        QQC2.TextField {
            id: cityField
            Kirigami.FormData.label: t.tr("Weather location:")
            placeholderText: t.tr("e.g. Berlin")
        }
        QQC2.Label {
            text: t.tr("Without a city, the pill shows “Set city” instead of the temperature.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
        QQC2.SpinBox {
            id: sizeBox
            Kirigami.FormData.label: t.tr("Pill size:")
            from: 16
            to: 72
            stepSize: 2
            textFromValue: (value, locale) => t.tr("%1 px", value)
            valueFromText: (text, locale) => parseInt(text) || 32
        }
        QQC2.Label {
            text: t.tr("Tip: hold Ctrl and scroll over the pill to resize it live.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
        QQC2.ComboBox {
            id: windowOrderBox
            Kirigami.FormData.label: t.tr("Window order:")
            model: windowOrderModel
            textRole: "label"
            currentIndex: page.cfg_windowOrder
            onActivated: index => page.cfg_windowOrder = index
        }
        QQC2.Label {
            text: t.tr("Left, centre and right of the expanded pill. Each opens its own window; the clock always returns to the centre when the pill is idle.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.CheckBox {
            id: transparentBox
            Kirigami.FormData.label: t.tr("Pill background:")
            text: t.tr("Transparent (text only, in the panel's colours)")
        }
        QQC2.ComboBox {
            id: backgroundStyleBox
            Kirigami.FormData.label: t.tr("Pill and card style:")
            model: backgroundStyleModel
            textRole: "label"
            currentIndex: page.cfg_backgroundStyle
            onActivated: index => page.cfg_backgroundStyle = index
        }
        QQC2.Label {
            text: t.tr("Liquid glass uses a translucent tint. Adjust its opacity and colour below.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.CheckBox {
            id: reserveBox
            Kirigami.FormData.label: t.tr("Panel space:")
            text: t.tr("Always reserve room for the expanded pill")
        }
        QQC2.Label {
            text: t.tr("Off: the widget takes only the width of the time and grows on hover. On: neighbouring widgets never move.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.SpinBox {
            id: glassOpacityBox
            Kirigami.FormData.label: t.tr("Glass opacity:")
            from: 20
            to: 90
            stepSize: 5
            value: 38
            enabled: page.cfg_backgroundStyle === 1
            textFromValue: (value, locale) => t.tr("%1%", value)
            valueFromText: text => parseInt(text) || 38
        }
        QQC2.ComboBox {
            id: glassTintBox
            Kirigami.FormData.label: t.tr("Preset glass colour:")
            model: glassTintModel
            textRole: "label"
            currentIndex: page.cfg_glassTint
            enabled: page.cfg_backgroundStyle === 1 && !customGlassTintBox.checked
            onActivated: index => page.cfg_glassTint = index
        }
        QQC2.CheckBox {
            id: customGlassTintBox
            Kirigami.FormData.label: t.tr("Custom colour:")
            text: t.tr("Use a custom colour")
            enabled: page.cfg_backgroundStyle === 1
        }
        QQC2.TextField {
            id: customGlassTintField
            Kirigami.FormData.label: t.tr("Colour value:")
            placeholderText: "#202329"
            enabled: page.cfg_backgroundStyle === 1 && customGlassTintBox.checked
            validator: RegularExpressionValidator { regularExpression: /^#[0-9A-Fa-f]{6}$/ }
        }
        QQC2.CheckBox {
            id: secondsBox
            Kirigami.FormData.label: t.tr("Clock:")
            text: t.tr("Show seconds")
        }
        QQC2.ComboBox {
            id: clockBox
            Kirigami.FormData.label: t.tr("Time format:")
            model: clockModel
            textRole: "label"
            currentIndex: page.cfg_clockFormat
            onActivated: index => page.cfg_clockFormat = index
        }
        QQC2.TextField {
            id: customTimeField
            visible: page.cfg_clockFormat === 3
            Kirigami.FormData.label: t.tr("Custom format:")
            placeholderText: "HH:mm"
        }
        QQC2.Label {
            visible: customTimeField.visible
            text: t.tr("Preview: %1", page.loc.toString(new Date(), customTimeField.text.trim() || "HH:mm"))
                  + "\n" + t.tr("H/HH hours (24h), h/hh hours (12h), mm minutes, ss seconds, AP am/pm")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
        QQC2.ComboBox {
            id: dateBox
            Kirigami.FormData.label: t.tr("Date format:")
            model: dateModel
            textRole: "label"
            currentIndex: page.cfg_dateFormat
            onActivated: index => page.cfg_dateFormat = index
        }
        QQC2.TextField {
            id: customDateField
            visible: page.cfg_dateFormat === 7
            Kirigami.FormData.label: t.tr("Custom format:")
            placeholderText: "yyyy-MM-dd"
        }
        QQC2.Label {
            visible: customDateField.visible
            text: t.tr("Preview: %1", page.loc.toString(new Date(), customDateField.text.trim() || "yyyy-MM-dd"))
                  + "\n" + t.tr("d/dd day, ddd/dddd weekday, M/MM/MMM/MMMM month, yy/yyyy year")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
        }
        QQC2.CheckBox {
            id: toastBox
            Kirigami.FormData.label: t.tr("Music:")
            text: t.tr("Briefly show each new track in the pill")
        }
        QQC2.ComboBox {
            id: trackPreviewBox
            Kirigami.FormData.label: t.tr("Music preview style:")
            model: trackPreviewModel
            textRole: "label"
            currentIndex: page.cfg_trackPreviewMode
            enabled: toastBox.checked
            onActivated: index => page.cfg_trackPreviewMode = index
        }
        QQC2.Label {
            text: t.tr("Choose how new songs appear. Compact player previews show play, next, and pin controls; click the details to switch modes.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.SpinBox {
            id: trackDurationBox
            Kirigami.FormData.label: t.tr("Music preview duration:")
            from: 2
            to: 12
            value: 4
            enabled: toastBox.checked
            textFromValue: (value, locale) => t.tr("%1 seconds", value)
            valueFromText: text => parseInt(text) || 4
        }
        QQC2.CheckBox {
            id: notificationBox
            Kirigami.FormData.label: t.tr("Notifications:")
            text: t.tr("Show new desktop notifications in the island")
        }
        QQC2.CheckBox {
            id: systemOsdBox
            Kirigami.FormData.label: t.tr("System OSDs:")
            text: t.tr("Capture volume, mic, brightness, and keyboard backlight OSDs")
        }
        QQC2.ComboBox {
            id: systemOsdDisplayBox
            Kirigami.FormData.label: t.tr("System OSD style:")
            model: systemOsdDisplayModel
            textRole: "label"
            currentIndex: page.cfg_systemOsdDisplayMode
            enabled: systemOsdBox.checked
            onActivated: index => page.cfg_systemOsdDisplayMode = index
        }
        QQC2.Label {
            text: t.tr("Uses Plasma's event signals only while capture is enabled; Wi-Fi and Bluetooth are left to Plasma.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
        QQC2.ComboBox {
            id: notificationPreviewBox
            Kirigami.FormData.label: t.tr("Notification preview style:")
            model: notificationPreviewModel
            textRole: "label"
            currentIndex: page.cfg_notificationPreviewMode
            enabled: notificationBox.checked
            onActivated: index => page.cfg_notificationPreviewMode = index
        }
        QQC2.SpinBox {
            id: notificationDurationBox
            Kirigami.FormData.label: t.tr("Notification duration:")
            from: 2
            to: 15
            value: 5
            enabled: notificationBox.checked
            textFromValue: (value, locale) => t.tr("%1 seconds", value)
            valueFromText: text => parseInt(text) || 5
        }
        QQC2.CheckBox {
            id: lyricsBox
            Kirigami.FormData.label: t.tr("Lyrics:")
            text: t.tr("Look up synced lyrics from LRCLIB")
        }
        QQC2.Label {
            visible: lyricsBox.checked
            text: t.tr("LRCLIB receives the current track title and artist to find synced lyrics.")
            opacity: 0.7
            font: Kirigami.Theme.smallFont
            wrapMode: Text.WordWrap
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
        }
    }
}
