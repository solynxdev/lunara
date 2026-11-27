import "../.."
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Column {
    id: root

    spacing: Theme.spaceXSmall
    property var results: []
    property string status: ""

    function findWeatherLocation(automatic) {
        if (locationProcess.running || (!automatic && citySearch.text.trim().length < 2))
            return;
        locationProcess.automatic = automatic;
        locationProcess.query = citySearch.text.trim();
        root.results = [];
        root.status = automatic ? "Detecting location…" : "Searching…";
        locationProcess.running = true;
    }

    function chooseWeatherLocation(place) {
        const latitude = Number(place.latitude);
        const longitude = Number(place.longitude);
        const city = place.name || place.city;
        if (!city || !Number.isFinite(latitude) || !Number.isFinite(longitude)
                || Math.abs(latitude) > 90 || Math.abs(longitude) > 180) {
            root.status = "Location unavailable";
            return;
        }
        Config.setEditorValues({
            weatherLocation: latitude + "," + longitude,
            weatherLabel: city
        });
        root.results = [];
        root.status = "";
        citySearch.text = "";
        Qt.callLater(CanvasData.refreshWeather);
    }

    Process {
        id: locationProcess
        property bool automatic: false
        property string query: ""
        command: ["curl", "--fail", "--silent", "--max-time", "6"].concat(automatic
            ? ["https://ipapi.co/json/"]
            : ["--get", "--data-urlencode", "name=" + query, "--data", "count=5",
                "https://geocoding-api.open-meteo.com/v1/search"])
        stdout: StdioCollector { id: locationOutput }

        onExited: (code) => {
            if (code !== 0) {
                root.status = "Could not look up a location";
                return;
            }
            try {
                const response = JSON.parse(locationOutput.text);
                if (automatic) {
                    root.chooseWeatherLocation(response);
                } else {
                    root.results = response.results || [];
                    root.status = root.results.length ? "" : "No matching cities";
                }
            } catch (error) {
                root.status = "Could not look up a location";
            }
        }
    }

    Text {
        width: parent.width
        text: Config.weatherLabel || "Weather location"
        color: Theme.m3OnSurface
        font.family: Theme.font
        font.pixelSize: Theme.labelSize
        elide: Text.ElideRight
    }

    RowLayout {
        width: parent.width
        spacing: Theme.spaceXSmall

        SurfaceInput {
            id: citySearch
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            placeholderText: "Search for a city"
            onAccepted: root.findWeatherLocation(false)
        }
        CanvasButton {
            glyph: "\uf002"
            Accessible.name: "Search for a city"
            enabled: !locationProcess.running && citySearch.text.trim().length >= 2
            onClicked: root.findWeatherLocation(false)
        }
        CanvasButton {
            glyph: "\uf05b"
            Accessible.name: "Auto-detect using your internet connection"
            enabled: !locationProcess.running
            onClicked: root.findWeatherLocation(true)
        }
    }

    Text {
        visible: text !== ""
        text: root.status || (CanvasData.weatherLoading ? "Updating forecast…" : CanvasData.weatherError)
        color: Theme.m3OnSurfaceVariant
        font.family: Theme.font
        font.pixelSize: Theme.captionSize
    }

    Repeater {
        model: root.results
        delegate: CanvasButton {
            required property var modelData
            width: root.width
            quiet: true
            text: [modelData.name, modelData.admin1, modelData.country].filter(Boolean).join(", ")
            onClicked: root.chooseWeatherLocation(modelData)
        }
    }
}
