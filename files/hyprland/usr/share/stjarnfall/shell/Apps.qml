// Which apps exist, and which are open
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: root

    property var recent: [] // windows, the last used one first
    property var starting: ({}) // apps that were clicked but have no window yet

    readonly property var windows: ToplevelManager.toplevels.values
    readonly property var all: DesktopEntries.applications.values.filter(a => !a.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    // Open apps in the order they were opened, and then the ones that are starting
    readonly property var running: [...new Set([...windows.map(w => idOf(w.appId)), ...Object.keys(starting)])].filter(id => id)

    onWindowsChanged: { // an app with a window is no longer starting
        const left = Object.keys(starting).filter(id => windowsOf(id).length === 0);
        if (left.length < Object.keys(starting).length)
            starting = left.reduce((all, id) => Object.assign(all, { [id]: true }), {});
    }

    function idOf(appId) {
        if (!appId || DesktopEntries.applications.values.length === 0)
            return appId;
        // Windows games from Steam have no app entry of their own
        if (appId.startsWith("steam_app_"))
            return appId;
        return DesktopEntries.heuristicLookup(appId)?.id ?? appId;
    }
    function entry(id) {
        return root.all.find(a => a.id === id) ?? DesktopEntries.applications.values.find(a => a.id === id) ?? null;
    }
    function name(id) {
        return root.entry(id)?.name ?? root.windowsOf(id)[0]?.title ?? id;
    }
    function icon(id) {
        const app = root.entry(id);
        const names = app ? [app.icon, "application-x-executable"] : [id.replace("steam_app_", "steam_icon_"), id, "input-gaming", "application-x-executable"];
        for (const candidate of names) {
            const path = Quickshell.iconPath(candidate, true);
            if (path)
                return path;
        }
        return "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg"; // no icon of its own
    }
    // Apps that match the text, or all of them without one. Names that begin with it come first
    function found(text) {
        const wanted = text.trim().toLowerCase();
        if (!wanted)
            return root.all;
        const rank = app => {
            const name = app.name.toLowerCase();
            if (name.startsWith(wanted))
                return 0;
            if (name.split(/[\s-]+/).some(word => word.startsWith(wanted)))
                return 1;
            if (name.includes(wanted))
                return 2;
            return [app.genericName, app.comment, ...(app.keywords ?? [])].some(t => `${t ?? ""}`.toLowerCase().includes(wanted)) ? 3 : 9;
        };
        return root.all.map(app => [rank(app), app]).filter(p => p[0] < 9).sort((a, b) => a[0] - b[0] || a[1].name.localeCompare(b[1].name)).map(p => p[1]);
    }
    function windowsOf(id) {
        return root.windows.filter(w => root.idOf(w.appId) === id);
    }

    // Hyprland starts the app, so it isn't tied to the dock in any way
    function launch(id) {
        if (!/^[\w.@+ -]+$/.test(id))
            return;
        Hyprland.dispatch(`hl.dsp.exec_cmd("gtk-launch '${id}'")`);
        if (root.windowsOf(id).length === 0) {
            root.starting = Object.assign({}, root.starting, { [id]: true });
            forget.restart();
        }
    }
    // Goes to its last used window, or opens it
    function show(id) {
        const mine = root.windowsOf(id);
        if (mine.length > 0)
            root.focus(root.recent.find(w => mine.includes(w)) ?? mine[0]);
        else
            root.launch(id);
    }
    // Like on a Mac: open the app, or go to its last used window. Clicking again steps through its windows
    function press(id) {
        const mine = root.windowsOf(id);
        if (mine.length === 0) {
            root.launch(id);
            return;
        }
        const now = mine.findIndex(w => w.activated);
        const next = now >= 0 ? mine[(now + 1) % mine.length] : root.recent.find(w => mine.includes(w)) ?? mine[0];
        root.focus(next);
    }

    // Hyprland's own command, because it ignores the general request. The mouse stays where it is
    function focus(w) {
        const address = w?.HyprlandToplevel?.address;
        if (address)
            Hyprland.dispatch(`function() hl.config({ cursor = { no_warps = true } }) hl.dispatch(hl.dsp.focus({ window = "address:0x${address}" })) hl.config({ cursor = { no_warps = false } }) end`);
    }

    Timer {
        id: forget
        interval: 8000
        onTriggered: root.starting = ({})
    }
    Connections {
        target: ToplevelManager
        function onActiveToplevelChanged() {
            const now = ToplevelManager.activeToplevel;
            if (now)
                root.recent = [now, ...root.recent.filter(w => w && w !== now)].slice(0, 40);
        }
    }
}
