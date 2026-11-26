import QtQuick
import QtQuick.Dialogs

FileDialog {
    property var targetScreen: null
    signal lyricsSelected(string path, string name)

    title: "Select lyrics"
    nameFilters: ["Lyrics (*.lrc *.txt *.yrc)"]
    function openPicker() { open(); }
    onAccepted: {
        const path = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
        lyricsSelected(path, path.split("/").pop());
    }
}
