// A button in the assistant's page
import QtQuick

Rectangle {
    id: button
    property string text
    property bool strong: false
    property bool picked: false
    signal clicked
    width: caption.implicitWidth + 32
    height: 34
    radius: 11
    color: strong ? (over.containsMouse ? "#ffffff" : "#e6ffffff") : over.containsMouse ? "#33ffffff" : "#1affffff"
    border.width: picked ? 2 : 0
    border.color: strong ? "#8c9fb4ff" : "#b3ffffff"
    Text {
        id: caption
        anchors.centerIn: parent
        text: button.text
        textFormat: Text.PlainText
        color: button.strong ? "#08080c" : "#ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 14
    }
    MouseArea {
        id: over
        anchors.fill: parent
        hoverEnabled: true
        onClicked: button.clicked()
    }
}
