import QtQuick

Text {
    property int availableWidth: 480

    text: [
        "$$\\",
        "$$ |",
        "$$ |$$\\   $$\\ $$$$$$$\\   $$$$$$\\   $$$$$$\\  $$$$$$\\",
        "$$ |$$ |  $$ |$$  __$$\\  \\____$$\\ $$  __$$\\ \\____$$\\",
        "$$ |$$ |  $$ |$$ |  $$ | $$$$$$$ |$$ |  \\__|$$$$$$$ |",
        "$$ |$$ |  $$ |$$ |  $$ |$$  __$$ |$$ |     $$  __$$ |",
        "$$ |\\$$$$$$  |$$ |  $$ |\\$$$$$$$ |$$ |     \\$$$$$$$ |",
        "\\__| \\______/ \\__|  \\__| \\_______|\\__|      \\_______|"
    ].join("\n")
    font.family: "JetBrainsMono Nerd Font"
    font.weight: Font.DemiBold
    font.pixelSize: Math.min(16, Math.max(1, Math.floor(availableWidth / (52 * 0.61))))
    textFormat: Text.PlainText
    color: "#c5f4dc"
}
