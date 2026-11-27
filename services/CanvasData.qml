pragma Singleton
import Quickshell
import Quickshell.Io
import ".."
import QtQuick

Singleton {
    id: root

    property int memoryUsed: -1
    property real memoryGiB: NaN
    property string loadAverage: ""
    property var temperature: null
    property string weatherCondition: ""
    property string weatherError: ""
    property int weatherCode: -1
    property var weather: null
    property real cpuUsed: NaN
    property real gpuUsed: NaN
    property int gpuDemand: 0
    readonly property bool detailed: detailedDemand > 0 || gpuDemand > 0
    property real cpuTemperature: NaN
    property real diskUsed: NaN
    property real diskGiB: NaN
    property real diskTotalGiB: NaN
    property var cpuTicks: null
    property int detailedDemand: 0
    property int resourceDemand: 0
    property int weatherDemand: 0
    readonly property bool weatherLoading: weatherProcess.running && temperature === null
    readonly property string weatherIcon: iconFor(weatherCode)
    readonly property var coordinates: {
        const parts = Config.weatherLocation.trim().split(/\s*,\s*/);
        if (parts.length !== 2 || parts.some(part => part === ""))
            return null;
        const lat = Number(parts[0]);
        const lon = Number(parts[1]);
        return Number.isFinite(lat) && Math.abs(lat) <= 90
            && Number.isFinite(lon) && Math.abs(lon) <= 180 ? [lat, lon] : null;
    }
    readonly property string locationKey: coordinates ? coordinates.join(",") : ""

    function changeDemand(kind, delta) {
        if (kind === "resources")
            resourceDemand += delta;
        else if (kind === "weather")
            weatherDemand += delta;
        else if (kind === "gpu") {
            gpuDemand = Math.max(0, gpuDemand + delta);
            if (gpuDemand === 0)
                gpuUsed = NaN;
            else if (delta > 0 && gpuDemand === delta && !resourceProcess.running)
                resourceProcess.running = true;
        }
    }

    function clearWeather() {
        temperature = null;
        weatherCode = -1;
        weatherCondition = "";
        weather = null;
    }

    function refreshWeather() {
        if (weatherDemand <= 0 || !coordinates || weatherProcess.running)
            return;
        weatherProcess.requestedLocation = locationKey;
        weatherError = "";
        weatherProcess.running = true;
    }

    onLocationKeyChanged: {
        clearWeather();
        weatherError = "";
        if (!weatherProcess.running)
            Qt.callLater(root.refreshWeather);
    }

    Timer {
        interval: root.detailed ? 2000 : 15000
        repeat: true
        triggeredOnStart: true
        running: root.resourceDemand > 0 || root.detailed
        onTriggered: if (!resourceProcess.running) resourceProcess.running = true
    }

    Process {
        id: resourceProcess
        command: root.detailed
            ? ["python3", Quickshell.shellPath("scripts/widget-system-sample.py")].concat(root.gpuDemand > 0 ? ["--gpu"] : [])
            : ["cat", "/proc/loadavg", "/proc/meminfo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const newline = text.indexOf("\n");
                const firstLine = text.slice(0, newline);
                if (firstLine.startsWith("{")) {
                    const sample = JSON.parse(firstLine);
                    const before = root.cpuTicks;
                    const ticks = sample.cpu;
                    if (before && ticks && ticks[0] > before[0])
                        root.cpuUsed = Math.round(100 * (1 - (ticks[1] - before[1]) / (ticks[0] - before[0])));
                    root.cpuTicks = ticks;
                    root.cpuTemperature = sample.temperature ?? NaN;
                    root.gpuUsed = root.gpuDemand > 0 ? sample.gpu ?? NaN : NaN;
                    root.diskUsed = sample.disk ? Math.round(sample.disk[0] * 100 / sample.disk[1]) : NaN;
                    root.diskGiB = sample.disk ? sample.disk[0] / (1024 ** 3) : NaN;
                    root.diskTotalGiB = sample.disk ? sample.disk[1] / (1024 ** 3) : NaN;
                }
                const raw = firstLine.startsWith("{") ? text.slice(newline + 1) : text;
                const total = raw.match(/^MemTotal:\s+(\d+)/m);
                const available = raw.match(/^MemAvailable:\s+(\d+)/m);
                const load = raw.match(/^\d+(?:\.\d+)?/);
                if (total && available && load) {
                    root.memoryUsed = Math.round(Util.clamp(1 - Number(available[1]) / Number(total[1]), 0, 1) * 100);
                    root.memoryGiB = Math.max(0, Number(total[1]) - Number(available[1])) / (1024 * 1024);
                    root.loadAverage = load[0];
                }
            }
        }
    }

    Timer {
        interval: 900000
        repeat: true
        triggeredOnStart: true
        running: root.weatherDemand > 0 && !!root.coordinates
        onTriggered: root.refreshWeather()
    }

    Process {
        id: weatherProcess
        property string requestedLocation: ""
        command: ["curl", "--fail", "--silent", "--max-time", "8",
            "--get", "--data-urlencode", "latitude=" + requestedLocation.split(",")[0],
            "--data-urlencode", "longitude=" + requestedLocation.split(",")[1],
            "--data", "current=temperature_2m,apparent_temperature,weather_code",
            "--data", "hourly=temperature_2m,weather_code",
            "--data", "forecast_days=2", "--data", "timezone=auto", "https://api.open-meteo.com/v1/forecast"]
        stdout: StdioCollector {
            id: weatherOutput
        }
        onExited: (code) => {
            if (requestedLocation !== root.locationKey) {
                Qt.callLater(root.refreshWeather);
                return;
            }
            try {
                const data = code === 0 ? JSON.parse(weatherOutput.text) : null;
                const current = data && data.current;
                if (current && Number.isFinite(current.temperature_2m)) {
                    const condition = current.weather_code;
                    const label = condition === 0 ? "Clear" : condition <= 3 ? "Cloudy"
                        : condition <= 48 ? "Fog" : condition <= 67 ? "Rain"
                        : condition <= 77 ? "Snow" : condition <= 82 ? "Showers"
                        : condition <= 86 ? "Snow showers" : "Thunderstorms";
                    root.weatherError = "";
                    root.temperature = current.temperature_2m;
                    root.weatherCode = condition;
                    root.weatherCondition = label;
                    const dataHours = data.hourly;
                    const hours = dataHours?.time || [];
                    const first = Math.max(0, hours.findIndex(hour => hour >= current.time));
                    root.weather = {
                        desc: label,
                        current_feels_like: current.apparent_temperature,
                        forecast: [{ hourly: hours.slice(first, first + 15).map((hour, index) => ({
                            time: hour.slice(-5),
                            temp: dataHours.temperature_2m[first + index],
                            icon: root.iconFor(dataHours.weather_code[first + index])
                        })) }]
                    };
                    return;
                }
            } catch (error) {}
            root.weatherError = "Could not update the forecast";
        }
    }

    function iconFor(code) {
        return code < 0 ? "\uf0c2" : code === 0 ? "\uf185" : code <= 48 ? "\uf0c2"
            : code <= 67 ? "\uf043" : code <= 77 ? "\uf2dc" : code <= 82 ? "\uf043"
            : code <= 86 ? "\uf2dc" : "\uf0e7";
    }
}
