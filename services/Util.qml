pragma Singleton
import Quickshell
import ".."
import QtQuick

// Small, presentation-free helpers shared by the bar and overlays.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME") || ""

    readonly property string temperatureSuffix: Config.temperatureUnit === "fahrenheit" ? "°F" : "°C"

    function temperatureValue(celsius) {
        if (celsius === null || celsius === undefined || celsius === "")
            return NaN;
        const value = Number(celsius);
        return Config.temperatureUnit === "fahrenheit" ? value * 9 / 5 + 32 : value;
    }

    function formatTemperature(celsius) {
        const value = temperatureValue(celsius);
        return Number.isFinite(value) ? Math.round(value) + temperatureSuffix : "—";
    }

    function fileUrl(path) {
        const p = String(path || "");
        if (p === "")
            return "";
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    function volumeIcon(volume, muted) {
        if (muted)
            return "\uf026";
        if (volume >= 0.66)
            return "\uf028";
        if (volume >= 0.33)
            return "\uf027";
        return "\uf026";
    }

    function batteryIcon(percent, charging) {
        if (charging)
            return "\uf0e7";
        if (percent >= 90)
            return "\uf240";
        if (percent >= 65)
            return "\uf241";
        if (percent >= 40)
            return "\uf242";
        if (percent >= 15)
            return "\uf243";
        return "\uf244";
    }

    readonly property string wifiGlyph: "\uDB81\uDDA9"

    function networkIcon(connected, wifi) {
        if (!connected)
            return "\uf05e";
        return wifi ? wifiGlyph : "\uf0e8";
    }

    function clockText(value, format) {
        return Qt.formatDateTime(value, format);
    }

    function timeText(seconds) {
        const s = Math.max(0, Math.floor(Number(seconds) || 0));
        const m = Math.floor(s / 60);
        const r = s % 60;
        return m + ":" + (r < 10 ? "0" : "") + r;
    }

    function clamp(value, low, high) {
        return Math.max(low, Math.min(high, value));
    }

    function percent(value) {
        return Math.round(root.clamp(Number(value) || 0, 0, 1) * 100);
    }
}
