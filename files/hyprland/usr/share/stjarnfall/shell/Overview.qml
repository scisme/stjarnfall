// Workspace overview: one row with only the workspaces in use.
// Click a window or workspace to go there, drag a window to move it, middle-click to close it.
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: shell

    property bool open: false
    property var clients: []
    property var workspaces: []
    property var monitors: []
    property string seen: ""
    property var dragged: null // the window being dragged
    property string selected: ""
    property var recent: [] // names of workspaces, the last used one first
    property bool holding: false // Super is held, and letting go switches
    property int steps: 0 // presses of Tab that came before the overview was ready

    readonly property real cardScale: 0.1
    readonly property int underDots: 16 // height of the workspace dots at the top edge

    // How Hyprland wants a workspace to be named: a number, or "name:game"
    function key(ws) {
        return ws.id >= 1 ? `${ws.id}` : `name:${ws.name}`;
    }
    function workspacesOn(monitor) {
        return shell.workspaces.filter(ws => ws.monitor === monitor?.name && !ws.name.startsWith("special")
            && (ws.windows > 0 || ws.name === monitor.activeWorkspace.name))
            .sort((a, b) => (a.id >= 1 ? a.id : 1e6) - (b.id >= 1 ? b.id : 1e6));
    }
    function run(action) {
        Hyprland.dispatch(action);
    }
    function goTo(workspace) {
        shell.closeThen(`hl.dsp.focus({ workspace = "${workspace}" })`);
    }
    // Hyprland goes back to the previous window when the overview lets go of the keyboard, so switch just after that
    function closeThen(action) {
        shell.open = false;
        after.action = action;
        after.restart();
    }
    Timer {
        id: after
        property string action
        interval: 60
        onTriggered: shell.run(action)
    }
    function show() {
        if (!shell.open)
            query.opening = true;
        query.running = true;
    }
    // Like Alt+Tab: the first press picks the workspace used before this one, then the one before that
    function step(by) {
        const monitor = shell.monitors.find(m => m.focused);
        const place = ws => ws.name === monitor.activeWorkspace.name ? -1 : shell.recent.includes(ws.name) ? shell.recent.indexOf(ws.name) : 1e6;
        const keys = shell.workspacesOn(monitor).sort((a, b) => place(a) - place(b)).map(shell.key);
        const at = Math.max(0, keys.indexOf(shell.selected));
        shell.selected = keys[(((at + by) % keys.length) + keys.length) % keys.length] ?? "";
    }
    function cycle(by) {
        shell.holding = true;
        if (shell.open) {
            shell.step(by);
        } else if (query.opening) {
            shell.steps += by;
        } else {
            shell.steps = by;
            shell.show();
        }
    }
    function letGo() {
        if (!shell.holding)
            return;
        shell.holding = false;
        if (shell.open)
            shell.goTo(shell.selected);
    }
    onOpenChanged: if (!shell.open) shell.holding = false

    GlobalShortcut {
        name: "overviewNext"
        description: "Pick the next workspace"
        onPressed: shell.cycle(1)
    }
    GlobalShortcut {
        name: "overviewPrevious"
        description: "Pick the previous workspace"
        onPressed: shell.cycle(-1)
    }
    GlobalShortcut {
        name: "overviewLetGo"
        description: "Switch to the picked workspace"
        onPressed: shell.letGo()
        onReleased: shell.letGo()
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const name = event.name === "workspace" ? event.data : event.name === "focusedmon" ? event.data.split(",").slice(1).join(",") : "";
            if (name)
                shell.recent = [name, ...shell.recent.filter(n => n !== name)].slice(0, 30);
        }
    }

    Process {
        id: query
        property bool opening: false
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl clients -j; printf ',\"workspaces\":'; hyprctl workspaces -j; printf ',\"monitors\":'; hyprctl monitors -j; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const clients = data.clients.filter(c => c.mapped && !c.hidden)
                        .map(c => ({ address: c.address, at: c.at, size: c.size, floating: c.floating,
                            fullscreen: c.fullscreen, workspace: c.workspace.name, appId: c.class }))
                        .sort((a, b) => a.floating - b.floating);
                    // Only redraw when something really changed, so previews don't flicker
                    const now = JSON.stringify([clients, data.workspaces.map(w => [w.name, w.windows, w.monitor]),
                        data.monitors.map(m => m.activeWorkspace.name)]);
                    if (now !== shell.seen && !shell.dragged) {
                        shell.seen = now;
                        shell.monitors = data.monitors;
                        shell.workspaces = data.workspaces;
                        shell.clients = clients;
                    }
                } catch (error) {
                    console.warn("overview: could not read Hyprland's windows:", error);
                }
                if (query.opening) {
                    query.opening = false;
                    const focused = shell.monitors.find(m => m.focused);
                    shell.selected = focused ? shell.key(focused.activeWorkspace) : "";
                    const steps = shell.steps;
                    shell.steps = 0;
                    if (steps !== 0)
                        shell.step(steps);
                    if (steps !== 0 && !shell.holding) // already let go: a quick tap
                        shell.goTo(shell.selected);
                    else
                        shell.open = true;
                }
            }
        }
    }
    Connections {
        target: Hyprland
        enabled: shell.open
        function onRawEvent() {
            refresh.restart();
        }
    }
    Timer {
        id: refresh
        interval: 80
        onTriggered: query.running = true
    }

    IpcHandler {
        target: "overview"
        function toggle(): void {
            shell.open ? shell.open = false : shell.show();
        }
        function open(): void {
            shell.show();
        }
        function state(): string {
            return `open ${shell.open} picked ${shell.selected} recent ${shell.recent.join(",")}`;
        }
        function close(): void {
            shell.open = false;
        }
    }

    component Preview: Rectangle {
        property string address
        property string appId
        property bool capture: true
        radius: 6
        color: "#66101016"
        border.width: 1
        border.color: "#33ffffff"
        clip: true
        ScreencopyView {
            anchors.fill: parent
            anchors.margins: 1
            live: true
            captureSource: parent.capture
                ? ToplevelManager.toplevels.values.find(t => `0x${t.HyprlandToplevel.address}` === parent.address) ?? null
                : null
        }
        Image {
            anchors.centerIn: parent
            width: Math.min(28, parent.width * 0.5, parent.height * 0.5)
            height: width
            sourceSize: Qt.size(56, 56)
            source: Quickshell.iconPath(DesktopEntries.heuristicLookup(parent.appId)?.icon ?? parent.appId, true)
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property var monitor: shell.monitors.find(m => m.name === modelData.name) ?? null
            readonly property bool active: shell.open && (monitor?.focused ?? false)
            // 0 is tucked away under the workspace dots, 1 is fully out
            property real slide: active && backingWindowVisible ? 1 : 0

            Behavior on slide {
                NumberAnimation {
                    duration: 300
                    easing.type: Easing.OutCubic
                }
            }

            screen: modelData
            visible: active || slide > 0
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            WlrLayershell.namespace: "quickshell:overview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            MouseArea { // a click outside the panel closes it
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: shell.open = false
            }

            // Cut off at the bottom edge of the dots, so the panel slides out from under them
            Item {
                id: area
                anchors.fill: parent
                anchors.topMargin: shell.underDots
                clip: true
                focus: window.active

                Keys.onPressed: event => {
                    const keys = shell.workspacesOn(window.monitor).map(shell.key);
                    const step = by => {
                        const at = Math.max(0, keys.indexOf(shell.selected));
                        shell.selected = keys[(at + by + keys.length) % keys.length] ?? "";
                    };
                    if (event.key === Qt.Key_Escape)
                        shell.open = false;
                    else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                        shell.goTo(shell.selected);
                    else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab)
                        step(-1);
                    else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab)
                        step(1);
                    else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
                        shell.goTo(`${event.key - Qt.Key_0}`);
                    else
                        return;
                    event.accepted = true;
                }

                Rectangle {
                    id: panel
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 6 - (1 - window.slide) * (height + 6)
                    width: row.width + 16
                    height: row.height + 16
                    radius: 18
                    color: "#6608080c"
                    border.width: 1
                    border.color: "#33ffffff"

                    MouseArea { // clicks between the workspaces do nothing
                        anchors.fill: parent
                        acceptedButtons: Qt.AllButtons
                    }

                    Row {
                        id: row
                        x: 8
                        y: 8
                        spacing: 8

                        Repeater {
                            id: cards
                            model: shell.workspacesOn(window.monitor)

                            Rectangle {
                                id: card
                                required property var modelData
                                readonly property string target: shell.key(modelData)
                                readonly property var reserved: window.monitor?.reserved ?? [0, 0, 0, 0]
                                readonly property real areaWidth: window.monitor.width / window.monitor.scale - reserved[0] - reserved[2]
                                readonly property real areaHeight: window.monitor.height / window.monitor.scale - reserved[1] - reserved[3]
                                readonly property bool dropHere: window.dropTarget === target

                                width: Math.round(areaWidth * shell.cardScale)
                                height: Math.round(areaHeight * shell.cardScale)
                                radius: 11
                                color: dropHere ? "#40ffffff" : cardMouse.containsMouse ? "#24ffffff" : "#12ffffff"
                                border.width: shell.selected === target ? 2 : 1
                                border.color: shell.selected === target ? "#ffffffff" : "#26ffffff"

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

                                        Preview {
                                            id: preview
                                            required property var modelData
                                            readonly property real ratio: parent.width / card.areaWidth
                                            address: modelData.address
                                            appId: modelData.appId
                                            capture: window.visible
                                            x: modelData.fullscreen ? 0 : (modelData.at[0] - window.monitor.x - card.reserved[0]) * ratio
                                            y: modelData.fullscreen ? 0 : (modelData.at[1] - window.monitor.y - card.reserved[1]) * ratio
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
                                                    const at = mapToItem(area, event.x, event.y);
                                                    ghost.x = at.x - start.x;
                                                    ghost.y = at.y - start.y;
                                                    window.dropTarget = window.cardAt(at.x, at.y);
                                                }
                                                onReleased: event => {
                                                    const address = preview.modelData.address;
                                                    if (event.button === Qt.MiddleButton) {
                                                        shell.run(`hl.dsp.window.close({ window = "address:${address}" })`);
                                                    } else if (shell.dragged) {
                                                        const to = window.dropTarget;
                                                        shell.dragged = null;
                                                        window.dropTarget = "";
                                                        if (to && to !== card.target)
                                                            shell.run(`hl.dsp.window.move({ workspace = "${to}", window = "address:${address}", follow = false })`);
                                                        refresh.restart();
                                                    } else {
                                                        shell.closeThen(`hl.dsp.focus({ window = "address:${address}" })`);
                                                    }
                                                }
                                                onCanceled: {
                                                    shell.dragged = null;
                                                    window.dropTarget = "";
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        Rectangle { // only while dragging: drop here for a new workspace
                            id: fresh
                            visible: shell.dragged !== null
                            width: 64
                            height: cards.count > 0 ? cards.itemAt(0)?.height ?? 0 : 0
                            radius: 11
                            color: window.dropTarget === "emptynm" ? "#40ffffff" : "#12ffffff"
                            border.width: 1
                            border.color: "#26ffffff"
                            Text {
                                anchors.centerIn: parent
                                text: "+"
                                color: "#ccffffff"
                                font.pixelSize: 26
                            }
                        }
                    }
                }

                Preview {
                    id: ghost
                    visible: shell.dragged !== null
                    address: shell.dragged?.address ?? ""
                    appId: shell.dragged?.appId ?? ""
                    capture: visible
                    border.color: "#ffffffff"
                }
            }

            property string dropTarget: ""
            function cardAt(x, y) {
                const inside = item => {
                    const p = item.mapFromItem(area, x, y);
                    return p.x >= 0 && p.y >= 0 && p.x <= item.width && p.y <= item.height;
                };
                for (let i = 0; i < cards.count; i++) {
                    if (inside(cards.itemAt(i)))
                        return cards.itemAt(i).target;
                }
                return inside(fresh) ? "emptynm" : "";
            }
        }
    }
}
