// Pictures of an app's windows, above its icon in the dock. They come when the mouse rests on the icon, follow it to the
// next one, and stay while the mouse is on them. A click goes to the window, and the cross or a middle click closes it
import QtQuick
import Quickshell
import Quickshell.Hyprland

Item {
    id: root
    required property var apps
    required property var items // the dock's apps
    required property var center // where the icon with a number sits
    property bool blocked: false
    property string pointed: "" // shown without the mouse
    property string app: "" // whose windows are shown
    property bool on: false
    property alias reach: reach // what takes the mouse: the pictures, and the way to them
    readonly property var windows: app ? apps.windowsOf(app).slice(0, 6) : []
    readonly property int place: items.indexOf(app)
    visible: card.opacity > 0 && windows.length > 0

    function point(app, index) {
        away.stop();
        soon.app = app;
        if (root.on)
            soon.triggered();
        else
            soon.restart();
    }
    function leave() {
        soon.stop();
        away.restart();
    }
    function hide() {
        soon.stop();
        away.stop();
        root.on = false;
    }
    onBlockedChanged: if (blocked) hide()
    onWindowsChanged: if (windows.length === 0) on = false
    onPointedChanged: pointed ? (app = pointed, on = true) : hide()

    Timer { // not while the mouse only passes by
        id: soon
        property string app
        interval: 350
        onTriggered: {
            if (root.blocked || root.apps.windowsOf(app).length === 0) {
                root.on = false;
                return;
            }
            root.app = app;
            root.on = true;
        }
    }
    Timer { // long enough to get from the icon to the pictures
        id: away
        interval: 220
        onTriggered: if (!inside.hovered && !over.hovered && !root.pointed) root.on = false
    }

    Item {
        id: reach
        x: card.x
        y: card.y
        width: card.width
        height: root.height - card.y
        HoverHandler {
            id: inside
            onHoveredChanged: hovered ? away.stop() : away.restart()
        }
    }
    Rectangle {
        id: card
        property real at: Math.max(10, Math.min(root.width - width - 10, root.center(Math.max(0, root.place)) - width / 2))
        x: at
        y: root.height - height - 10 + 8 * (1 - opacity)
        width: row.width + 20
        height: row.height + 20
        radius: 18
        color: "#cc000000" // like the dock, and glass like it
        border.width: 2
        border.color: "#38ffffff"
        opacity: root.on ? 1 : 0
        enabled: root.on
        HoverHandler {
            id: over
            onHoveredChanged: hovered ? away.stop() : away.restart()
        }
        Behavior on opacity {
            NumberAnimation {
                duration: 160
                easing.type: Easing.OutCubic
            }
        }
        Behavior on at {
            enabled: card.opacity > 0.5
            NumberAnimation {
                duration: 220
                easing.type: Easing.OutCubic
            }
        }

        Row {
            id: row
            x: 10
            y: 10
            spacing: 8
            Repeater {
                model: ScriptModel {
                    values: root.windows
                }
                Rectangle {
                    id: entry
                    required property var modelData
                    readonly property real most: root.windows.length > 4 ? 170 : 220
                    readonly property real tall: most * 0.58
                    readonly property real wide: Math.max(130, Math.min(most, tall * picture.ratio)) // narrow windows need less room
                    width: wide + 12
                    height: tall + 40
                    radius: 11
                    color: overEntry.hovered ? "#29ffffff" : "transparent"
                    HoverHandler {
                        id: overEntry
                    }
                    Text {
                        x: 10
                        y: 5
                        width: parent.width - (overEntry.hovered ? 40 : 20)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: entry.modelData.title || root.apps.name(root.app)
                        textFormat: Text.PlainText // apps choose their own titles
                        color: entry.modelData.activated ? "#ffffff" : "#b3ffffff"
                        font.family: "Noto Sans"
                        font.pixelSize: 12
                        font.bold: entry.modelData.activated
                    }
                    Item { // as large as fits, in the window's own shape
                        x: 6
                        y: 28
                        width: entry.wide
                        height: entry.tall
                        WindowPreview {
                            id: picture
                            readonly property real ratio: shape.width > 0 ? shape.width / shape.height : 1.72
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height * ratio)
                            height: width / ratio
                            apps: root.apps
                            address: `0x${entry.modelData.HyprlandToplevel?.address}`
                            appId: entry.modelData.appId
                            icon: false
                            capture: root.visible
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        onClicked: event => {
                            if (event.button === Qt.MiddleButton) {
                                entry.modelData.close();
                            } else {
                                root.hide();
                                root.apps.focus(entry.modelData);
                            }
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: 5
                        y: 4
                        width: 20
                        height: 20
                        radius: 10
                        visible: overEntry.hovered
                        color: overClose.containsMouse ? "#4dffffff" : "transparent"
                        Text {
                            anchors.centerIn: parent
                            text: "\u{f0156}"
                            color: "#ffffff"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: overClose
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: entry.modelData.close()
                        }
                    }
                }
            }
        }
    }
}
