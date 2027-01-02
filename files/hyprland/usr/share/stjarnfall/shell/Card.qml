// A part of a settings page, with a title
import QtQuick

Rectangle {
    id: card
    property string title: ""
    default property alias content: inside.data
    height: inside.height + 20
    radius: 16
    color: "#14ffffff"
    Column {
        id: inside
        x: 12
        y: 10
        width: parent.width - 24
        spacing: 8
        Text {
            visible: text !== ""
            text: card.title
            color: "#ffffff"
            font.family: "Noto Sans"
            font.pixelSize: 13
            font.bold: true
        }
    }
}
