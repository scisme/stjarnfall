// The page with all notifications in the open notch, grouped by app
import QtQuick
import Quickshell

NotchPage {
    id: page
    required property var notifications
    required property var now
    signal done
    width: 440
    height: 42 + (notifications.list.length > 0 ? Math.min(list.contentHeight, 480) : 90)

    Text {
        x: 10
        height: 32
        verticalAlignment: Text.AlignVCenter
        text: "Notifications"
        color: "#ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 16
        font.bold: true
    }
    Row {
        anchors.right: parent.right
        height: 32
        spacing: 6
        Repeater {
            model: [{ name: "Silent", icon: page.notifications.silent ? "\u{f009b}" : "\u{f009a}", on: page.notifications.silent },
                { name: "Clear all", icon: "\u{f0156}", on: false }]
            Rectangle {
                id: button
                required property var modelData
                visible: modelData.name === "Silent" || page.notifications.list.length > 0
                width: row.width + 24
                height: 32
                radius: 11
                color: modelData.on ? "#ffffff" : over.containsMouse ? "#33ffffff" : "#1affffff"
                Row {
                    id: row
                    x: 12
                    height: parent.height
                    spacing: 7
                    Text {
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: button.modelData.icon
                        color: button.modelData.on ? "#08080c" : "#ffffff"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 15
                    }
                    Text {
                        height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        text: button.modelData.name
                        color: button.modelData.on ? "#08080c" : "#ffffff"
                        font.family: "Noto Sans"
                        font.pixelSize: 13
                    }
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (button.modelData.name === "Silent")
                            page.notifications.silent = !page.notifications.silent;
                        else
                            page.notifications.remove(page.notifications.list);
                    }
                }
            }
        }
    }
    Text {
        y: 42
        width: parent.width
        height: 90
        visible: page.notifications.list.length === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: "Nothing new"
        color: "#80ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 14
    }
    ListView {
        id: list
        y: 42
        width: parent.width
        height: parent.height - y
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 2000 // so it knows its real height
        model: page.visible ? page.notifications.rows : []

        delegate: Item {
            id: entry
            required property var modelData
            required property int index
            width: list.width
            height: modelData.head ? 34 : card.item ? card.implicitHeight + 6 : 0

            Item { // the app
                visible: entry.modelData.head === true
                width: parent.width
                height: 34
                Image {
                    x: 10
                    y: 11
                    width: 16
                    height: 16
                    sourceSize: Qt.size(32, 32)
                    source: entry.modelData.head ? entry.modelData.icon : ""
                    visible: source != ""
                }
                Text {
                    x: entry.modelData.icon ? 34 : 12
                    y: 9
                    width: parent.width - 80
                    elide: Text.ElideRight
                    text: entry.modelData.app
                    textFormat: Text.PlainText
                    color: "#99ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 13
                }
                Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    y: 10
                    text: "\u{f0156}"
                    color: clear.containsMouse ? "#ffffff" : "#66ffffff"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 16
                    MouseArea {
                        id: clear
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        onClicked: page.notifications.remove(page.notifications.list.filter(n => n.app === entry.modelData.app))
                    }
                }
            }
            NotificationCard {
                id: card
                visible: item !== null
                width: parent.width
                height: implicitHeight
                item: entry.modelData.head ? null : entry.modelData
                notifications: page.notifications
                now: page.now
                lines: 4
                onOpened: page.done()
            }
        }
    }
}
