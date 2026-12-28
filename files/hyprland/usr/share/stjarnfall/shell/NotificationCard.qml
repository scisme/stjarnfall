// One notification: a picture or the app's icon, the title, the text and its buttons
import QtQuick
import Quickshell

Item {
    id: card
    required property var item
    required property var notifications
    property var now: null // the time, when it should say how old the notification is
    property int lines: 2 // of the text
    readonly property bool hovered: pointer.hovered
    signal opened
    implicitHeight: Math.max(text.y + text.height, 40) + 20

    function age(time: real): string {
        const minutes = Math.floor((now - time) / 60000);
        const then = new Date(time);
        return minutes < 1 ? "now" : minutes < 60 ? `${minutes} min` : then.toDateString() === now.toDateString() ? Qt.formatDateTime(then, "HH:mm")
            : then.toLocaleDateString(Qt.locale("en_GB"), "ddd d MMM");
    }

    HoverHandler {
        id: pointer
    }
    Rectangle {
        anchors.fill: parent
        radius: 16
        color: card.now ? (pointer.hovered ? "#29ffffff" : "#14ffffff") : pointer.hovered ? "#1affffff" : "transparent"
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: event => {
            const item = card.item; // it may be gone after this
            if (event.button === Qt.LeftButton) {
                card.opened();
                card.notifications.open(item);
            } else {
                card.notifications.remove([item]);
            }
        }
    }
    Image {
        id: picture
        x: 12
        y: 10
        width: 40
        height: 40
        sourceSize: Qt.size(80, 80)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        source: card.item?.picture || card.item?.icon || ""
        Text { // no picture at all
            anchors.centerIn: parent
            visible: picture.status === Image.Null || picture.status === Image.Error
            text: "\u{f009a}"
            color: "#ffffff"
            font.family: "Symbols Nerd Font"
            font.pixelSize: 24
        }
    }
    Column {
        id: text
        x: 64
        y: 10
        width: parent.width - x - 14
        spacing: 2
        Row {
            width: parent.width
            Text {
                width: parent.width - side.width
                elide: Text.ElideRight
                maximumLineCount: 1
                text: card.item?.title || card.item?.app || ""
                textFormat: Text.PlainText
                color: "#ffffff"
                font.family: "Noto Sans"
                font.pixelSize: 14
                font.bold: true
            }
            Item { // how old it is, or a cross under the mouse
                id: side
                width: Math.max(28, old.implicitWidth + 10)
                height: 20
                Text {
                    id: old
                    visible: !pointer.hovered
                    anchors.right: parent.right
                    text: card.now && card.item ? card.age(card.item.time) : ""
                    color: "#80ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 12
                }
                Text {
                    visible: pointer.hovered
                    anchors.right: parent.right
                    text: "\u{f0156}"
                    color: close.containsMouse ? "#ffffff" : "#99ffffff"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 16
                }
                MouseArea {
                    id: close
                    anchors.fill: parent
                    anchors.margins: -5
                    hoverEnabled: true
                    onClicked: card.notifications.remove([card.item])
                }
            }
        }
        Text {
            visible: text !== ""
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideRight
            maximumLineCount: card.lines
            text: card.item?.body ?? ""
            textFormat: Text.PlainText
            color: "#bfffffff"
            font.family: "Noto Sans"
            font.pixelSize: 13
        }
        Row {
            visible: answers.count > 0
            topPadding: 6
            spacing: 6
            Repeater {
                id: answers
                model: card.notifications.buttons(card.item)
                Rectangle {
                    id: answer
                    required property var modelData
                    width: Math.min(110, label.implicitWidth + 24)
                    height: 28
                    radius: 10
                    color: over.containsMouse ? "#4dffffff" : "#26ffffff"
                    Text {
                        id: label
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: answer.modelData?.text ?? ""
                        textFormat: Text.PlainText
                        color: "#ffffff"
                        font.family: "Noto Sans"
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: card.notifications.press(card.item, answer.modelData)
                    }
                }
            }
        }
    }
}
