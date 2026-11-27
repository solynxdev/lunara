import QtQuick

Text {
    text: [
        "###",
        " ##",
        " ##    ## ##  ## ##   ###   ## ##   ###",
        " ##    ## ##  ### #      #  ### #      #",
        " ##    ## ##  ##  #   ####  ##      ####",
        " ##    ## ##  ##  #  ##  #  ##     ##  #",
        "  ###   ###   ##  #   ####  ##      ####"
    ].join("\n")
    font.family: "monospace"
    font.pixelSize: 16
    textFormat: Text.PlainText
    color: "#c5f4dc"
}
