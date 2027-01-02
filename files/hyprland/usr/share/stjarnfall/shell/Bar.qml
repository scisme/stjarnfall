// The notch at the top of the screen. It shows the clock, and grows when it's clicked: a search bar for apps,
// switches, volume, what is playing and notifications, with pages for the calendar, Wi-Fi, Bluetooth, power and settings
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var notifications

    property string popup: "" // the open page: "main", "calendar", "wifi", "bluetooth", "notifications", "power", or one of settingsPages
    property string query: "" // what is typed in the search bar
    property string confirming: "" // restart and shut down need a second click
    onPopupChanged: confirming = ""
    property var popupScreen: null
    property string network: "none" // "wifi", "wired" or "none"
    property string networkName: ""
    property bool radio: true // Wi-Fi is on
    property int signal: 0
    property bool awake: false // the screen stays on
    property bool browsing: false // showing all apps
    readonly property bool reading: popup === "notifications" || popup === "main" && !browsing && query.trim() === "" // notifications are in view
    onReadingChanged: if (reading) notifications.read()
    property bool realGlass: false // the Hyprland plugin hyprglass draws the notch's glass, see hyprland.lua
    readonly property var bluetooth: Bluetooth.defaultAdapter
    readonly property var headphones: bluetooth?.devices.values.filter(d => d.connected) ?? []

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property string volumeIcon: muted ? "\u{f0581}" : volume < 0.34 ? "\u{f057f}" : volume < 0.67 ? "\u{f0580}" : "\u{f057e}"
    readonly property string networkIcon: network === "wired" ? "\u{f0200}" : network === "none" ? "\u{f092d}"
        : ["\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"][Math.min(3, Math.floor(signal / 25))]

    readonly property var settingsPages: ["settings", "wallpaper", "screen", "input", "sound", "idle"]
    property bool fromSettings: false // the open page was reached from the settings
    Settings {
        id: choices
        shown: root.settingsPages.includes(root.popup)
        onDone: root.popup = ""
    }

    readonly property var power: [
        { name: "Lock", icon: "\u{f033e}", run: "loginctl lock-session" },
        { name: "Sleep", icon: "\u{f04b2}", run: "systemctl suspend" },
        { name: "Log out", icon: "\u{f0343}", ask: true, exit: true },
        { name: "Restart", icon: "\u{f0709}", ask: true, run: "systemctl reboot" },
        { name: "Shut down", icon: "\u{f0425}", ask: true, run: "systemctl poweroff" }
    ]

    function focusedScreen() {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
    }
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
        if (root.popup === "") {
            root.query = "";
            root.fromSettings = false;
        }
        root.popupScreen = screen;
        root.popup = root.popup === kind ? "" : kind;
    }

    PwObjectTracker {
        objects: [root.sink, root.mic, ...root.outputs]
    }

    // Shows the volume for a moment under the clock when something else than the menu changes it, such as the keys
    readonly property var mic: Pipewire.defaultAudioSource
    readonly property string soundNow: sink?.audio ? `${Math.round(volume * 100)} ${muted}` : ""
    readonly property string micNow: mic?.audio ? `${mic.audio.muted}` : ""
    property var level: ({ icon: "", value: 0, faded: false, text: "" })
    property bool levelOn: false
    property bool settled: false // not when it starts, or when another speaker is chosen
    function showLevel(icon, value, faded, text) {
        root.level = { icon: icon, value: value, faded: faded, text: text };
        root.levelOn = true;
        levelAway.restart();
    }
    onSinkChanged: { root.settled = false; settle.restart() }
    onMicChanged: { root.settled = false; settle.restart() }
    onSoundNowChanged: if (settled && soundNow && !popup) showLevel(volumeIcon, volume, muted, muted ? "Muted" : `${Math.round(volume * 100)}%`)
    onMicNowChanged: if (settled && micNow && !popup) showLevel(mic.audio.muted ? "\u{f036d}" : "\u{f036c}", mic.audio.muted ? 0 : 1, mic.audio.muted, mic.audio.muted ? "Off" : "On")
    Timer {
        id: settle
        interval: 1200
        running: true
        onTriggered: root.settled = true
    }
    Timer {
        id: levelAway
        interval: 1500
        onTriggered: root.levelOn = false
    }

    readonly property var background: SystemTray.items.values.filter(i => i.status !== Status.Passive && i.id !== "nm-applet") // apps that run without a window. The Wi-Fi page is instead of that one
    property var trayItem: null // the one whose menu is open
    Capture {
        id: recorder
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    // Network state, read again when NetworkManager reports a change, and now and then for the signal
    Process {
        id: networkQuery
        running: true
        command: ["sh", "-c", "nmcli -t -f TYPE,STATE,CONNECTION device; echo radio:$(nmcli radio wifi); nmcli -t -f IN-USE,SIGNAL device wifi list --rescan no"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                const wired = lines.find(l => l.startsWith("ethernet:connected:"));
                const here = wired ?? lines.find(l => l.startsWith("wifi:connected:"));
                root.network = wired ? "wired" : here ? "wifi" : "none";
                root.networkName = here?.split(":").slice(2).join(":").replace(/\\(.)/g, "$1") ?? "";
                root.radio = lines.includes("radio:enabled");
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
    Process {
        running: true
        command: ["hyprctl", "-j", "hyprglass", "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.realGlass = JSON.parse(text).features.layers.active;
                } catch (error) {
                    root.realGlass = false; // "unknown request": the plugin isn't there, or doesn't fit this Hyprland
                }
            }
        }
    }
    Process { // hypridle leaves the screen alone while this runs
        running: root.awake
        command: ["systemd-inhibit", "--what=idle", "--who=Stjärnfall", "--why=Keep awake", "sleep", "infinity"]
        onExited: root.awake = false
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

    IpcHandler {
        target: "bar"
        function popup(kind: string): void {
            root.toggle(["calendar", "wifi", "bluetooth", "notifications", "power", "capture", ...root.settingsPages].includes(kind) ? kind : "main", root.focusedScreen());
        }
        function search(text: string): void { // opens it with something typed in
            if (root.popup !== "main")
                root.toggle("main", root.focusedScreen());
            root.query = text;
        }
        function capture(): void { // Print: opens the page, and then takes an area. It also ends a recording
            if (recorder.recording) {
                recorder.stop();
            } else if (root.popup === "capture") {
                recorder.take("area");
                root.popup = "";
            } else {
                root.toggle("capture", root.focusedScreen());
            }
        }
        function brightness(percent: int): void { // it was changed with the keys
            root.showLevel("\u{f00e0}", percent / 100, false, `${percent}%`);
        }
        function volume(percent: int): void {
            root.setVolume(percent / 100);
        }
        function state(): string {
            return JSON.stringify({ volume: Math.round(root.volume * 100),
                muted: root.muted, network: root.network, signal: root.signal, outputs: root.outputs.map(o => root.outputName(o)) });
        }
    }

    // "Navi 31 HDMI/DP Audio Digital Stereo (HDMI) [VG27AQL3A]" becomes "VG27AQL3A (screen)"
    function outputName(node) {
        const text = node.description || node.nickname || node.name;
        const screen = text.match(/\[(.+)\]$/);
        return screen ? `${screen[1]} (screen)` : text.replace(/ (Analog|Digital) (Stereo|Surround).*$/, "");
    }

    function outputIcon(node) {
        const text = `${node.name} ${node.description} ${node.nickname}`;
        return /head(phone|set)|earbuds|airpods/i.test(text) ? "\u{f02cb}" : /^bluez/.test(node.name) ? "\u{f00af}" // headphones, Bluetooth
            : /hdmi|displayport/i.test(text) ? "\u{f0379}" : "\u{f04c3}"; // a screen, a speaker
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

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property string wanted: root.popupScreen?.name === modelData.name ? root.popup : ""
            property bool open: false
            readonly property bool levelling: root.levelOn && !open && !root.notifications.gaming && modelData.name === root.focusedScreen().name
            property bool growing: false // set before "open", so the animations start with the right speed
            property string page: "main" // keeps showing the last page while it closes
            onWantedChanged: {
                if (wanted)
                    page = wanted;
                if (wanted === "main") {
                    mainPage.reset();
                    search.forceActiveFocus();
                }
                growing = wanted !== "";
                open = growing;
            }

            screen: modelData
            color: "transparent"
            anchors.top: true
            implicitWidth: 800 // room for the open notch and its shadow; only the notch itself takes clicks
            margins.top: -notch.beyond
            implicitHeight: Math.min(960, modelData.height) + notch.beyond
            exclusiveZone: 28 + notch.beyond
            WlrLayershell.namespace: "stjarnfall-bar"
            WlrLayershell.layer: open || levelling ? WlrLayer.Overlay : WlrLayer.Top // also over a video in full screen
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                item: notch
            }

            Notch {
                id: notch
                readonly property Item view: window.page === "wifi" ? wifi : window.page === "bluetooth" ? devices : window.page === "calendar" ? month : window.page === "power" ? powerPage : window.page === "notifications" ? messages : window.page === "capture" ? capturePage : window.page === "tray" ? trayPage : root.settingsPages.includes(window.page) ? settingsView : mainPage
                readonly property int duration: window.growing ? 480 : 340
                anchors.horizontalCenter: parent.horizontalCenter

                // How far it has opened, from 0 to 1. Everything that moves follows this
                property real opened: window.open ? 1 : 0
                Behavior on opened {
                    NumberAnimation {
                        duration: notch.duration
                        easing.type: window.growing ? Easing.OutQuint : Easing.InOutCubic
                    }
                }
                function mix(closed: real, open: real): real {
                    return closed + (open - closed) * opened;
                }

                // Closed: a little bigger under the mouse
                property real hover: touch.containsMouse && !window.open ? 1 : 0
                Behavior on hover {
                    NumberAnimation {
                        duration: 200
                        easing.type: Easing.OutCubic
                    }
                }

                // Closed, with a new notification
                readonly property bool telling: root.notifications.shown !== null && !window.open && window.modelData.name === root.focusedScreen().name
                property real told: telling ? 1 : 0
                Behavior on told {
                    NumberAnimation {
                        duration: notch.telling ? 420 : 300
                        easing.type: notch.telling ? Easing.OutQuint : Easing.InOutCubic
                    }
                }
                function mixTold(plain: real, message: real): real {
                    return plain + (message - plain) * told;
                }
                // Closed, with the volume
                property real levelled: window.levelling && !telling ? 1 : 0
                Behavior on levelled {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                }
                function mixLevel(plain: real, level: real): real {
                    return plain + (level - plain) * levelled;
                }
                property real recorded: recorder.recording && !window.open ? 1 : 0 // a red dot beside the clock
                Behavior on recorded {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                }
                // The bell sits beside the clock until the notifications have been looked at
                property real belled: root.notifications.unread && !window.open ? 1 : 0
                Behavior on belled {
                    NumberAnimation {
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                }

                // Open: the size of the page
                property real pageWidth: Math.max(view.width, 230) + 40
                property real pageHeight: view.y + view.height + 20
                Behavior on pageWidth {
                    enabled: window.open
                    NumberAnimation {
                        duration: 480
                        easing.type: Easing.OutQuint
                    }
                }
                Behavior on pageHeight {
                    enabled: window.open
                    NumberAnimation {
                        duration: 480
                        easing.type: Easing.OutQuint
                    }
                }

                width: mix(mixLevel(mixTold(time.implicitWidth + 32 + 12 * hover + 22 * belled + 20 * recorded, message.width + 20), 250), pageWidth)
                height: mix(mixLevel(mixTold(28 + 3 * hover, message.y + message.height + 10), 68), pageHeight)
                corner: mix(mixLevel(mixTold(12, 24), 22), 28)
                flare: 8
                y: beyond
                beyond: 40
                glass: true
                glow: !root.realGlass
                tint: 0.8 // nearly as black as the dock, with a hint of what is behind it
                Keys.onEscapePressed: root.popup = ""

                MouseArea { // the whole notch opens it, and the clock closes it again
                    id: touch
                    width: window.open ? time.implicitWidth + 40 : parent.width
                    height: window.open ? 34 : parent.height
                    anchors.horizontalCenter: parent.horizontalCenter
                    hoverEnabled: true
                    onClicked: root.toggle("main", window.modelData)
                }
                Label {
                    id: time
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: -11 * notch.belled + 10 * notch.recorded
                    y: notch.mix(notch.mixLevel(notch.mixTold(-3 + 1.5 * notch.hover, 0), 0), 4)
                    height: 34
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.bold: true
                }
                Rectangle { // recording the screen. A click ends it
                    anchors.right: time.left
                    anchors.rightMargin: 8
                    y: time.y + (time.height - height) / 2
                    width: 9
                    height: 9
                    radius: 5
                    color: "#ff6b7d"
                    visible: opacity > 0
                    opacity: notch.recorded
                    MouseArea {
                        anchors.fill: parent
                        anchors.margins: -9
                        enabled: recorder.recording && !window.open
                        onClicked: recorder.stop()
                    }
                }
                Row { // the volume, for a moment
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 34
                    spacing: 10
                    visible: opacity > 0
                    opacity: Math.max(0, notch.levelled * 2 - 1) * (1 - notch.opened)
                    Glyph {
                        height: 20
                        text: root.level.icon
                        font.pixelSize: 18
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 130
                        height: 8
                        radius: 4
                        color: "#33ffffff"
                        Rectangle {
                            width: Math.max(parent.height, parent.width * Math.min(1, root.level.value))
                            height: parent.height
                            radius: 4
                            color: root.level.faded ? "#73ffffff" : "#ffffff"
                            Behavior on width {
                                NumberAnimation {
                                    duration: 90
                                }
                            }
                        }
                    }
                    Label {
                        width: 42
                        height: 20
                        text: root.level.text
                        font.pixelSize: 12
                        color: "#ccffffff"
                    }
                }
                Glyph { // unread notifications
                    anchors.left: time.right
                    anchors.leftMargin: 7
                    y: time.y
                    height: time.height
                    text: "\u{f009a}"
                    font.pixelSize: 14
                    visible: opacity > 0
                    opacity: notch.belled
                    scale: 0.6 + 0.4 * notch.belled
                    MouseArea {
                        anchors.fill: parent
                        anchors.leftMargin: -4
                        anchors.rightMargin: -16
                        enabled: root.notifications.unread && !window.open
                        onClicked: root.toggle("notifications", window.modelData)
                    }
                }
                NotificationCard { // a new one, which the notch grows to show
                    id: message
                    // Keeps showing it while the notch shrinks back
                    property var latest: null
                    readonly property var wanted: root.notifications.shown
                    onWantedChanged: if (wanted) latest = wanted
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 32
                    width: 400
                    height: implicitHeight
                    item: latest
                    notifications: root.notifications
                    visible: opacity > 0
                    enabled: notch.telling
                    opacity: Math.max(0, notch.told * 2 - 1) * (1 - notch.opened)
                    onHoveredChanged: if (notch.telling || !hovered) root.notifications.hold = hovered
                }
                // Everything that shows when it's open. It keeps its size, and the notch opens up around it
                Item {
                    id: inner
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.max(notch.view.width, 230) + 40
                    height: parent.height
                    visible: opacity > 0
                    enabled: window.open
                    opacity: window.open ? 1 : 0
                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: window.growing ? 90 : 0
                            }
                            NumberAnimation {
                                duration: window.growing ? 260 : 130
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Item { // the row next to the clock
                        width: parent.width
                        height: 34
                        y: 4

                        Rectangle { // back to the first page
                            visible: window.page !== "main"
                            x: 14
                            anchors.verticalCenter: parent.verticalCenter
                            width: 32
                            height: 28
                            radius: 10
                            color: overBack.containsMouse ? "#33ffffff" : "transparent"
                            Glyph {
                                anchors.centerIn: parent
                                text: "\u{f0141}"
                                font.pixelSize: 20
                            }
                            Hover {
                                id: overBack
                                onClicked: {
                                    const up = window.page !== "settings" && (root.fromSettings || root.settingsPages.includes(window.page));
                                    root.fromSettings = false;
                                    root.popup = up ? "settings" : "main";
                                }
                            }
                        }
                        Label { // the date, which opens the calendar
                            visible: window.page === "main"
                            x: 30
                            height: parent.height
                            text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "ddd d MMMM")
                            color: overDate.containsMouse ? "#ffffff" : "#99ffffff"
                            font.pixelSize: 13
                            Hover {
                                id: overDate
                                onClicked: root.popup = "calendar"
                            }
                        }
                        Row {
                            visible: window.page === "main"
                            anchors.right: parent.right
                            anchors.rightMargin: 20
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Repeater {
                                model: [{ icon: "\u{f0493}", page: "settings" }, { icon: "\u{f00ed}", page: "calendar" }, { icon: "\u{f0425}", page: "power" }]
                                Rectangle {
                                    required property var modelData
                                    width: 28
                                    height: 28
                                    radius: 14
                                    color: overIcon.containsMouse ? "#33ffffff" : "#1affffff"
                                    Glyph {
                                        anchors.centerIn: parent
                                        text: parent.modelData.icon
                                        font.pixelSize: 15
                                    }
                                    Hover {
                                        id: overIcon
                                        onClicked: root.popup = parent.modelData.page
                                    }
                                }
                            }
                        }
                    }

                    NotchPage {
                        id: mainPage
                        current: window.page === "main"
                        width: 440
                        height: 54 + (searching ? Math.min(3.5, Math.max(1, Math.ceil(grid.count / grid.columns))) * grid.cellHeight : side.height)
                        readonly property bool searching: root.browsing || search.text.trim() !== ""

                        function start(app) {
                            if (!app)
                                return;
                            root.popup = "";
                            root.apps.launch(app.id);
                        }
                        function reset() {
                            root.browsing = false;
                            grid.currentIndex = 0;
                            grid.positionViewAtBeginning();
                        }
                        Connections {
                            target: root
                            function onQueryChanged() {
                                if (search.text !== root.query)
                                    search.text = root.query;
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: 42
                            radius: 14
                            color: "#1affffff"
                            Glyph {
                                x: 14
                                height: parent.height
                                text: "\u{f0349}"
                                color: "#99ffffff"
                            }
                            Label {
                                x: 42
                                height: parent.height
                                visible: search.text === ""
                                text: "Search apps"
                                color: "#66ffffff"
                                font.pixelSize: 15
                            }
                            TextInput {
                                id: search
                                x: 42
                                width: parent.width - 96
                                height: parent.height
                                verticalAlignment: TextInput.AlignVCenter
                                clip: true
                                color: "#ffffff"
                                selectionColor: "#66ffffff"
                                font.family: "Noto Sans"
                                font.pixelSize: 15
                                onTextChanged: {
                                    root.query = text;
                                    mainPage.reset();
                                }
                                Keys.onPressed: event => {
                                    const moves = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -grid.columns, [Qt.Key_Down]: grid.columns, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 };
                                    const by = event.modifiers === Qt.NoModifier || event.key === Qt.Key_Backtab ? moves[event.key] : undefined;
                                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                        if (mainPage.searching)
                                            mainPage.start(grid.model[grid.currentIndex]);
                                    } else if (by !== undefined && mainPage.searching) {
                                        grid.currentIndex = Math.max(0, Math.min(grid.count - 1, grid.currentIndex + by));
                                    } else if (event.key === Qt.Key_Down) {
                                        root.browsing = true;
                                    } else {
                                        return;
                                    }
                                    event.accepted = true;
                                }
                            }
                            Rectangle { // all apps, or back
                                anchors.right: parent.right
                                anchors.rightMargin: 5
                                anchors.verticalCenter: parent.verticalCenter
                                width: 36
                                height: 32
                                radius: 11
                                color: overAll.containsMouse ? "#33ffffff" : "transparent"
                                Glyph {
                                    anchors.centerIn: parent
                                    text: mainPage.searching ? "\u{f0156}" : "\u{f003b}"
                                    color: "#bfffffff"
                                }
                                Hover {
                                    id: overAll
                                    onClicked: {
                                        const showAll = !mainPage.searching;
                                        search.text = "";
                                        mainPage.reset();
                                        root.browsing = showAll;
                                    }
                                }
                            }
                        }

                        GridView {
                            id: grid
                            readonly property int columns: 4
                            y: 54
                            width: parent.width
                            height: parent.height - y
                            cellWidth: Math.floor(width / columns)
                            cellHeight: 100
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            visible: mainPage.searching
                            model: mainPage.searching ? root.apps.found(search.text) : []

                            delegate: Item {
                                id: tile
                                required property var modelData
                                required property int index
                                width: grid.cellWidth
                                height: grid.cellHeight
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 3
                                    radius: 14
                                    color: overTile.containsMouse ? "#29ffffff" : tile.GridView.isCurrentItem ? "#33ffffff" : "transparent"
                                    Image {
                                        id: picture
                                        anchors.horizontalCenter: parent.horizontalCenter
                                        y: 9
                                        width: 42
                                        height: 42
                                        sourceSize: Qt.size(84, 84)
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectFit
                                        source: root.apps.icon(tile.modelData.id)
                                    }
                                    Label {
                                        anchors.top: picture.bottom
                                        anchors.topMargin: 5
                                        x: 4
                                        width: parent.width - 8
                                        horizontalAlignment: Text.AlignHCenter
                                        wrapMode: Text.Wrap
                                        maximumLineCount: 2
                                        elide: Text.ElideRight
                                        text: tile.modelData.name
                                        font.pixelSize: 12
                                        lineHeight: 0.9
                                    }
                                    Hover {
                                        id: overTile
                                        onClicked: mainPage.start(tile.modelData)
                                    }
                                }
                            }
                        }
                        Nothing {
                            y: 54 + (grid.cellHeight - height) / 2
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: mainPage.searching && grid.count === 0
                            icon: "\u{f0980}"
                            text: "Nothing found"
                        }

                        Column {
                            id: side
                            y: 54
                            visible: !mainPage.searching
                            width: parent.width
                            spacing: 10
                            Grid {
                                id: tiles
                                readonly property int wide: (width - 56 - 2 * spacing) / 2
                                width: parent.width
                                columns: 3
                                spacing: 10
                                NotchTile {
                                    width: tiles.wide
                                    more: true
                                    icon: root.networkIcon
                                    name: root.network === "wired" ? "Wired" : "Wi-Fi"
                                    detail: root.network !== "none" ? root.networkName || "Connected" : root.radio ? "Not connected" : "Off"
                                    on: root.network === "wired" || root.radio
                                    onOpened: root.popup = "wifi"
                                    onSwitched: {
                                        if (root.network === "wired")
                                            root.popup = "wifi";
                                        else
                                            Quickshell.execDetached(["nmcli", "radio", "wifi", root.radio ? "off" : "on"]);
                                    }
                                }
                                NotchTile {
                                    width: tiles.wide
                                    icon: root.notifications.silent ? "\u{f009b}" : "\u{f009a}"
                                    name: "Silent"
                                    detail: root.notifications.silent ? "On" : "Off"
                                    on: root.notifications.silent
                                    onSwitched: root.notifications.silent = !root.notifications.silent
                                }
                                NotchTile {
                                    width: 56
                                    icon: "\u{f033e}"
                                    onSwitched: {
                                        root.popup = "";
                                        root.run("loginctl lock-session");
                                    }
                                }
                                NotchTile {
                                    width: tiles.wide
                                    more: true
                                    icon: on ? "\u{f00af}" : "\u{f00b2}"
                                    name: "Bluetooth"
                                    detail: !root.bluetooth ? "No adapter" : !on ? "Off" : root.headphones.length > 1 ? `${root.headphones.length} devices` : root.headphones[0]?.name ?? "Not connected"
                                    on: root.bluetooth?.enabled ?? false
                                    onOpened: root.popup = "bluetooth"
                                    onSwitched: if (root.bluetooth) root.bluetooth.enabled = !root.bluetooth.enabled
                                }
                                NotchTile {
                                    width: tiles.wide
                                    icon: root.awake ? "\u{f0176}" : "\u{f06ca}"
                                    name: "Keep awake"
                                    detail: root.awake ? "On" : "Off"
                                    on: root.awake
                                    onSwitched: root.awake = !root.awake
                                }
                                NotchTile {
                                    width: 56
                                    icon: "\u{f0594}"
                                    onSwitched: {
                                        root.popup = "";
                                        root.run("systemctl suspend");
                                    }
                                }
                            }
                            Loader {
                                width: parent.width
                                active: inner.visible
                                sourceComponent: volumeView
                            }
                            Rectangle { // apps that run in the background
                                visible: root.background.length > 0
                                width: parent.width
                                height: 48
                                radius: 20
                                color: "#14ffffff"
                                Label {
                                    x: 14
                                    width: icons.x - x - 8
                                    height: parent.height
                                    elide: Text.ElideRight
                                    property string pointed: "" // the app under the mouse
                                    id: backgroundName
                                    text: pointed || "In the background"
                                    color: pointed ? "#ffffff" : "#99ffffff"
                                    font.pixelSize: 13
                                }
                                Row {
                                    id: icons
                                    anchors.right: parent.right
                                    anchors.rightMargin: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 2
                                    Repeater {
                                        model: inner.visible ? root.background.slice(0, 8) : []
                                        Rectangle {
                                            id: app
                                            required property var modelData
                                            readonly property string called: modelData.tooltipTitle || modelData.title || modelData.id
                                            width: 34
                                            height: 34
                                            radius: 11
                                            color: overApp.containsMouse ? "#33ffffff" : "transparent"
                                            Image {
                                                anchors.centerIn: parent
                                                width: 20
                                                height: 20
                                                sourceSize: Qt.size(40, 40)
                                                readonly property string named: app.modelData.icon.startsWith("image://icon/") ? app.modelData.icon.slice(13).split("?")[0] : ""
                                                readonly property bool missing: named !== "" && !app.modelData.icon.includes("?path=") && Quickshell.iconPath(named, true) === ""
                                                source: missing ? "" : app.modelData.icon
                                                Glyph {
                                                    anchors.centerIn: parent
                                                    visible: parent.missing
                                                    text: "\u{f08c6}"
                                                    color: "#bfffffff"
                                                }
                                            }
                                            MouseArea {
                                                id: overApp
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                                onContainsMouseChanged: backgroundName.pointed = containsMouse ? app.called : backgroundName.pointed === app.called ? "" : backgroundName.pointed
                                                onClicked: event => { // a right click, or an app that has nothing else, opens its menu
                                                    if (app.modelData.hasMenu && (event.button === Qt.RightButton || app.modelData.onlyMenu)) {
                                                        root.trayItem = app.modelData;
                                                        root.popup = "tray";
                                                    } else {
                                                        app.modelData.activate();
                                                        root.popup = "";
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                            MediaCard {
                                width: parent.width
                            }
                            Rectangle { // the newest notifications
                                id: newest
                                readonly property var list: root.notifications.list
                                width: parent.width
                                height: news.height + 20
                                radius: 20
                                color: "#14ffffff"
                                Column {
                                    id: news
                                    x: 10
                                    y: 8
                                    width: parent.width - 20
                                    spacing: 6
                                    Item {
                                        width: parent.width
                                        height: 24
                                        Label {
                                            x: 6
                                            height: parent.height
                                            text: "Notifications"
                                            font.pixelSize: 13
                                            font.bold: true
                                        }
                                        Label {
                                            visible: newest.list.length > 0
                                            anchors.right: parent.right
                                            anchors.rightMargin: 6
                                            height: parent.height
                                            text: newest.list.length > 2 ? `Show all ${newest.list.length}` : "Show"
                                            color: overNews.containsMouse ? "#ffffff" : "#99ffffff"
                                            font.pixelSize: 12
                                            Hover {
                                                id: overNews
                                                onClicked: root.popup = "notifications"
                                            }
                                        }
                                    }
                                    Label {
                                        visible: newest.list.length === 0
                                        width: parent.width
                                        height: 30
                                        horizontalAlignment: Text.AlignHCenter
                                        text: "You're all caught up"
                                        color: "#66ffffff"
                                        font.pixelSize: 13
                                    }
                                    Repeater {
                                        model: inner.visible ? newest.list.slice(0, 2) : []
                                        NotificationCard {
                                            required property var modelData
                                            width: news.width
                                            height: implicitHeight
                                            item: modelData
                                            notifications: root.notifications
                                            now: clock.date
                                            lines: 1
                                            onOpened: root.popup = ""
                                        }
                                    }
                                }
                            }
                        }
                    }
                    NotchPage {
                        id: month
                        current: window.page === "calendar"
                        width: 294
                        height: 276
                        Loader {
                            active: inner.visible
                            sourceComponent: calendar
                        }
                    }
                    BluetoothList {
                        id: devices
                        current: window.page === "bluetooth"
                        onAdd: {
                            root.popup = "";
                            root.run("blueman-manager");
                        }
                    }
                    NotchPage {
                        id: powerPage
                        current: window.page === "power"
                        width: 190
                        height: 190
                        focus: current
                        Loader {
                            active: inner.visible && powerPage.current
                            focus: true
                            sourceComponent: powerView
                        }
                    }
                    NotificationList {
                        id: messages
                        current: window.page === "notifications"
                        notifications: root.notifications
                        now: clock.date
                        onDone: root.popup = ""
                    }
                    CapturePage {
                        id: capturePage
                        current: window.page === "capture"
                        capture: recorder
                        onDone: root.popup = ""
                        onCurrentChanged: if (current) forceActiveFocus()
                    }
                    TrayPage {
                        id: trayPage
                        current: window.page === "tray"
                        item: root.trayItem
                        onDone: root.popup = ""
                    }
                    SettingsView {
                        id: settingsView
                        settings: choices
                        page: window.page
                        onOpened: page => {
                            root.fromSettings = true;
                            root.popup = page;
                        }
                        onRun: command => {
                            root.popup = "";
                            root.run(command);
                        }
                    }
                    Wifi {
                        id: wifi
                        x: (inner.width - width) / 2
                        y: 50
                        visible: window.page === "wifi"
                        shown: window.open && root.popup === "wifi"
                        onDone: root.popup = ""
                    }
                }
            }
        }
    }

    // A click anywhere else closes the notch
    PanelWindow {
        visible: root.popup !== ""
        screen: root.popupScreen ?? Quickshell.screens[0]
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
            onPressed: root.popup = ""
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

        Rectangle {
            id: sound
            property bool choosing: false // which speakers to use
            height: parts.height + 22
            radius: 20
            color: "#14ffffff"
            Column {
                id: parts
                x: 14
                y: 10
                width: parent.width - 28
                spacing: 6
                Item {
                    width: parent.width
                    height: 22
                    Label {
                        height: parent.height
                        text: "Sound"
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Row {
                        anchors.right: parent.right
                        height: parent.height
                        spacing: 4
                        Label {
                            height: parent.height
                            text: root.muted ? "Muted" : `${Math.round(root.volume * 100)}%`
                            color: "#99ffffff"
                            font.pixelSize: 12
                        }
                        Glyph {
                            height: parent.height
                            text: sound.choosing ? "\u{f0140}" : "\u{f0142}"
                            color: overMore.containsMouse ? "#ffffff" : "#99ffffff"
                            Hover {
                                id: overMore
                                anchors.margins: -6
                                onClicked: sound.choosing = !sound.choosing
                            }
                        }
                    }
                }
                Rectangle {
                    id: bar
                    readonly property real level: Math.min(1, root.volume)
                    width: parent.width
                    height: 26
                    radius: 13
                    color: "#1fffffff"
                    Rectangle {
                        width: parent.height + (parent.width - parent.height) * bar.level
                        height: parent.height
                        radius: 13
                        color: root.muted ? "#73ffffff" : "#ffffff"
                    }
                    MouseArea {
                        anchors.fill: parent
                        function follow(x) {
                            root.setVolume((x - height) / (width - height));
                        }
                        onPressed: event => follow(event.x)
                        onPositionChanged: event => follow(event.x)
                        onWheel: event => root.setVolume(root.volume + (event.angleDelta.y > 0 ? 0.05 : -0.05))
                    }
                    Glyph { // mutes it
                        width: 26
                        height: parent.height
                        text: root.volumeIcon
                        color: "#08080c"
                        font.pixelSize: 15
                        MouseArea {
                            anchors.fill: parent
                            onClicked: if (root.sink?.audio) root.sink.audio.muted = !root.sink.audio.muted
                        }
                    }
                }
                Column {
                    visible: sound.choosing
                    width: parent.width
                    Repeater {
                        model: root.outputs
                        Rectangle {
                            id: output
                            required property var modelData
                            width: parent.width
                            height: 34
                            radius: 11
                            color: choose.containsMouse ? "#29ffffff" : "transparent"
                            Glyph {
                                x: 10
                                height: parent.height
                                text: root.outputIcon(output.modelData)
                                color: "#bfffffff"
                            }
                            Label {
                                x: 38
                                width: parent.width - 76
                                height: parent.height
                                elide: Text.ElideRight
                                text: root.outputName(output.modelData)
                                font.pixelSize: 13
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
                    Rectangle {
                        width: parent.width
                        height: 34
                        radius: 11
                        color: overSound.containsMouse ? "#29ffffff" : "transparent"
                        Glyph {
                            x: 10
                            height: parent.height
                            text: "\u{f0493}"
                            color: "#bfffffff"
                        }
                        Label {
                            x: 38
                            height: parent.height
                            text: "More sound settings"
                            color: "#b3ffffff"
                            font.pixelSize: 13
                        }
                        Hover {
                            id: overSound
                            onClicked: {
                                root.popup = "";
                                root.run("pavucontrol");
                            }
                        }
                    }
                }
            }
        }
    }

    Component {
        id: powerView

        Column {
            id: powerList
            property int current: -1 // picked with the arrow keys
            function choose(it) {
                if (it.ask && root.confirming !== it.name) {
                    root.confirming = it.name;
                    return;
                }
                root.popup = "";
                if (it.exit)
                    Hyprland.dispatch("hl.dsp.exit()");
                else
                    root.run(it.run);
            }
            function move(steps) {
                const count = root.power.length;
                root.confirming = "";
                current = current < 0 ? (steps > 0 ? 0 : count - 1) : (current + steps + count) % count;
            }
            focus: true
            Keys.onUpPressed: move(-1)
            Keys.onDownPressed: move(1)
            Keys.onReturnPressed: if (current >= 0) choose(root.power[current])
            Keys.onEnterPressed: if (current >= 0) choose(root.power[current])
            Connections { // the same menu can open again before it has closed
                target: root
                function onPopupChanged() {
                    powerList.current = -1;
                }
            }

            Repeater {
                model: root.power
                Rectangle {
                    id: action
                    required property var modelData
                    required property int index
                    readonly property bool sure: root.confirming === modelData.name
                    width: 190
                    height: 38
                    radius: 11
                    color: sure ? "#ff8fa3" : choice.containsMouse || powerList.current === index ? "#29ffffff" : "transparent"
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
                        onClicked: powerList.choose(action.modelData)
                    }
                }
            }
        }
    }
}
