// Which apps exist, which are open, and which are kept in the dock
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    property var pinned: ["org.mozilla.firefox", "thunar", "kitty", "com.discordapp.Discord", "md.obsidian.Obsidian", "steam", "net.lutris.Lutris"]
    property var recent: [] // windows, the last used one first
    property var starting: ({}) // apps that were clicked but have no window yet

    readonly property var windows: ToplevelManager.toplevels.values
    readonly property var all: DesktopEntries.applications.values.filter(a => !a.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))
    // Open apps that aren't kept in the dock, in the order they were opened
    readonly property var others: [...new Set(windows.map(w => idOf(w.appId)))].filter(id => id && !pinned.includes(id))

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

    function keep(id, yes) {
        root.pinned = yes ? [...root.pinned.filter(p => p !== id), id] : root.pinned.filter(p => p !== id);
        root.save();
    }
    function shift(id, by) {
        const list = [...root.pinned];
        const at = list.indexOf(id);
        if (at < 0 || at + by < 0 || at + by >= list.length)
            return;
        list.splice(at, 1);
        list.splice(at + by, 0, id);
        root.pinned = list;
        root.save();
    }
    function save() {
        file.setText(JSON.stringify(root.pinned, null, 2) + "\n");
    }

    FileView {
        id: file
        path: `${Quickshell.env("HOME")}/.config/stjarnfall-dock/pinned.json`
        blockLoading: true
        printErrors: false
        onLoaded: {
            try {
                const list = JSON.parse(file.text());
                if (Array.isArray(list))
                    root.pinned = list.filter(id => typeof id === "string");
            } catch (error) {
                console.warn("dock: pinned.json is not readable, using the default apps");
            }
        }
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
