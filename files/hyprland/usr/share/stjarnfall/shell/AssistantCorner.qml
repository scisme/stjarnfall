// The assistant's star in the bottom left corner. A click or Super+A lets it grow into the assistant
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var assistant
    required property var herdr
    property bool open: false
    property var onScreen: null

    function toggle(screen) {
        root.onScreen = screen;
        root.open = !root.open;
    }

    Connections {
        target: root.assistant
        function onWanted() {
            if (!root.open)
                root.toggle(Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]);
        }
    }
    Connections {
        target: root.herdr
        function onShown() {
            root.open = false;
        }
    }
    IpcHandler {
        target: "corner"
        function toggle(): void {
            root.toggle(Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]);
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property bool open: root.open && root.onScreen?.name === modelData.name
            onOpenChanged: if (open) page.start()
            screen: modelData
            color: "transparent"
            anchors {
                bottom: true
                left: true
            }
            implicitWidth: 640 // room for the open corner and its shadow; only what is drawn takes clicks
            implicitHeight: 640
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "stjarnfall-corner"
            WlrLayershell.layer: open ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.keyboardFocus: open && !root.assistant.aside ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                item: root.assistant.aside ? null : shape
            }

            Corner {
                id: shape
                visible: !root.assistant.aside // out of the way while the assistant looks at the screen
                property real opened: window.open ? 1 : 0
                Behavior on opened {
                    NumberAnimation {
                        duration: window.open ? 480 : 340
                        easing.type: window.open ? Easing.OutQuint : Easing.InOutCubic
                    }
                }
                property real hover: touch.containsMouse && !window.open ? 1 : 0
                Behavior on hover {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
                property real pageHeight: page.height + 40
                Behavior on pageHeight {
                    enabled: window.open
                    NumberAnimation {
                        duration: 480
                        easing.type: Easing.OutQuint
                    }
                }
                readonly property string news: root.assistant.installing || (root.assistant.running.length ? "Looking something up in the background" : root.herdr.summary) // shown under the mouse
                readonly property real agentsWidth: root.herdr.agents.length > 0 ? herd.width + 10 : 0
                readonly property real restWidth: 46 + agentsWidth + (news ? caption.implicitWidth + 14 : 4) * hover
                readonly property real restHeight: 40 + 4 * hover
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                width: restWidth + (page.width + 40 - restWidth) * opened
                height: restHeight + (pageHeight - restHeight) * opened
                corner: 16 + 12 * opened
                Keys.onEscapePressed: root.open = false

                MouseArea { // keeps clicks between the controls from closing it, and opens it when closed
                    id: touch
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (!window.open) root.toggle(window.modelData)
                }
                Image {
                    x: 12 + (shape.news ? 0 : 2 * shape.hover)
                    y: parent.height - (shape.restHeight + height) / 2 + 1
                    width: 20
                    height: 20
                    sourceSize: Qt.size(40, 40)
                    source: "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg"
                    opacity: Math.max(0, 1 - 3 * shape.opened) * (root.assistant.usable ? 1 : 0.5)
                }
                Row { // the agents in Herdr: how many are in the state that matters most
                    id: herd
                    x: 42
                    y: parent.height - (shape.restHeight + height) / 2
                    spacing: 5
                    visible: root.herdr.agents.length > 0
                    opacity: Math.max(0, 1 - 3 * shape.opened)
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f06a9}"
                        color: root.herdr.looks[root.herdr.most].color
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 18
                    }
                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.herdr.count
                        color: root.herdr.looks[root.herdr.most].color
                        font.family: "Noto Sans"
                        font.pixelSize: 13
                        font.bold: true
                    }
                }
                Text {
                    id: caption
                    x: 44 + shape.agentsWidth
                    y: parent.height - (shape.restHeight + height) / 2
                    opacity: shape.hover * Math.max(0, 1 - 3 * shape.opened)
                    text: shape.news
                    color: "#ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 13
                }
                Rectangle { // how much of the model is installed
                    visible: root.assistant.install === "installing" && !root.assistant.usable
                    opacity: 1 - shape.opened
                    x: 10
                    y: parent.height - 6
                    width: (shape.restWidth - 20) * root.assistant.progress
                    height: 2
                    radius: 1
                    color: "#ffffff"
                }
                AssistantPage {
                    id: page
                    current: window.open
                    assistant: root.assistant
                    herdr: root.herdr
                    anchors.horizontalCenter: undefined
                    x: 20
                    y: parent.height - height - 20
                }
            }
        }
    }

    // A click anywhere else closes it
    PanelWindow {
        visible: root.open
        screen: root.onScreen ?? Quickshell.screens[0]
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        WlrLayershell.namespace: "stjarnfall-outside"
        WlrLayershell.layer: WlrLayer.Top
        mask: root.assistant.aside ? nothing : null // the assistant clicks through it
        Region {
            id: nothing
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.open = false
        }
    }
}
