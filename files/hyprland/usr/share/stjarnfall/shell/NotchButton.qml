// A button with an icon and a name in the open notch
import QtQuick

Rectangle {
    id: tile
    property string icon
    property string name
    property bool lit: false // white, to get attention
    signal pressed(var event)
    width: 100
    height: 68
    radius: 16
    color: lit ? "#ffffff" : area.containsMouse ? "#33ffffff" : "#1affffff"
    Behavior on color {
        ColorAnimation {
            duration: 180
        }
    }
    Text {
        width: parent.width
        horizontalAlignment: Text.AlignHCenter
        font.family: "Symbols Nerd Font"
        y: 13
        text: tile.icon
        font.pixelSize: 20
        color: tile.lit ? "#08080c" : "#ffffff"
    }
    Text {
        width: parent.width
        textFormat: Text.PlainText
        font.family: "Noto Sans"
        y: 41
        horizontalAlignment: Text.AlignHCenter
        text: tile.name
        font.pixelSize: 12
        color: tile.lit ? "#08080c" : "#bfffffff"
    }
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: event => tile.pressed(event)
    }
}
