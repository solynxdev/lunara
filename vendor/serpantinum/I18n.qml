pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

Singleton {
    readonly property bool rtl: Qt.application.layoutDirection === Qt.RightToLeft
    readonly property int layoutDirection: Qt.application.layoutDirection
    readonly property int textAlignment: rtl ? Text.AlignRight : Text.AlignLeft
    readonly property string currentLang: "en"
    readonly property var strings: {
        try { return JSON.parse(translations.text()); } catch (error) { return {}; }
    }

    function t(key, fallback) {
        let value = strings;
        for (const part of key.split("."))
            value = value?.[part];
        return typeof value === "string" ? value : fallback || key.split(".").pop().replaceAll("_", " ");
    }

    FileView {
        id: translations
        path: Quickshell.shellPath("vendor/serpantinum/en.json")
        blockLoading: true
    }
}
