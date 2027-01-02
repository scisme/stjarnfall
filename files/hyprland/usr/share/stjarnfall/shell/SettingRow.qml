// A line in a settings page: a name, and at the right a switch, a value with arrows, or a mark that it is chosen
import QtQuick

Rectangle {
    id: row
    property string icon: ""
    property string name
    property string detail: ""
    property var on: null // a switch when it's true or false
    property bool chosen: false
    property bool more: false // it opens a page
    property var steps: [] // values to step through, as { text, value }
    property var value
    signal clicked
    signal stepped(var value)
    readonly property int place: steps.findIndex(s => s.value === value)
    width: parent?.width ?? 0
    height: 36
    radius: 11
    color: over.containsMouse && steps.length === 0 ? "#29ffffff" : chosen ? "#1affffff" : "transparent"

    component Label: Text {
        height: row.height
        verticalAlignment: Text.AlignVCenter
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: "#ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 13
    }
    component Glyph: Label {
        font.family: "Symbols Nerd Font"
        font.pixelSize: 17
    }

    Glyph {
        x: 10
        text: row.icon
    }
    Label {
        x: row.icon ? 42 : 10
        width: right.x - x - 8
        text: row.name
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        onClicked: row.clicked()
    }
    Row {
        id: right
        anchors.right: parent.right
        anchors.rightMargin: row.steps.length > 0 ? 2 : 12
        height: parent.height
        spacing: 6
        Label {
            visible: text !== ""
            text: row.detail
            color: "#99ffffff"
            font.pixelSize: 12
        }
        Glyph {
            visible: row.chosen || row.more
            text: row.more ? "\u{f0142}" : "\u{f012c}"
            color: row.more ? "#99ffffff" : "#ffffff"
        }
        Rectangle {
            visible: row.on !== null
            anchors.verticalCenter: parent.verticalCenter
            width: 38
            height: 22
            radius: 11
            color: row.on ? "#ffffff" : "#33ffffff"
            Rectangle {
                x: row.on ? 19 : 3
                y: 3
                width: 16
                height: 16
                radius: 8
                color: row.on ? "#08080c" : "#ffffff"
                Behavior on x {
                    NumberAnimation {
                        duration: 160
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        Repeater {
            model: row.steps.length > 0 ? 3 : 0
            Rectangle {
                id: step
                required property int index
                readonly property int to: row.place + index - 1
                readonly property bool usable: index !== 1 && to >= 0 && to < row.steps.length
                anchors.verticalCenter: parent.verticalCenter
                width: index === 1 ? 84 : 30
                height: 30
                radius: 10
                color: usable && overStep.containsMouse ? "#33ffffff" : index === 1 ? "transparent" : "#1affffff"
                opacity: index === 1 || usable ? 1 : 0.35
                Label {
                    anchors.centerIn: parent
                    text: step.index === 1 ? row.steps[row.place]?.text ?? "" : step.index === 0 ? "\u{f0374}" : "\u{f0415}"
                    font.family: step.index === 1 ? "Noto Sans" : "Symbols Nerd Font"
                    font.pixelSize: step.index === 1 ? 13 : 15
                }
                MouseArea {
                    id: overStep
                    anchors.fill: parent
                    enabled: step.usable
                    hoverEnabled: true
                    onClicked: row.stepped(row.steps[step.to].value)
                }
            }
        }
    }
}
