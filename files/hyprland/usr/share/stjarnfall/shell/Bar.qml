// The top bar: workspace dots in the middle, status icons and the clock on the right
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

Scope {
    id: root
    required property var power // the power actions, shared with the start menu

    property string popup: "" // "calendar", "volume", "wifi" or "power"
    property var popupScreen: null
    property var workspaces: []
    property var active: ({}) // the workspace shown on each screen
    property string network: "none" // "wifi", "wired" or "none"
    property int signal: 0
    property bool unread: false
    property bool quiet: false

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property string volumeIcon: muted ? "\u{f0581}" : volume < 0.34 ? "\u{f057f}" : volume < 0.67 ? "\u{f0580}" : "\u{f057e}"
    readonly property string networkIcon: network === "wired" ? "\u{f0200}" : network === "none" ? "\u{f092d}"
        : ["\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"][Math.min(3, Math.floor(signal / 25))]

    function run(command) { // Hyprland starts it, so it isn't tied to the bar
        Hyprland.dispatch(`hl.dsp.exec_cmd("${command}")`);
    }
    function setVolume(value) {
        if (!root.sink?.audio)
            return;
        root.sink.audio.muted = false;
        root.sink.audio.volume = Math.max(0, Math.min(1, value));
    }
    function toggle(kind, screen) {
        root.popupScreen = screen;
        root.popup = root.popup === kind ? "" : kind;
    }

    PwObjectTracker {
        objects: [root.sink, ...root.outputs]
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Workspaces, read again whenever Hyprland reports a change
    Process {
        id: query
        running: true
        command: ["sh", "-c", "printf '['; hyprctl workspaces -j; printf ','; hyprctl monitors -j; printf ']'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const [workspaces, monitors] = JSON.parse(text);
                    root.active = monitors.reduce((all, m) => Object.assign(all, { [m.name]: m.activeWorkspace.name }), {});
                    root.workspaces = workspaces.filter(w => !w.name.startsWith("special"))
                        .sort((a, b) => (a.id >= 1 ? a.id : 1e6) - (b.id >= 1 ? b.id : 1e6));
                } catch (error) {
                    console.warn("bar: could not read the workspaces:", error);
                }
            }
        }
    }
    Timer {
        id: again
        interval: 25
        onTriggered: query.running ? restart() : query.running = true
    }
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (/workspace|window|monitor|focusedmon/.test(event.name) && !/title/.test(event.name))
                again.restart();
        }
    }

    // Network state, read again when NetworkManager reports a change, and now and then for the signal
    Process {
        id: networkQuery
        running: true
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE device; nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.network = lines.includes("ethernet:connected") ? "wired" : lines.includes("wifi:connected") ? "wifi" : "none";
                root.signal = parseInt(lines.find(l => l.startsWith("*:"))?.slice(2) ?? "0");
            }
        }
    }
    Process {
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: networkAgain.restart()
        }
    }
    Timer {
        id: networkAgain
        interval: 400
        onTriggered: networkQuery.running = true
    }
    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: networkQuery.running = true
    }

    // Whether there are unread notifications
    Process {
        id: notifications
        running: true
        command: ["swaync-client", "-swb"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const state = JSON.parse(line).alt ?? "";
                    root.quiet = state.startsWith("dnd");
                    root.unread = state.endsWith("notification");
                } catch (error) {}
            }
        }
        onExited: retry.start()
    }
    Timer {
        id: retry
        interval: 3000
        onTriggered: notifications.running = true
    }

    IpcHandler {
        target: "bar"
        function popup(kind: string): void {
            root.toggle(kind, Quickshell.screens[0]);
        }
        function wifi(): string { // without network names
            const s = wifi.state;
            return JSON.stringify({ on: s.on, busy: s.busy, networks: s.networks.length, here: s.networks.filter(n => n.here).length, asking: wifi.asking !== null });
        }
        function volume(percent: int): void {
            root.setVolume(percent / 100);
        }
        function state(): string {
            return JSON.stringify({ workspaces: root.workspaces.map(w => w.name), active: root.active, volume: Math.round(root.volume * 100),
                muted: root.muted, network: root.network, signal: root.signal, unread: root.unread, quiet: root.quiet, outputs: root.outputs.map(o => root.outputName(o)) });
        }
    }

    // "Navi 31 HDMI/DP Audio Digital Stereo (HDMI) [VG27AQL3A]" becomes "VG27AQL3A (screen)"
    function outputName(node) {
        const text = node.description || node.nickname || node.name;
        const screen = text.match(/\[(.+)\]$/);
        return screen ? `${screen[1]} (screen)` : text.replace(/ (Analog|Digital) (Stereo|Surround).*$/, "");
    }

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText
        font.family: "Noto Sans"
        font.pixelSize: 14
        verticalAlignment: Text.AlignVCenter
    }
    component Glyph: Text {
        color: "#ffffff"
        font.family: "Symbols Nerd Font"
        font.pixelSize: 17
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
    component Hover: MouseArea {
        anchors.fill: parent
        hoverEnabled: true
    }
    component StatusIcon: Rectangle {
        id: status
        property string icon
        property bool lit: false // white, to get attention
        property bool dim: false
        signal pressed(var event)
        signal scrolled(int steps)
        width: 38
        height: 28
        radius: 11
        anchors.verticalCenter: parent?.verticalCenter
        color: lit ? "#ffffff" : area.containsMouse ? "#33ffffff" : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: 180
            }
        }
        Glyph {
            anchors.centerIn: parent
            text: status.icon
            color: status.lit ? "#08080c" : area.containsMouse ? "#ffffff" : status.dim ? "#73ffffff" : "#bfffffff"
        }
        Hover {
            id: area
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: event => status.pressed(event)
            onWheel: event => status.scrolled(event.angleDelta.y > 0 ? 1 : -1)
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
                top: true
                left: true
                right: true
            }
            implicitHeight: 46
            exclusiveZone: 46
            WlrLayershell.namespace: "stjarnfall-bar"
            WlrLayershell.layer: WlrLayer.Top
            mask: Region {
                item: tab
                Region {
                    item: pill
                }
            }

            // Workspace dots, attached to the top edge. It starts above the edge to hide its upper corners
            Item {
                id: tab
                anchors.horizontalCenter: parent.horizontalCenter
                width: dots.width + 12
                height: 16
                clip: true
                Rectangle {
                    y: -12
                    width: parent.width
                    height: parent.height + 12
                    radius: 9
                    color: "#2e08080c"
                    border.width: 1
                    border.color: "#1affffff"
                }
                Row {
                    id: dots
                    x: 6
                    height: parent.height

                    Repeater {
                        model: ScriptModel {
                            values: root.workspaces.filter(w => w.monitor === window.screen.name).map(w => w.name)
                        }

                        Item { // a little wider than the dot, so it's easier to hit
                            id: dot
                            required property string modelData
                            readonly property bool here: root.active[window.screen.name] === modelData
                            readonly property bool game: modelData === "game"
                            width: game ? 20 : (here ? 22 : 10)
                            height: parent.height
                            Behavior on width {
                                NumberAnimation {
                                    duration: 220
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Rectangle {
                                visible: !dot.game
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -1
                                width: parent.width - 4
                                height: 6
                                radius: 3
                                color: dot.here ? "#bfffffff" : over.containsMouse ? "#ccffffff" : "#66ffffff"
                            }
                            Glyph {
                                visible: dot.game
                                anchors.centerIn: parent
                                anchors.verticalCenterOffset: -1
                                text: "\u{f0297}"
                                font.pixelSize: 13
                                color: dot.here || over.containsMouse ? "#ffffff" : "#99ffffff"
                            }
                            Hover {
                                id: over
                                onClicked: {
                                    const id = root.workspaces.find(w => w.name === dot.modelData)?.id;
                                    Hyprland.dispatch(`hl.dsp.focus({ workspace = "${id >= 1 ? id : `name:${dot.modelData}`}" })`);
                                }
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: pill
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 8
                width: icons.width + 10
                height: 38
                radius: 16
                color: "#6608080c"
                border.width: 1
                border.color: "#33ffffff"

                Row {
                    id: icons
                    x: 5
                    height: parent.height
                    spacing: 2

                    StatusIcon {
                        icon: root.volumeIcon
                        dim: root.muted
                        onPressed: event => {
                            if (event.button === Qt.RightButton && root.sink?.audio)
                                root.sink.audio.muted = !root.sink.audio.muted;
                            else if (event.button === Qt.MiddleButton)
                                root.run("pavucontrol");
                            else
                                root.toggle("volume", window.screen);
                        }
                        onScrolled: steps => root.setVolume(root.volume + steps * 0.05)
                    }
                    StatusIcon {
                        icon: root.networkIcon
                        dim: root.network === "none"
                        onPressed: event => event.button === Qt.MiddleButton ? root.run("nm-connection-editor") : root.toggle("wifi", window.screen)
                    }
                    StatusIcon {
                        icon: root.quiet ? "\u{f009b}" : "\u{f009a}"
                        lit: root.unread
                        onPressed: event => root.run(event.button === Qt.RightButton ? "swaync-client -d -sw" : "swaync-client -t -sw")
                    }
                    StatusIcon {
                        icon: "\u{f0425}"
                        onPressed: root.toggle("power", window.screen)
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: time.implicitWidth + 22
                        height: 28
                        radius: 11
                        color: overTime.containsMouse ? "#33ffffff" : "transparent"
                        Label {
                            id: time
                            anchors.centerIn: parent
                            text: Qt.formatDateTime(clock.date, "HH:mm")
                            font.bold: true
                        }
                        Hover {
                            id: overTime
                            onClicked: root.toggle("calendar", window.screen)
                        }
                    }
                }
            }
        }
    }

    // The popups, which slide down from under the bar
    SlidePanel {
        id: overlay
        property string confirming: ""
        screen: root.popupScreen ?? Quickshell.screens[0]
        shown: root.popup !== ""
        onDismissed: root.popup = ""
        onVisibleChanged: confirming = ""

        // Keeps showing the last popup while it slides away
        property string kind: ""
        readonly property string wanted: root.popup
        onWantedChanged: if (wanted) kind = wanted

        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: 8 - (1 - overlay.slide) * (height + 8)
            width: view.width + 28
            height: view.height + 28
            radius: 20
            color: "#8c08080c"
            border.width: 1
            border.color: "#33ffffff"
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }
            Item {
                id: view
                readonly property Item now: overlay.kind === "wifi" ? wifi : content
                x: 14
                y: 14
                width: now.width
                height: now.height
                Loader {
                    id: content
                    sourceComponent: ({ calendar: calendar, volume: volumeView, power: powerView })[overlay.kind] ?? null
                }
                Wifi {
                    id: wifi
                    visible: overlay.kind === "wifi"
                    shown: root.popup === "wifi"
                    onDone: root.popup = ""
                }
            }
        }
    }

    Component {
        id: calendar

        Column {
            id: month
            property int offset: 0 // months from now
            readonly property date today: clock.date
            readonly property date first: new Date(today.getFullYear(), today.getMonth() + offset, 1)
            readonly property int before: (first.getDay() + 6) % 7 // days shown before the 1st, weeks start on Monday
            width: 294
            spacing: 6

            Item {
                width: parent.width
                height: 32
                Label {
                    x: 10
                    height: parent.height
                    text: month.first.toLocaleDateString(Qt.locale("en_GB"), "MMMM yyyy")
                    font.bold: true
                    font.pixelSize: 16
                    MouseArea { // back to this month
                        anchors.fill: parent
                        onClicked: month.offset = 0
                    }
                }
                Row {
                    anchors.right: parent.right
                    Repeater {
                        model: [{ icon: "\u{f0141}", by: -1 }, { icon: "\u{f0142}", by: 1 }]
                        Rectangle {
                            required property var modelData
                            width: 32
                            height: 32
                            radius: 11
                            color: turn.containsMouse ? "#29ffffff" : "transparent"
                            Glyph {
                                anchors.centerIn: parent
                                text: parent.modelData.icon
                                font.pixelSize: 20
                            }
                            Hover {
                                id: turn
                                onClicked: month.offset += parent.modelData.by
                            }
                        }
                    }
                }
            }
            Grid {
                columns: 7
                Repeater {
                    model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
                    Label {
                        required property string modelData
                        width: 42
                        height: 28
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: "#80ffffff"
                        font.pixelSize: 12
                    }
                }
                Repeater {
                    model: 42
                    Rectangle {
                        required property int index
                        readonly property date day: new Date(month.first.getFullYear(), month.first.getMonth(), index - month.before + 1)
                        readonly property bool now: day.toDateString() === month.today.toDateString()
                        width: 42
                        height: 34
                        radius: 11
                        color: now ? "#ffffff" : "transparent"
                        Label {
                            anchors.centerIn: parent
                            text: parent.day.getDate()
                            color: parent.now ? "#08080c" : parent.day.getMonth() === month.first.getMonth() ? "#ffffff" : "#4dffffff"
                            font.bold: parent.now
                        }
                    }
                }
            }
        }
    }

    Component {
        id: volumeView

        Column {
            width: 320
            spacing: 8

            Row {
                spacing: 6
                Rectangle {
                    width: 36
                    height: 36
                    radius: 12
                    color: mute.containsMouse ? "#33ffffff" : "#1affffff"
                    Glyph {
                        anchors.centerIn: parent
                        text: root.volumeIcon
                    }
                    Hover {
                        id: mute
                        onClicked: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
                    }
                }
                MouseArea {
                    id: slider
                    width: 226
                    height: 36
                    readonly property real level: Math.min(1, root.volume)
                    function follow(x) {
                        root.setVolume((x - 9) / (width - 18));
                    }
                    onPressed: event => follow(event.x)
                    onPositionChanged: event => follow(event.x)
                    onWheel: event => root.setVolume(root.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05))
                    Rectangle {
                        x: 9
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 18
                        height: 8
                        radius: 4
                        color: "#33ffffff"
                        Rectangle {
                            width: parent.width * slider.level
                            height: parent.height
                            radius: 4
                            color: root.muted ? "#73ffffff" : "#ffffff"
                        }
                    }
                    Rectangle {
                        x: slider.level * (parent.width - 18)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 18
                        height: 18
                        radius: 9
                        color: "#ffffff"
                    }
                }
                Label {
                    width: 46
                    height: 36
                    horizontalAlignment: Text.AlignRight
                    text: root.muted ? "Muted" : `${Math.round(root.volume * 100)}%`
                }
            }
            Rectangle {
                visible: root.outputs.length > 1
                width: parent.width
                height: 1
                color: "#26ffffff"
            }
            Column {
                visible: root.outputs.length > 1
                Repeater {
                    model: root.outputs
                    Rectangle {
                        id: output
                        required property var modelData
                        width: 320
                        height: 36
                        radius: 11
                        color: choose.containsMouse ? "#29ffffff" : "transparent"
                        Label {
                            x: 10
                            width: parent.width - 48
                            height: parent.height
                            elide: Text.ElideRight
                            text: root.outputName(output.modelData)
                        }
                        Glyph {
                            visible: output.modelData === root.sink
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            height: parent.height
                            text: "\u{f012c}"
                        }
                        Hover {
                            id: choose
                            onClicked: Pipewire.preferredDefaultAudioSink = output.modelData
                        }
                    }
                }
            }
        }
    }

    Component {
        id: powerView

        Column {
            Repeater {
                model: root.power
                Rectangle {
                    id: action
                    required property var modelData
                    readonly property bool sure: overlay.confirming === modelData.name
                    width: 190
                    height: 38
                    radius: 11
                    color: sure ? "#ff8fa3" : choice.containsMouse ? "#29ffffff" : "transparent"
                    Glyph {
                        x: 12
                        height: parent.height
                        text: action.modelData.icon
                        color: action.sure ? "#08080c" : "#d9ffffff"
                    }
                    Label {
                        x: 44
                        height: parent.height
                        text: action.modelData.name + (action.sure ? "?" : "")
                        color: action.sure ? "#08080c" : "#ffffff"
                        font.bold: action.sure
                    }
                    Hover {
                        id: choice
                        onClicked: {
                            const it = action.modelData;
                            if (it.ask && !action.sure) {
                                overlay.confirming = it.name;
                                return;
                            }
                            root.popup = "";
                            if (it.exit)
                                Hyprland.dispatch("hl.dsp.exit()");
                            else
                                root.run(it.run);
                        }
                    }
                }
            }
        }
    }
}
