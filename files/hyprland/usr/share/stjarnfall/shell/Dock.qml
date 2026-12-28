// The dock, a strip across the bottom of the screen: one icon per app, with a dot under the ones that are open
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var startMenu
    property string menuFor: "" // app whose right-click menu is open
    property real menuX: 0
    property var menuScreen: null

    readonly property real iconSize: 42
    readonly property real cell: 52
    readonly property real gap: 17 // width of the dividing line and its space
    readonly property var items: ["start", ...apps.pinned, ...(apps.others.length > 0 ? ["|"] : []), ...apps.others]

    IpcHandler {
        target: "dock"
        function press(id: string): void {
            root.apps.press(id);
        }
        function keep(id: string, yes: bool): void {
            root.apps.keep(id, yes);
        }
        function state(): string {
            return root.items.map(id => `${id}:${id === "start" || id === "|" ? "" : root.apps.windowsOf(id).length}`).join(" ");
        }
        function menu(id: string): void {
            root.menuScreen = Quickshell.screens[0];
            root.menuX = root.menuScreen.width / 2;
            root.menuFor = root.menuFor === id ? "" : id;
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            screen: modelData
            color: "transparent"
            anchors {
                bottom: true
                left: true
                right: true
            }
            implicitHeight: 150 // room above the dock for names and larger icons
            exclusiveZone: panel.height
            WlrLayershell.namespace: "dock"
            WlrLayershell.layer: WlrLayer.Top
            mask: Region {
                item: panel
                Region {
                    item: hit
                }
            }

            EdgeGlass {
                atBottom: true
                thickness: panel.height
            }

            // Where each icon sits when nothing is enlarged, so the icons don't chase the mouse
            readonly property real restWidth: root.items.reduce((sum, id) => sum + (id === "|" ? root.gap : root.cell), 0)
            function restCenter(index) {
                let x = (width - restWidth) / 2;
                for (let i = 0; i < index; i++)
                    x += root.items[i] === "|" ? root.gap : root.cell;
                return x + (root.items[index] === "|" ? root.gap : root.cell) / 2;
            }

            Item {
                id: panel
                anchors.bottom: parent.bottom
                width: parent.width
                height: 58
            }

            Item { // contains the icons, otherwise they would hide the mouse from the hover handler
                id: hit
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: row.width + 14
                height: panel.height + (hover.hovered ? 16 : 0)

                HoverHandler {
                    id: hover
                }

                Row {
                    id: row
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    height: panel.height

                    Repeater {
                        model: ScriptModel {
                            values: root.items
                        }

                        Item {
                            id: slot
                            required property string modelData
                            required property int index
                            readonly property bool line: modelData === "|"
                            readonly property bool start: modelData === "start"
                            readonly property int open: line || start ? 0 : root.apps.windowsOf(modelData).length
                            readonly property bool starting: open === 0 && root.apps.starting[modelData] === true
                            // Icons near the mouse grow, most of all the one under it
                            readonly property real near: {
                                if (line || !hover.hovered || root.menuFor !== "")
                                    return 0;
                                const away = Math.abs(hit.x + hover.point.position.x - window.restCenter(index)) / (root.cell * 2);
                                return away >= 1 ? 0 : (1 + Math.cos(Math.PI * away)) / 2;
                            }
                            property real zoom: 1 + 0.32 * near
                            Behavior on zoom {
                                NumberAnimation {
                                    duration: 110
                                    easing.type: Easing.OutQuad
                                }
                            }
                            width: line ? root.gap : root.cell + root.iconSize * (zoom - 1)
                            height: parent.height

                            Rectangle {
                                visible: slot.line
                                anchors.centerIn: parent
                                width: 1
                                height: 36
                                color: "#40ffffff"
                            }
                            Image {
                                id: icon
                                visible: !slot.line
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10
                                width: root.iconSize * slot.zoom
                                height: width
                                sourceSize: Qt.size(128, 128)
                                smooth: true
                                mipmap: true
                                fillMode: Image.PreserveAspectFit
                                source: slot.line ? "" : slot.start
                                    ? "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg" : root.apps.icon(slot.modelData)

                                // A slow fade in and out while the app is starting
                                SequentialAnimation on opacity {
                                    running: slot.starting
                                    loops: Animation.Infinite
                                    alwaysRunToEnd: true
                                    NumberAnimation {
                                        to: 0.45
                                        duration: 450
                                        easing.type: Easing.InOutSine
                                    }
                                    NumberAnimation {
                                        to: 1
                                        duration: 450
                                        easing.type: Easing.InOutSine
                                    }
                                }
                            }
                            Rectangle { // the dot under open apps
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 4
                                width: 4
                                height: 4
                                radius: 2
                                color: "#ffffff"
                                opacity: slot.open > 0 ? 0.9 : 0
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 200
                                    }
                                }
                            }
                            Rectangle { // name of the app under the mouse
                                visible: mouse.containsMouse && root.menuFor === "" && !root.startMenu.open
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: icon.top
                                anchors.bottomMargin: 10
                                width: title.implicitWidth + 20
                                height: 28
                                radius: 10
                                color: "#d908080c"
                                border.width: 1
                                border.color: "#33ffffff"
                                Text {
                                    id: title
                                    anchors.centerIn: parent
                                    text: slot.start ? "Start" : slot.line ? "" : root.apps.name(slot.modelData).slice(0, 50)
                                    textFormat: Text.PlainText
                                    color: "#ffffff"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 13
                                }
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                anchors.topMargin: -16
                                enabled: !slot.line
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: event => {
                                    if (slot.start) {
                                        root.startMenu.toggle(window.screen, slot.mapToItem(null, slot.width / 2, 0).x);
                                    } else if (event.button === Qt.RightButton) {
                                        root.menuScreen = window.screen;
                                        root.menuX = slot.mapToItem(null, slot.width / 2, 0).x;
                                        root.menuFor = slot.modelData;
                                    } else if (event.button === Qt.MiddleButton) {
                                        root.apps.launch(slot.modelData);
                                    } else {
                                        root.apps.press(slot.modelData);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // The right-click menu, which slides up from behind the dock
    Timer { // Hyprland goes back to the previous window when the menu closes, so act just after that
        id: after
        property var run
        interval: 60
        onTriggered: run()
    }
    SlidePanel {
        id: menu
        fromTop: false
        shown: root.menuFor !== ""
        onDismissed: root.menuFor = ""

        // Keeps showing the same app while it slides away
        property string id: ""
        readonly property string wanted: root.menuFor
        onWantedChanged: if (wanted) id = wanted

        readonly property bool pinned: root.apps.pinned.includes(id)
        readonly property var windows: id ? root.apps.windowsOf(id) : []
        readonly property var entries: {
            if (!id)
                return [];
            const list = windows.map(w => ({ text: w.title || root.apps.name(id), dot: w.activated, run: () => root.apps.focus(w) }));
            if (list.length > 0)
                list.push({ line: true });
            if (root.apps.entry(id))
                list.push({ text: windows.length > 0 ? "New window" : "Open", run: () => root.apps.launch(id) });
            if (pinned) {
                const at = root.apps.pinned.indexOf(id);
                if (at > 0)
                    list.push({ text: "Move left", run: () => root.apps.shift(id, -1) });
                if (at < root.apps.pinned.length - 1)
                    list.push({ text: "Move right", run: () => root.apps.shift(id, 1) });
                list.push({ text: "Remove from dock", run: () => root.apps.keep(id, false) });
            } else if (root.apps.entry(id)) {
                list.push({ text: "Keep in dock", run: () => root.apps.keep(id, true) });
            }
            if (windows.length > 0) {
                list.push({ line: true });
                list.push({ text: windows.length > 1 ? `Close all ${windows.length} windows` : "Close", run: () => windows.forEach(w => w.close()) });
            }
            return list;
        }
        screen: root.menuScreen ?? Quickshell.screens[0]

        Rectangle {
            x: Math.max(8, Math.min(parent.width - width - 8, root.menuX - width / 2))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10 - (1 - menu.slide) * (height + 10)
            width: 240
            height: list.height + 12
            radius: 16
            color: "#8c08080c"
            border.width: 1
            border.color: "#33ffffff"

            Column {
                id: list
                x: 6
                y: 6
                width: parent.width - 12

                Repeater {
                    model: menu.entries

                    Rectangle {
                        required property var modelData
                        width: list.width
                        height: modelData.line ? 9 : 32
                        radius: 10
                        color: over.containsMouse && !modelData.line ? "#29ffffff" : "transparent"
                        Rectangle {
                            visible: parent.modelData.line === true
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: "#26ffffff"
                        }
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: parent.modelData.text ?? ""
                            textFormat: Text.PlainText
                            color: "#ffffff"
                            font.family: "Noto Sans"
                            font.pixelSize: 13
                            font.bold: parent.modelData.dot === true
                        }
                        MouseArea {
                            id: over
                            anchors.fill: parent
                            enabled: !parent.modelData.line
                            hoverEnabled: true
                            onClicked: {
                                const run = parent.modelData.run;
                                root.menuFor = "";
                                after.run = run;
                                after.restart();
                            }
                        }
                    }
                }
            }
        }
    }
}
