// An icon with a short text under it, for a list that is empty
import QtQuick

Column {
    id: nothing
    property string icon
    property string text
    spacing: 6
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: nothing.icon
        color: "#66ffffff"
        font.family: "Symbols Nerd Font"
        font.pixelSize: 30
    }
    Text {
        anchors.horizontalCenter: parent.horizontalCenter
        text: nothing.text
        textFormat: Text.PlainText
        color: "#80ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 14
    }
}
