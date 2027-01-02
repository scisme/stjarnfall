// The dock: the running apps, grouped by workspace, with a dot under the one in use. Apps on other workspaces are dimmed,
// and an icon can be dragged to another group to move its windows there. The dock grows into pictures of the workspaces,
// to switch or to drag windows between them: with Super+W or Super+Tab, or by scrolling up on it
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var workspaces
    property string menuFor: "" // app whose right-click menu is open
    property string menuPlace: "" // and the workspace of that icon, or empty for all of them
    property real menuX: 0
    property var menuScreen: null

    readonly property real iconSize: 34
    readonly property real cell: 42
    readonly property real thickness: 48
    readonly property real gap: 17 // between two workspaces, with a thin line in the middle

    // Every icon is known by its workspace and its app. An empty workspace that is in use has a mark without an app
    function item(place, id) {
        return `${place}\t${id}`;
    }
    function placeOf(item) {
        return item?.split("\t")[0] ?? "";
    }
    function idOf(item) {
        return item?.split("\t")[1] ?? "";
    }
    function placeOfWindow(w) { // empty for a moment when the window is new
        return root.workspaces.places[`0x${w.HyprlandToplevel?.address}`] ?? "";
    }
    function windowsOf(item) {
        const now = root.workspaces.monitors.find(m => m.focused)?.activeWorkspace.name;
        return root.apps.windowsOf(root.idOf(item)).filter(w => (root.placeOfWindow(w) || now) === root.placeOf(item));
    }
    function itemsOn(monitor) {
        if (!monitor)
            return [];
        const now = monitor.activeWorkspace.name;
        const special = root.workspaces.workspaces.filter(ws => ws.monitor === monitor.name && ws.name.startsWith("special"));
        const groups = [...root.workspaces.workspacesOn(monitor), ...special].map(ws => ({ name: ws.name, ids: [] }));
        const add = (place, id) => groups.find(g => g.name === place)?.ids.push(id);
        for (const w of root.apps.windows) {
            const id = root.apps.idOf(w.appId);
            if (root.apps.running.includes(id) && !w.appId.startsWith("xdg-desktop-portal"))
                add(root.placeOfWindow(w) || (monitor.focused ? now : ""), id);
        }
        if (monitor.focused)
            Object.keys(root.apps.starting).forEach(id => add(now, id));
        const used = groups.some(g => g.ids.length > 0);
        return groups.map(g => g.ids.length > 0 ? [...new Set(g.ids)].map(id => root.item(g.name, id)) : used && g.name === now ? [root.item(now, "")] : [])
            .reduce((all, items) => [...all, ...items], []);
    }
    function move(item, target) { // all windows of this icon
        for (const w of root.windowsOf(item))
            root.workspaces.run(`hl.dsp.window.move({ workspace = "${target}", window = "address:0x${w.HyprlandToplevel?.address}", follow = false })`);
    }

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
            return root.workspaces.monitors.map(m => `${m.name} on ${m.activeWorkspace.name}: `
                + root.itemsOn(m).map(i => `${root.placeOf(i)}/${root.idOf(i) || "-"}:${root.windowsOf(i).length}`).join(" ")).join("\n");
        }
        function menu(id: string): void {
            root.menuScreen = Quickshell.screens[0];
            root.menuX = root.menuScreen.width / 2;
            root.menuPlace = "";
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
            margins.bottom: -panel.beyond
            implicitHeight: 420 + panel.beyond // room for the open dock; only what is drawn takes clicks
            exclusiveZone: root.thickness + panel.beyond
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
            readonly property var items: root.itemsOn(monitor)
            readonly property string here: monitor?.activeWorkspace.name ?? ""
            readonly property real restWidth: startOf(items.length)
            function gapBefore(index) {
                return index > 0 && index < items.length && root.placeOf(items[index]) !== root.placeOf(items[index - 1]) ? root.gap : 0;
            }
            function widthOf(index) {
                return root.idOf(items[index]) ? root.cell : 18;
            }
            function startOf(index) {
                let x = window.gapBefore(index);
                for (let i = 0; i < index; i++)
                    x += window.gapBefore(i) + window.widthOf(i);
                return x;
            }
            function restCenter(index) {
                return (width - restWidth) / 2 + startOf(index) + widthOf(index) / 2;
            }

            // Dragging an icon to another workspace
            property string dragged: ""
            property point at // where the mouse is
            readonly property string dropPlace: { // the name of a workspace, "new", or empty
                if (!dragged || at.y < height - panel.beyond - root.thickness - 60)
                    return "";
                const x = at.x - (width - restWidth) / 2;
                if (x > restWidth + 4)
                    return "new";
                for (let i = items.length - 1; i > 0; i--) {
                    if (gapBefore(i) > 0 && x > startOf(i) - root.gap / 2)
                        return root.placeOf(items[i]);
                }
                return root.placeOf(items[0] ?? "");
            }
            onItemsChanged: if (dragged && !items.includes(dragged)) dragged = ""
            function drop() {
                const item = dragged, place = dropPlace;
                dragged = "";
                if (!place || place === root.placeOf(item))
                    return;
                if (place === "new") {
                    const taken = root.workspaces.workspaces.filter(ws => ws.windows > 0 || ws.name === here).map(ws => ws.id);
                    let free = 1;
                    while (taken.includes(free))
                        free++;
                    root.move(item, `${free}`);
                } else {
                    const ws = root.workspaces.workspaces.find(w => w.name === place);
                    root.move(item, place.startsWith("special") || !ws ? place : root.workspaces.key(ws));
                }
            }
            property real extra: dragged ? 40 : 0 // room for the new workspace, on both sides so that nothing moves
            Behavior on extra {
                NumberAnimation {
                    duration: 200
                    easing.type: Easing.OutCubic
                }
            }

            Notch {
                id: panel
                atBottom: true
                beyond: 40
                glass: true
                glow: false
                tint: 0.8 // like the notch
                flare: 12
                corner: 16 + 12 * window.opened
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: beyond
                readonly property real rest: row.width + 16 + 2 * window.extra
                visible: window.items.length > 0 || window.opened > 0
                width: rest + (Math.max(rest, cards.width + 32) - rest) * window.opened
                height: window.items.length > 0 ? root.thickness + (cards.height + 16) * window.opened : (cards.height + 32) * window.opened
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
                Image {
                    visible: window.dragged !== ""
                    x: window.at.x - width / 2
                    y: window.at.y - height / 2
                    width: root.iconSize * 1.1
                    height: width
                    sourceSize: Qt.size(128, 128)
                    mipmap: true
                    fillMode: Image.PreserveAspectFit
                    source: window.dragged ? root.apps.icon(root.idOf(window.dragged)) : ""
                }
            }

            Item { // contains the icons, otherwise they would hide the mouse from the hover handler
                id: hit
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: panel.beyond
                width: row.width
                height: root.thickness + (hover.hovered && !window.open ? 16 : 0)

                HoverHandler {
                    id: hover
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: event => root.scrolled(event.angleDelta.y)
                }

                Rectangle { // the workspace that the dragged icon would go to
                    readonly property int first: window.items.findIndex(i => root.placeOf(i) === window.dropPlace)
                    readonly property int count: window.items.filter(i => root.placeOf(i) === window.dropPlace).length
                    visible: first >= 0
                    x: first < 0 ? 0 : window.startOf(first)
                    width: first < 0 ? 0 : window.startOf(first + count - 1) + window.widthOf(first + count - 1) - x
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 4
                    height: root.thickness - 8
                    radius: 12
                    color: "#29ffffff"
                }
                Rectangle { // or a new one
                    anchors.left: parent.right
                    anchors.leftMargin: 6
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    width: 32
                    height: 32
                    radius: 10
                    opacity: window.extra / 40
                    visible: opacity > 0
                    color: window.dropPlace === "new" ? "#40ffffff" : "#14ffffff"
                    Text {
                        anchors.centerIn: parent
                        text: "\u{f0415}"
                        color: "#ccffffff"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
                    }
                }

                Row {
                    id: row
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    height: root.thickness

                    Repeater {
                        model: ScriptModel {
                            values: window.items
                        }

                        Item {
                            id: slot
                            required property string modelData
                            required property int index
                            readonly property string appId: root.idOf(modelData)
                            readonly property bool here: root.placeOf(modelData) === window.here
                            readonly property var windows: root.windowsOf(modelData)
                            readonly property bool starting: windows.length === 0 && root.apps.starting[appId] === true
                            property real before: window.gapBefore(index)
                            Behavior on before {
                                NumberAnimation {
                                    duration: 260
                                    easing.type: Easing.OutCubic
                                }
                            }
                            // Icons near the mouse grow, most of all the one under it
                            readonly property real near: {
                                if (!hover.hovered || !appId || window.open || window.dragged || root.menuFor !== "")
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
                            width: (before + (appId ? root.cell : 18) + root.iconSize * (zoom - 1)) * shown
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

                            Rectangle { // the line between two workspaces
                                x: slot.before / 2
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 15
                                width: 1
                                height: 18
                                color: "#40ffffff"
                                visible: slot.before > 1
                            }
                            Item { // the icon and its dot, without the line. Dimmed when it's on another workspace
                                id: body
                                x: slot.before
                                width: parent.width - x
                                height: parent.height
                                opacity: window.dragged === slot.modelData ? 0.15 : slot.here || mouse.containsMouse ? 1 : 0.4
                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 200
                                    }
                                }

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
                                    source: slot.appId ? root.apps.icon(slot.appId) : ""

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
                                    opacity: slot.windows.some(w => w.activated) || !slot.appId ? 0.9 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: 200
                                        }
                                    }
                                }
                            }
                            Rectangle { // name of the app under the mouse
                                visible: mouse.containsMouse && slot.appId !== "" && !window.open && !window.dragged && root.menuFor === ""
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
                                property point start
                                property bool moved: false
                                anchors.fill: body
                                anchors.topMargin: window.open ? 0 : -16 // enlarged icons stick out
                                enabled: slot.appId !== ""
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                onPressed: event => {
                                    start = Qt.point(event.x, event.y);
                                    moved = false;
                                }
                                onPositionChanged: event => {
                                    if (!(event.buttons & Qt.LeftButton) || slot.windows.length === 0 || window.open)
                                        return;
                                    if (!moved && Math.hypot(event.x - start.x, event.y - start.y) < 8)
                                        return;
                                    window.at = mapToItem(dragging, event.x, event.y);
                                    if (!moved)
                                        window.dragged = slot.modelData;
                                    moved = true;
                                }
                                onReleased: if (window.dragged) window.drop()
                                onCanceled: window.dragged = ""
                                onClicked: event => {
                                    if (moved)
                                        return;
                                    if (event.button === Qt.RightButton) {
                                        root.menuScreen = window.screen;
                                        root.menuX = body.mapToItem(null, body.width / 2, 0).x;
                                        root.menuPlace = root.placeOf(slot.modelData);
                                        root.menuFor = slot.appId;
                                    } else if (event.button === Qt.MiddleButton) {
                                        root.apps.launch(slot.appId);
                                    } else {
                                        root.apps.press(slot.appId, slot.windows);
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
        property string place: ""
        onWantedChanged: {
            if (wanted) {
                id = wanted;
                place = root.menuPlace;
            }
        }

        readonly property var windows: !id ? [] : place ? root.windowsOf(root.item(place, id)) : root.apps.windowsOf(id)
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
