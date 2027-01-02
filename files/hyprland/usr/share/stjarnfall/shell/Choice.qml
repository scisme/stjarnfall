// A few options next to each other, in rows when there are many
import QtQuick

Grid {
    id: choice
    property var options: [] // { text, value }
    property var value
    signal chosen(var value)
    width: parent?.width ?? 0
    spacing: 4
    columns: Math.max(1, Math.min(options.length, 5))
    Repeater {
        model: choice.options
        Rectangle {
            id: option
            required property var modelData
            readonly property bool on: modelData.value === choice.value
            width: (choice.width - choice.spacing * (choice.columns - 1)) / choice.columns
            height: 32
            radius: 11
            color: on ? "#ffffff" : over.containsMouse ? "#33ffffff" : "#1affffff"
            Text {
                anchors.centerIn: parent
                text: option.modelData.text
                textFormat: Text.PlainText
                color: option.on ? "#08080c" : "#ffffff"
                font.family: "Noto Sans"
                font.pixelSize: 13
            }
            MouseArea {
                id: over
                anchors.fill: parent
                hoverEnabled: true
                onClicked: if (!option.on) choice.chosen(option.modelData.value)
            }
        }
    }
}
