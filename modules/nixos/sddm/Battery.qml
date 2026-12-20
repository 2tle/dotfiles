import QtQuick

// Read the configured battery capacity once per clock tick.
Item {
    width: 27
    height: 13
    visible: capacity.text.trim() !== ""
    function refresh() {
        // A new URL fragment refreshes the same local file without a second timer.
        capacity.textDocument.source = "file:///sys/class/power_supply/" + config.BatteryDevice + "/capacity#" + Date.now()
    }
    TextEdit {
        id: capacity
        visible: false
        readOnly: true
        textFormat: TextEdit.PlainText
    }
    Rectangle {
        width: 24
        height: 13
        radius: 4
        color: "transparent"
        border.color: "#ccffffff"
        Rectangle {
            x: 2
            y: 2
            radius: 2
            height: 9
            width: 20 * Number(capacity.text.trim()) / 100
            color: "white"
        }
    }
    Rectangle { x: 25; y: 4; width: 2; height: 5; radius: 1; color: "#ccffffff" }
}
