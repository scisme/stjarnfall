// The dock: one icon per running app, with a dot under the one in use. It grows into pictures of the workspaces, to switch
// or to drag windows between them: with Super+W or Super+Tab, or by scrolling up on it
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var workspaces
    property string menuFor: "" // app whose right-click menu is open
    property real menuX: 0
    property var menuScreen: null

    readonly property real iconSize: 34
    readonly property real cell: 42
    readonly property real thickness: 48
    readonly property var items: apps.running

    function scrolled(by) {
        if (by > 0 && !root.workspaces.open)
            root.workspaces.show();
        else if (by < 0)
            root.workspaces.open = false;
    }

    IpcHandler {
        target: "dock"
        function press(id: string): void {
            root.apps.press(id);
        }
        function state(): string {
            return root.items.map(id => `${id}:${root.apps.windowsOf(id).length}`).join(" ");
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
            readonly property var monitor: root.workspaces.monitors.find(m => m.name === modelData.name) ?? null
            readonly property bool open: root.workspaces.open && (monitor?.focused ?? false)
            property real opened: open ? 1 : 0 // how far it has grown, from 0 to 1
            Behavior on opened {
                NumberAnimation {
                    duration: window.open ? 420 : 300
                    easing.type: window.open ? Easing.OutQuint : Easing.InOutCubic
                }
            }
            implicitHeight: 420 // room for the open dock; only what is drawn takes clicks
            exclusiveZone: root.thickness
            WlrLayershell.namespace: "dock"
            WlrLayershell.layer: open ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                item: panel
                Region {
                    item: hit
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
                flare: 12
                corner: 16 + 12 * window.opened
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                readonly property real rest: row.width + 16
                visible: root.items.length > 0 || window.opened > 0
                width: rest + (Math.max(rest, cards.width + 32) - rest) * window.opened
                height: root.items.length > 0 ? root.thickness + (cards.height + 16) * window.opened : (cards.height + 32) * window.opened
                focus: true
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => root.scrolled(event.angleDelta.y)
                }
                Keys.onPressed: event => root.workspaces.press(event, window.monitor)

                MouseArea { // clicks between the workspaces do nothing
                    anchors.fill: parent
                    acceptedButtons: Qt.AllButtons
                }
                WorkspaceCards {
                    id: cards
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 16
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

            Item { // contains the icons, otherwise they would hide the mouse from the hover handler
                id: hit
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                width: row.width
                height: root.thickness + (hover.hovered && !window.open ? 16 : 0)

                HoverHandler {
                    id: hover
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => root.scrolled(event.angleDelta.y)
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
                            readonly property var windows: root.apps.windowsOf(modelData)
                            readonly property bool starting: windows.length === 0 && root.apps.starting[modelData] === true
                            // Icons near the mouse grow, most of all the one under it
                            readonly property real near: {
                                if (!hover.hovered || window.open || root.menuFor !== "")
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
                                source: root.apps.icon(slot.modelData)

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
                            Rectangle { // name of the app under the mouse
                                visible: mouse.containsMouse && !window.open && root.menuFor === ""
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
                                    text: root.apps.name(slot.modelData).slice(0, 50)
                                    textFormat: Text.PlainText
                                    color: "#ffffff"
                                    font.family: "Noto Sans"
                                    font.pixelSize: 13
                                }
                            }
                            MouseArea {
                                id: mouse
                                anchors.fill: parent
                                anchors.topMargin: window.open ? 0 : -16 // enlarged icons stick out
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onClicked: event => {
                                    if (event.button === Qt.RightButton) {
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
            const list = windows.map(w => ({ text: w.title || root.apps.name(id), dot: w.activated, run: () => root.apps.focus(w) }));
            if (list.length > 0)
                list.push({ line: true });
            if (root.apps.entry(id))
                list.push({ text: windows.length > 0 ? "New window" : "Open", run: () => root.apps.launch(id) });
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
