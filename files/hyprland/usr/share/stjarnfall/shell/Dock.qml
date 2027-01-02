// The dock: the running apps, with a dot under the one in use. Pointing at an app shows pictures of its windows
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    property string menuFor: "" // app whose right-click menu is open
    property real menuX: 0
    property var menuScreen: null
    property string pointed: "" // the app whose windows are shown without the mouse

    readonly property real iconSize: 34
    readonly property real cell: 42
    readonly property real thickness: 48

    readonly property var items: [...new Set([...root.apps.running, ...Object.keys(root.apps.starting)])]

    IpcHandler {
        target: "dock"
        function press(id: string): void {
            root.apps.press(id);
        }
        function state(): string {
            return root.items.map(id => `${id}:${root.apps.windowsOf(id).length}`).join(" ");
        }
        function preview(id: string): void { // shows its windows, as if the mouse was there
            root.pointed = id;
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
            margins.bottom: -panel.beyond
            implicitHeight: 320 + panel.beyond // room for the windows' pictures; only what is drawn takes clicks
            exclusiveZone: root.thickness + panel.beyond
            WlrLayershell.namespace: "dock"
            WlrLayershell.layer: WlrLayer.Top
            mask: Region {
                item: panel
                Region {
                    item: hit
                }
                Region {
                    item: pictures.visible ? pictures.reach : null
                }
            }

            // Where each icon sits when nothing is enlarged, so the icons don't chase the mouse
            readonly property real restWidth: root.items.length * root.cell
            function restCenter(index) {
                return (width - restWidth) / 2 + (index + 0.5) * root.cell;
            }

            Notch {
                id: panel
                atBottom: true
                beyond: 40
                glass: true
                glow: false
                tint: 0.8 // like the notch
                flare: 12
                corner: 16
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: beyond
                visible: root.items.length > 0
                width: row.width + 16
                height: root.thickness
            }

            Item { // contains the icons, otherwise they would hide the mouse from the hover handler
                id: hit
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: panel.beyond
                width: row.width
                height: root.thickness + (hover.hovered ? 16 : 0)

                HoverHandler {
                    id: hover
                }

                Row {
                    id: row
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    height: root.thickness

                    Repeater {
                        model: ScriptModel {
                            values: root.items
                        }

                        Item {
                            id: slot
                            required property string modelData
                            required property int index
                            readonly property string appId: modelData
                            readonly property var windows: root.apps.windowsOf(appId)
                            readonly property bool starting: windows.length === 0 && root.apps.starting[appId] === true
                            // Icons near the mouse grow, most of all the one under it
                            readonly property real near: {
                                if (!hover.hovered || root.menuFor !== "")
                                    return 0;
                                const away = Math.abs(hit.x + hover.point.position.x - window.restCenter(index)) / (root.cell * 2);
                                return away >= 1 ? 0 : (1 + Math.cos(Math.PI * away)) / 2;
                            }
                            property real zoom: 1 + 0.18 * near
                            Behavior on zoom {
                                NumberAnimation {
                                    duration: 110
                                    easing.type: Easing.OutQuad
                                }
                            }
                            width: (root.cell + root.iconSize * (zoom - 1)) * shown
                            opacity: shown
                            property real shown: 0 // new icons make room for themselves
                            Component.onCompleted: shown = 1
                            Behavior on shown {
                                NumberAnimation {
                                    duration: 260
                                    easing.type: Easing.OutCubic
                                }
                            }
                            height: parent.height

                            Item { // the icon and its dot
                                id: body
                                anchors.fill: parent

                                Image {
                                    id: icon
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 8
                                    width: root.iconSize * slot.zoom
                                    height: width
                                    sourceSize: Qt.size(128, 128)
                                    smooth: true
                                    mipmap: true
                                    fillMode: Image.PreserveAspectFit
                                    source: root.apps.icon(slot.appId)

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
                                Rectangle { // the dot under the app in use
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 2
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: "#ffffff"
                                    opacity: slot.windows.some(w => w.activated) ? 0.9 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 200
                                        }
                                    }
                                }
                            }
                            Rectangle { // its name, until it has a window
                                visible: mouse.containsMouse && slot.windows.length === 0 && root.menuFor === ""
                                anchors.horizontalCenter: body.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 18 + icon.height
                                width: title.implicitWidth + 20
                                height: 28
                                radius: 10
                                color: "#d908080c"
                                border.width: 1
                                border.color: "#33ffffff"
                                Text {
                                    id: title
                                    anchors.centerIn: parent
                                    text: root.apps.name(slot.appId).slice(0, 50)
                                    textFormat: Text.PlainText
                                    color: "#ffffff"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 13
                                }
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: body
                                anchors.topMargin: -16 // enlarged icons stick out
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onContainsMouseChanged: containsMouse ? pictures.point(slot.appId, slot.index) : pictures.leave()
                                onClicked: event => {
                                    pictures.hide();
                                    if (event.button === Qt.RightButton) {
                                        root.menuScreen = window.screen;
                                        root.menuX = body.mapToItem(null, body.width / 2, 0).x;
                                        root.menuFor = slot.appId;
                                    } else if (event.button === Qt.MiddleButton) {
                                        root.apps.launch(slot.appId);
                                    } else {
                                        root.apps.press(slot.appId);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            DockWindows {
                id: pictures
                apps: root.apps
                items: root.items
                center: index => window.restCenter(index)
                blocked: root.menuFor !== ""
                pointed: root.pointed
                anchors.fill: parent
                anchors.bottomMargin: panel.beyond + root.thickness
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

        readonly property var windows: id ? root.apps.windowsOf(id) : []
        readonly property var entries: {
            if (!id)
                return [];
            const list = windows.map(w => ({ icon: "\u{f0614}", text: w.title || root.apps.name(id), dot: w.activated, run: () => root.apps.focus(w) }));
            if (list.length > 0)
                list.push({ line: true });
            if (root.apps.entry(id))
                list.push({ icon: windows.length > 0 ? "\u{f0415}" : "\u{f03cc}", text: windows.length > 0 ? "New window" : "Open", run: () => root.apps.launch(id) });
            if (windows.length > 0) {
                list.push({ line: true });
                list.push({ icon: "\u{f0156}", text: windows.length > 1 ? `Close all ${windows.length} windows` : "Close", run: () => windows.forEach(w => w.close()) });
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
                            x: 12
                            height: parent.height
                            verticalAlignment: Text.AlignVCenter
                            text: parent.modelData.icon ?? ""
                            color: parent.modelData.dot === true ? "#ffffff" : "#bfffffff"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 15
                        }
                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 36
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
