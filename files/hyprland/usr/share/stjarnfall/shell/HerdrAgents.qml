// The coding agents that run in Herdr, in the assistant's page. A click on one goes to its terminal.
// During a conversation the list folds into one line, until that is clicked
import QtQuick

Column {
    id: list
    required property var herdr
    required property bool talking
    property var unfolded: null // what the user chose, or null
    property int picked: -1 // with the arrow keys
    readonly property bool whole: unfolded ?? !talking
    readonly property int rows: Math.min(6, herdr.agents.length) // the rest is in Herdr itself
    onRowsChanged: picked = Math.min(picked, rows - 1)
    onWholeChanged: picked = -1
    onTalkingChanged: unfolded = null
    visible: herdr.agents.length > 0
    spacing: 2

    function move(by) {
        list.picked = Math.max(-1, Math.min(list.rows - 1, list.picked + by));
    }

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText // agents choose their own titles
        font.family: "Noto Sans"
        font.pixelSize: 13
        elide: Text.ElideRight
        maximumLineCount: 1
    }
    component Glyph: Text {
        font.family: "Symbols Nerd Font"
        font.pixelSize: 17
    }

    Rectangle {
        width: parent.width
        height: 32
        radius: 11
        color: overHead.containsMouse ? "#1affffff" : "transparent"
        Glyph {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            text: "\u{f06a9}"
            color: list.herdr.looks[list.herdr.most].color
        }
        Label {
            x: 38
            anchors.verticalCenter: parent.verticalCenter
            text: list.herdr.summary
            color: list.herdr.looks[list.herdr.most].color
        }
        Glyph {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: list.whole ? "\u{f0140}" : "\u{f0142}"
            color: "#99ffffff"
        }
        MouseArea {
            id: overHead
            anchors.fill: parent
            hoverEnabled: true
            onClicked: list.unfolded = !list.whole
        }
    }
    Label { // why the last click didn't work
        visible: list.whole && text !== ""
        x: 10
        width: parent.width - 20
        bottomPadding: 4
        wrapMode: Text.Wrap
        maximumLineCount: 3
        text: list.herdr.message
        color: "#ff8fa3"
    }
    Repeater {
        // By place and not by agent, so nothing flickers when only a status changes
        model: list.whole ? list.rows : 0
        Rectangle {
            id: row
            required property int index
            readonly property var agent: list.herdr.agents[index] ?? { name: "", title: "", place: "", label: "", status: "unknown" }
            readonly property var look: list.herdr.looks[agent.status]
            width: list.width
            height: 46
            radius: 11
            color: over.containsMouse ? "#24ffffff" : list.picked === index ? "#33ffffff" : "#0fffffff"
            Glyph {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: row.look.icon
                color: row.look.color
            }
            Label {
                x: 38
                y: 5
                width: parent.width - x - status.width - 24
                text: row.agent.name
                font.bold: row.agent.status === "blocked"
            }
            Label {
                id: status
                anchors.right: parent.right
                anchors.rightMargin: 12
                y: 6
                width: Math.min(implicitWidth, 170)
                text: row.agent.label || row.look.text
                color: row.look.color
                font.pixelSize: 12
            }
            Label {
                x: 38
                y: 25
                width: parent.width - x - 12
                text: [row.agent.place, row.agent.title].filter(t => t).join("  ·  ")
                color: "#80ffffff"
                font.pixelSize: 12
            }
            MouseArea {
                id: over
                anchors.fill: parent
                hoverEnabled: true
                onClicked: list.herdr.show(row.agent)
            }
        }
    }
    Label {
        visible: list.whole && list.herdr.agents.length > list.rows
        x: 38
        topPadding: 4
        text: `${list.herdr.agents.length - list.rows} more in Herdr`
        color: "#80ffffff"
        font.pixelSize: 12
    }
}
