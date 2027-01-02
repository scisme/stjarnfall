// Which workspaces are in use and which windows are on them, and switching between them. WorkspaceDots shows them
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: shell

    property bool open: false
    property var clients: []
    property var places: ({}) // the name of each window's workspace, by the window's address
    property var workspaces: []
    property var monitors: []
    property string seen: ""
    property var dragged: null // the window being dragged
    property string selected: ""
    property var recent: [] // names of workspaces, the last used one first
    property bool holding: false // Super is held, and letting go switches
    property int steps: 0 // presses of Tab that came before the overview was ready

    readonly property bool gaming: monitors.find(m => m.focused)?.activeWorkspace.name === "game"

    // How Hyprland wants a workspace to be named: a number, or "name:game"
    function key(ws) {
        return ws.id >= 1 ? `${ws.id}` : `name:${ws.name}`;
    }
    function workspacesOn(monitor) {
        return shell.workspaces.filter(ws => ws.monitor === monitor?.name && !ws.name.startsWith("special")
            && (ws.windows > 0 || ws.name === monitor.activeWorkspace.name))
            .sort((a, b) => (a.id >= 1 ? a.id : 1e6) - (b.id >= 1 ? b.id : 1e6));
    }
    // The one above or below on the same screen. Stops at the ends
    function stepRow(by) {
        const monitor = shell.monitors.find(m => m.focused);
        const rows = shell.workspacesOn(monitor);
        const to = rows[rows.findIndex(ws => ws.name === monitor.activeWorkspace.name) + by];
        if (to)
            shell.run(`hl.dsp.focus({ workspace = "${shell.key(to)}" })`);
    }
    function refresh() {
        later.restart();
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
    function press(event, monitor) {
        const keys = shell.workspacesOn(monitor).map(shell.key);
        const step = by => shell.selected = keys[(Math.max(0, keys.indexOf(shell.selected)) + by + keys.length) % keys.length] ?? "";
        if (event.key === Qt.Key_Escape)
            shell.open = false;
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
            shell.goTo(shell.selected);
        else if ([Qt.Key_Up, Qt.Key_Left, Qt.Key_Backtab].includes(event.key))
            step(-1);
        else if ([Qt.Key_Down, Qt.Key_Right, Qt.Key_Tab].includes(event.key))
            step(1);
        else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9)
            shell.goTo(`${event.key - Qt.Key_0}`);
        else
            return;
        event.accepted = true;
    }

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
            if (event.name === "renameworkspace") { // the one for games gets its name when it's new
                const to = event.data.split(",").slice(1).join(",");
                shell.recent = [...new Set(shell.recent.map(n => n === event.data.split(",")[0] ? to : n))];
            }
            const name = event.name === "workspace" ? event.data : event.name === "focusedmon" ? event.data.split(",").slice(1).join(",") : "";
            if (name)
                shell.recent = [name, ...shell.recent.filter(n => n !== name)].slice(0, 30);
        }
    }

    Process {
        id: query
        running: true
        property bool opening: false
        command: ["sh", "-c", "printf '{\"clients\":'; hyprctl clients -j; printf ',\"workspaces\":'; hyprctl workspaces -j; printf ',\"monitors\":'; hyprctl monitors -j; printf '}'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    const places = data.clients.reduce((all, c) => Object.assign(all, { [c.address]: c.workspace.name }), {});
                    if (JSON.stringify(places) !== JSON.stringify(shell.places))
                        shell.places = places;
                    const clients = data.clients.filter(c => c.mapped && !c.hidden)
                        .map(c => ({ address: c.address, at: c.at, size: c.size, floating: c.floating,
                            fullscreen: c.fullscreen, workspace: c.workspace.name, appId: c.class }))
                        .sort((a, b) => a.floating - b.floating);
                    // Only redraw when something really changed, so previews don't flicker
                    const now = JSON.stringify([clients, data.workspaces.map(w => [w.name, w.windows, w.monitor]),
                        data.monitors.map(m => [m.name, m.focused, m.activeWorkspace.name, m.reserved])]);
                    if (now !== shell.seen && !shell.dragged) {
                        shell.seen = now;
                        shell.monitors = data.monitors;
                        shell.workspaces = data.workspaces;
                        shell.clients = clients;
                    }
                } catch (error) {
                    console.warn("workspaces: could not read Hyprland's windows:", error);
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
        function onRawEvent(event) {
            if (shell.open || (/workspace|window|monitor|focusedmon|fullscreen/.test(event.name) && !/title/.test(event.name)))
                later.restart();
        }
    }
    Timer {
        id: later
        interval: shell.open ? 80 : 25
        onTriggered: query.running ? restart() : query.running = true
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
            return `open ${shell.open} windows ${shell.workspaces.map(w => `${w.name}:${w.windows}`).join(",")} picked ${shell.selected} recent ${shell.recent.join(",")}`;
        }
        function close(): void {
            shell.open = false;
        }
    }
}
