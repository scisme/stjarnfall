// Receives notifications from all apps, and keeps the list of them. The notch shows them
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

Scope {
    id: root
    required property var apps
    property bool gaming: false // a game is on the screen
    property bool silent: false // nothing pops up, but everything still ends up in the list
    property var list: [] // newest first: { key, app, id, icon, picture, title, body, time, unread, urgent, live }
    property var shown: null // the one that is popping up now
    property bool hold: false // the mouse is on it
    property bool reading: false // the list is open
    onShownChanged: wait()
    onHoldChanged: wait()

    readonly property bool unread: list.some(n => n.unread)
    // For the list: every app's name, followed by its notifications
    readonly property var rows: {
        const names = [...new Set(list.map(n => n.app))];
        return names.reduce((all, app) => {
            const mine = list.filter(n => n.app === app);
            return [...all, { head: true, app: app, icon: mine[0].icon }, ...mine];
        }, []);
    }

    function wait() { // urgent ones stay until they are clicked
        if (shown && !shown.urgent && !hold)
            away.restart();
        else
            away.stop();
    }
    // Some apps send HTML even though we ask for plain text
    function plain(text: string): string {
        return text.replace(/<br\s*\/?>/gi, "\n").replace(/<\/?[a-z][^>]*>/gi, "")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&#39;|&apos;/g, "'").replace(/&amp;/g, "&").trim();
    }
    // Only pictures that are already on this computer, so a message can't make us fetch anything
    function local(path: string): string {
        if (path.startsWith("image://icon/")) // empty when there is no such icon
            return Quickshell.iconPath(path.slice(13), true);
        return path.startsWith("/") ? "file://" + path : /^(file:\/\/\/|image:\/\/)/.test(path) ? path : "";
    }
    function describe(live, key, time, unread) {
        const id = root.apps.idOf(live.desktopEntry || live.appName);
        const entry = root.apps.entry(id);
        const named = live.appIcon && !live.appIcon.includes("/") ? Quickshell.iconPath(live.appIcon, true) : root.local(live.appIcon);
        return {
            key: key,
            app: entry?.name || live.appName || "Other",
            id: entry ? id : "",
            icon: entry ? root.apps.icon(id) : named,
            picture: root.local(live.image),
            title: root.plain(live.summary).slice(0, 200),
            body: root.plain(live.body).slice(0, 1000),
            time: time,
            unread: unread,
            urgent: live.urgency === NotificationUrgency.Critical,
            live: live
        };
    }
    function forget(key) {
        if (root.shown?.key === key)
            root.shown = null;
        if (root.list.some(n => n.key === key))
            root.list = root.list.filter(n => n.key !== key);
    }
    // Takes them off the list, and tells the apps
    function remove(gone) {
        for (const n of gone) {
            root.forget(n.key);
            n.live?.dismiss();
        }
    }
    function read() {
        root.shown = null;
        if (root.unread)
            root.list = root.list.map(n => Object.assign({}, n, { unread: false }));
    }
    function buttons(n) {
        return n?.live ? [...n.live.actions].filter(a => a.identifier !== "default" && a.text).slice(0, 3) : [];
    }
    function press(n, button) {
        const live = n.live;
        root.forget(n.key);
        button.invoke();
        if (live?.tracked)
            live.dismiss();
    }
    // Goes to what it is about: the app decides when it can, otherwise its window comes up
    function open(n) {
        const main = n.live ? [...n.live.actions].find(a => a.identifier === "default") : null;
        const id = n.id;
        if (main)
            root.press(n, main);
        else
            root.remove([n]);
        if (id && (root.apps.windowsOf(id).length > 0 || !main))
            root.apps.show(id);
    }

    NotificationServer {
        bodySupported: true
        bodyMarkupSupported: false
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: live => {
            const key = `${Date.now()}-${live.id}`;
            const brief = live.transient; // the app doesn't want it kept
            const popUp = () => {
                if (root.silent || root.gaming || root.reading)
                    return;
                const before = root.shown?.live;
                root.shown = root.list.find(n => n.key === key) ?? root.describe(live, key, Date.now(), false);
                if (before?.transient)
                    before.expire();
            };
            if (brief && (root.silent || root.gaming || root.reading))
                return;
            live.tracked = true;
            live.closed.connect(() => root.forget(key));
            // The app may change the text later, for example while something is downloading
            const update = () => {
                if (brief) {
                    if (root.shown?.key === key)
                        root.shown = root.describe(live, key, Date.now(), false);
                } else {
                    root.list = root.list.map(n => n.key === key ? root.describe(live, key, n.time, n.unread) : n);
                    if (root.shown?.key === key)
                        root.shown = root.list.find(n => n.key === key);
                }
            };
            live.summaryChanged.connect(update);
            live.bodyChanged.connect(update);
            live.imageChanged.connect(update);
            if (!brief) {
                const all = [root.describe(live, key, Date.now(), !root.reading), ...root.list];
                root.list = all.slice(0, 100);
                all.slice(100).forEach(n => n.live?.dismiss());
            }
            popUp();
        }
    }
    Timer {
        id: away
        interval: 6000
        onTriggered: {
            const n = root.shown;
            // Back to an urgent one that a newer one covered
            root.shown = root.list.find(other => other.urgent && other.unread && other.key !== n?.key) ?? null;
            if (n?.live?.transient)
                n.live.expire();
        }
    }

    // Kept in memory until you log out, so the list survives a restart of the shell
    onListChanged: if (file.ready) save.restart()
    onSilentChanged: if (file.ready) save.restart()
    Timer {
        id: save
        interval: 300
        onTriggered: file.setText(JSON.stringify({ silent: root.silent, list: root.list.map(n => Object.assign({}, n, {
            live: undefined,
            picture: n.picture.startsWith("file:") ? n.picture : ""
        })) }))
    }
    FileView {
        id: file
        property bool ready: false
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/stjarnfall-notifications.json`
        blockLoading: true
        printErrors: false
        onLoaded: {
            if (ready)
                return;
            try {
                const saved = JSON.parse(text());
                root.silent = saved.silent === true;
                root.list = [...root.list, ...saved.list];
            } catch (error) {
                console.warn("notifications: could not read the saved list:", error);
            }
            ready = true;
        }
        onLoadFailed: ready = true
    }

    IpcHandler {
        target: "notifications"
        function silent(on: bool): void {
            root.silent = on;
        }
        function state(): string { // no titles or texts, because they can be private
            return JSON.stringify({ count: root.list.length, unread: root.list.filter(n => n.unread).length, silent: root.silent, gaming: root.gaming, showing: root.shown !== null });
        }
    }
}
