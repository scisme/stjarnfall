// The workspaces in use, side by side with live pictures of their windows.
// Click a window or workspace to go there, drag a window to move it, middle-click to close it
import QtQuick
import Quickshell

Item {
    id: root
    required property var apps
    required property var workspaces
    required property var monitor
    property bool showing: false
    property string dropTarget: ""
    required property Item over // where a dragged window is drawn, so it can leave the dock
    readonly property var shell: workspaces
    readonly property var shown: workspaces.workspacesOn(monitor)
    readonly property real screenWidth: monitor ? monitor.width / monitor.scale : 1920
    // Smaller when there are many, so they always fit
    readonly property real scaling: Math.min(0.12, (screenWidth - 200) / Math.max(1, shown.length) / screenWidth)
    width: row.width
    height: row.height

    function cardAt(x, y) {
        const inside = item => {
            const p = item.mapFromItem(root, x, y);
            return p.x >= 0 && p.y >= 0 && p.x <= item.width && p.y <= item.height;
        };
        for (let i = 0; i < cards.count; i++) {
            if (inside(cards.itemAt(i)))
                return cards.itemAt(i).target;
        }
        return inside(fresh) ? "emptynm" : "";
    }

    Row {
        id: row
        spacing: 10

        Repeater {
            id: cards
            model: root.shown

            Rectangle {
                id: card
                required property var modelData
                readonly property string target: shell.key(modelData)
                readonly property var reserved: root.monitor?.reserved ?? [0, 0, 0, 0]
                readonly property real areaWidth: root.monitor.width / root.monitor.scale - reserved[0] - reserved[2]
                readonly property real areaHeight: root.monitor.height / root.monitor.scale - reserved[1] - reserved[3]
                readonly property bool dropHere: root.dropTarget === target

                width: Math.round(areaWidth * root.scaling)
                height: Math.round(areaHeight * root.scaling)
                radius: 12
                color: dropHere ? "#40ffffff" : cardMouse.containsMouse ? "#29ffffff" : "#14ffffff"
                border.width: shell.selected === target || dropHere ? 2 : 0
                border.color: "#ffffff"

                MouseArea {
                    id: cardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: shell.goTo(card.target)
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: 3
                    clip: true

                    Repeater {
                        model: shell.clients.filter(c => c.workspace === card.modelData.name)

                        WindowPreview {
                            id: preview
                            required property var modelData
                            readonly property real ratio: parent.width / card.areaWidth
                            apps: root.apps
                            address: modelData.address
                            appId: modelData.appId
                            capture: root.showing
                            x: modelData.fullscreen ? 0 : (modelData.at[0] - root.monitor.x - card.reserved[0]) * ratio
                            y: modelData.fullscreen ? 0 : (modelData.at[1] - root.monitor.y - card.reserved[1]) * ratio
                            width: modelData.fullscreen ? parent.width : modelData.size[0] * ratio
                            height: modelData.fullscreen ? parent.height : modelData.size[1] * ratio
                            opacity: shell.dragged?.address === address ? 0.25 : 1
                            border.color: mouse.containsMouse ? "#ccffffff" : "#33ffffff"

                            MouseArea {
                                id: mouse
                                property point start
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                onPressed: event => start = Qt.point(event.x, event.y)
                                onPositionChanged: event => {
                                    if (!(event.buttons & Qt.LeftButton))
                                        return;
                                    if (!shell.dragged && Math.hypot(event.x - start.x, event.y - start.y) < 8)
                                        return;
                                    ghost.width = preview.width;
                                    ghost.height = preview.height;
                                    shell.dragged = preview.modelData;
                                    const free = mapToItem(root.over, event.x, event.y);
                                    ghost.x = free.x - start.x;
                                    ghost.y = free.y - start.y;
                                    const at = mapToItem(root, event.x, event.y);
                                    root.dropTarget = root.cardAt(at.x, at.y);
                                }
                                onReleased: event => {
                                    const address = preview.modelData.address;
                                    if (event.button === Qt.MiddleButton) {
                                        shell.run(`hl.dsp.window.close({ window = "address:${address}" })`);
                                    } else if (shell.dragged) {
                                        const to = root.dropTarget;
                                        shell.dragged = null;
                                        root.dropTarget = "";
                                        if (to && to !== card.target)
                                            shell.run(`hl.dsp.window.move({ workspace = "${to}", window = "address:${address}", follow = false })`);
                                        shell.refresh();
                                    } else {
                                        shell.closeThen(`hl.dsp.focus({ window = "address:${address}" })`);
                                    }
                                }
                                onCanceled: {
                                    shell.dragged = null;
                                    root.dropTarget = "";
                                }
                            }
                        }
                    }
                }
            }
        }

        Rectangle { // a new workspace: click it, or drop a window on it
            id: fresh
            readonly property bool dropHere: root.dropTarget === "emptynm"
            width: 72
            height: cards.count > 0 ? cards.itemAt(0)?.height ?? 0 : 0
            radius: 12
            color: dropHere ? "#40ffffff" : freshMouse.containsMouse ? "#29ffffff" : "#14ffffff"
            border.width: dropHere ? 2 : 0
            border.color: "#ffffff"
            Text {
                anchors.centerIn: parent
                text: "\u{f0415}"
                color: "#ccffffff"
                font.family: "Symbols Nerd Font"
                font.pixelSize: 24
            }
            MouseArea {
                id: freshMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: shell.goTo("emptynm")
            }
        }
    }

    WindowPreview {
        id: ghost
        parent: root.over
        visible: shell.dragged !== null && root.showing
        apps: root.apps
        address: shell.dragged?.address ?? ""
        appId: shell.dragged?.appId ?? ""
        capture: visible
        border.color: "#ffffff"
    }
}
