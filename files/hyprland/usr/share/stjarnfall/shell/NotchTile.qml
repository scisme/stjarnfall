// A switch in the open notch: a round icon that turns something on and off, and a name that can open more.
// Without a name it's a small square button
import QtQuick

Rectangle {
    id: tile
    property string icon
    property string name: ""
    property string detail: "" // how it is now
    property bool on: false
    property bool more: false // the name opens a page, so only the icon switches
    signal switched
    signal opened
    height: 56
    radius: 20
    color: area.containsMouse ? "#26ffffff" : "#14ffffff"
    Behavior on color {
        ColorAnimation {
            duration: 180
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: tile.more ? tile.opened() : tile.switched()
    }
    Rectangle {
        id: circle
        x: tile.name ? 8 : (tile.width - width) / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        radius: 20
        color: tile.on ? "#ffffff" : !tile.name ? "transparent" : press.containsMouse ? "#40ffffff" : "#1fffffff"
        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }
        Text {
            anchors.centerIn: parent
            text: tile.icon
            color: tile.on ? "#08080c" : "#ffffff"
            font.family: "Symbols Nerd Font"
            font.pixelSize: 19
        }
        MouseArea {
            id: press
            anchors.fill: parent
            enabled: tile.more
            hoverEnabled: true
            onClicked: tile.switched()
        }
    }
    Column {
        visible: tile.name !== ""
        x: 58
        width: parent.width - x - 10
        anchors.verticalCenter: parent.verticalCenter
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: tile.name
            textFormat: Text.PlainText
            color: "#ffffff"
            font.family: "Noto Sans"
            font.pixelSize: 14
            font.bold: true
        }
        Text {
            width: parent.width
            elide: Text.ElideRight
            text: tile.detail
            textFormat: Text.PlainText
            color: "#99ffffff"
            font.family: "Noto Sans"
            font.pixelSize: 12
        }
    }
}
