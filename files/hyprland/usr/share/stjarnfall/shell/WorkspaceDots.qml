// The workspaces as dots on the left edge, above each other like the workspaces themselves. The long one is in use.
// A click on a dot goes there, and the wheel goes up and down. The tab grows into pictures of the workspaces, to switch or
// to drag windows between them: with Super+W or Super+Tab, or with a click on the dot in use
import QtQuick
import Quickshell
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var workspaces

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property var monitor: root.workspaces.monitors.find(m => m.name === modelData.name) ?? null
            readonly property var rows: root.workspaces.workspacesOn(monitor)
            readonly property bool open: root.workspaces.open && (monitor?.focused ?? false)
            property real opened: open ? 1 : 0 // how far it has grown, from 0 to 1
            Behavior on opened {
                NumberAnimation {
                    duration: window.open ? 420 : 300
                    easing.type: window.open ? Easing.OutQuint : Easing.InOutCubic
                }
            }
            screen: modelData
            color: "transparent"
            anchors {
                left: true
                top: true
                bottom: true
            }
            margins.left: -tab.beyond
            implicitWidth: 420 + tab.beyond // room for the pictures; only what is drawn takes clicks
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.namespace: "stjarnfall-workspaces"
            WlrLayershell.layer: open ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                item: tab
            }

            Notch {
                id: tab
                atLeft: true
                x: beyond
                beyond: 40
                glass: true
                glow: false
                tint: 0.8 // like the dock
                flare: 6
                anchors.verticalCenter: parent.verticalCenter
                property real hover: pointer.hovered && !window.open ? 1 : 0
                Behavior on hover {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }
                readonly property real restWidth: 15 + 3 * hover
                readonly property real restHeight: dots.height + 20
                corner: 8 + 14 * window.opened
                width: restWidth + (cards.width + 32 - restWidth) * window.opened
                height: restHeight + (cards.height + 32 - restHeight) * window.opened
                Behavior on height {
                    enabled: !window.open && window.opened === 0
                    NumberAnimation {
                        duration: 220
                        easing.type: Easing.OutCubic
                    }
                }
                focus: true
                Keys.onPressed: event => root.workspaces.press(event, window.monitor)
                HoverHandler {
                    id: pointer
                }
                WheelHandler {
                    property real turned: 0
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => { // one step for each notch of the wheel
                        turned += event.angleDelta.y;
                        if (Math.abs(turned) < 120)
                            return;
                        if (!window.open)
                            root.workspaces.stepRow(turned > 0 ? -1 : 1);
                        turned = 0;
                    }
                }

                MouseArea { // clicks between the workspaces do nothing when it's open
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                    onClicked: if (!window.open) root.workspaces.show()
                }
                Column {
                    id: dots
                    x: (tab.restWidth - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: Math.max(0, 1 - 3 * window.opened)
                    visible: opacity > 0
                    Repeater {
                        model: window.rows
                        Item {
                            id: dot
                            required property var modelData
                            readonly property bool here: modelData.name === window.monitor?.activeWorkspace.name
                            readonly property bool game: modelData.name === "game"
                            width: 14
                            height: mark.height + 8
                            Rectangle {
                                id: mark
                                anchors.centerIn: parent
                                width: 5
                                height: dot.here ? 18 : 5
                                radius: 2.5
                                color: "#ffffff"
                                opacity: dot.here ? 1 : overDot.containsMouse ? 0.8 : 0.4
                                visible: !dot.game
                                Behavior on height {
                                    NumberAnimation {
                                        duration: 220
                                        easing.type: Easing.OutCubic
                                    }
                                }
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 180
                                    }
                                }
                            }
                            Text { // games have a workspace of their own
                                visible: dot.game
                                anchors.centerIn: parent
                                text: "\u{f0297}"
                                color: "#ffffff"
                                opacity: mark.opacity
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 11
                            }
                            MouseArea {
                                id: overDot
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: dot.here ? root.workspaces.show() : root.workspaces.run(`hl.dsp.focus({ workspace = "${root.workspaces.key(dot.modelData)}" })`)
                            }
                        }
                    }
                }
                WorkspaceCards {
                    id: cards
                    x: 16
                    anchors.verticalCenter: parent.verticalCenter
                    workspaces: root.workspaces
                    apps: root.apps
                    monitor: window.monitor
                    over: dragging
                    showing: opacity > 0
                    enabled: window.open
                    opacity: Math.max(0, window.opened * 2 - 1)
                    visible: opacity > 0
                }
            }
            Item { // what is being dragged, on top of everything
                id: dragging
                anchors.fill: parent
                z: 1
            }
        }
    }

    // A click anywhere else puts the workspaces away
    PanelWindow {
        visible: root.workspaces.open
        screen: Quickshell.screens.find(s => s.name === root.workspaces.monitors.find(m => m.focused)?.name) ?? Quickshell.screens[0]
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
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: root.workspaces.open = false
        }
    }
}
