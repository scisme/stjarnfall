// The settings from the notch. stjarnfall-settings checks, saves and applies them; the pages only draw what it reports
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property bool shown: false // one of the pages is open
    signal done // something else took over, so the menu can close
    property var state: ({ settings: { wallpaper: "", screens: {}, input: { speed: 0, flat: false, natural: false, left: false, layout: "" },
        idle: { lock: 10, off: 15, sleep: 0 }, night: { mode: "off", warmth: 0.4, start: 21, end: 7 } },
        screens: [], wallpapers: [], layouts: [], message: "", trial: "", left: 0 })
    readonly property var now: state.settings

    function send(message) {
        if (helper.running)
            helper.write(JSON.stringify(message) + "\n");
    }
    // Changes one value of a part, such as set("idle", { lock: 5 })
    function set(part, change, more = {}) {
        root.send(Object.assign({ do: part, value: Object.assign({}, root.now[part], change) }, more));
    }
    onShownChanged: {
        if (shown) {
            helper.running = true;
            root.send({ do: "look" });
        } else { // a screen setting that wasn't confirmed goes back
            helper.stdinEnabled = false;
        }
    }

    Process {
        id: helper
        command: ["/usr/libexec/stjarnfall-settings", "panel"]
        stdinEnabled: true
        onStarted: root.send({ do: "look" })
        stdout: SplitParser {
            onRead: line => {
                try {
                    const news = JSON.parse(line);
                    root.state = news;
                    if (news.close)
                        root.done();
                } catch (error) {
                    console.warn("settings: unexpected answer from the helper");
                }
            }
        }
        onExited: {
            stdinEnabled = true;
            if (root.shown)
                again.start();
        }
    }
    Timer {
        id: again
        interval: 500
        onTriggered: if (root.shown) helper.running = true
    }
}
