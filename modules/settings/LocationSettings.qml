import "../.."
import Quickshell.Io
import QtQuick
import QtQuick.Layouts

Column {
    id: root

    spacing: Theme.spaceXSmall
    property var editor: null
    property var results: []
    property var queuedSearch: null
    property string status: ""

    function findWeatherLocation(automatic) {
        const query = citySearch.text.trim();
        if (!automatic && query.length < 2)
            return;
        if (locationProcess.running) {
            queuedSearch = { automatic, query };
            return;
        }
        locationProcess.automatic = automatic;
        locationProcess.query = query;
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
        const values = { weatherLocation: latitude + "," + longitude, weatherLabel: city };
        if (editor)
            editor.changeValues(values);
        else
            Config.setEditorValues(values);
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
            const next = root.queuedSearch;
            const query = citySearch.text.trim();
            root.queuedSearch = null;
            if (next || query !== locationProcess.query) {
                root.status = "";
                if (next && (next.automatic || next.query === query))
                    Qt.callLater(() => root.findWeatherLocation(next.automatic));
                return;
            }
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
        text: (root.editor ? root.editor.value("weatherLabel") : Config.weatherLabel) || "Weather location"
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
            onTextEdited: {
                root.results = [];
                if (!locationProcess.running)
                    root.status = "";
            }
        }
        CanvasButton {
            glyph: "\uf002"
            Accessible.name: "Search for a city"
            enabled: citySearch.text.trim().length >= 2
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
