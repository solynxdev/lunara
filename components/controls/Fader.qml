import "../.."

ValueSlider {
    to: 1
    step: 0
    formatValue: (amount) => Util.percent(amount) + "%"
    trackColor: Theme.surface2
    fillColor: Theme.accent

    implicitHeight: 20
    implicitWidth: 120
}
