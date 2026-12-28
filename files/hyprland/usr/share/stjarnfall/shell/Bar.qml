// The notch at the top of the screen. It shows the clock, and grows when it's clicked: a search bar for apps,
// the calendar, volume, Wi-Fi, notifications and power
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Pipewire
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    required property var notifications
    required property var assistant

    property string popup: "" // the open page: "main", "assistant", "wifi", "notifications" or "power"
    property string query: "" // what is typed in the search bar
    property string confirming: "" // restart and shut down need a second click
    onPopupChanged: confirming = ""
    property var popupScreen: null
    property string network: "none" // "wifi", "wired" or "none"
    property int signal: 0

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property bool muted: sink?.audio?.muted ?? true
    readonly property real volume: sink?.audio?.volume ?? 0
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && n.audio)
    readonly property string volumeIcon: muted ? "\u{f0581}" : volume < 0.34 ? "\u{f057f}" : volume < 0.67 ? "\u{f0580}" : "\u{f057e}"
    readonly property string networkIcon: network === "wired" ? "\u{f0200}" : network === "none" ? "\u{f092d}"
        : ["\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"][Math.min(3, Math.floor(signal / 25))]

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
        if (root.popup === "")
            root.query = "";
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

    IpcHandler {
        target: "bar"
        function popup(kind: string): void {
            root.toggle(["assistant", "wifi", "notifications", "power"].includes(kind) ? kind : "main", root.focusedScreen());
        }
        function search(text: string): void { // opens it with something typed in
            if (root.popup !== "main")
                root.toggle("main", root.focusedScreen());
            root.query = text;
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
            property bool growing: false // set before "open", so the animations start with the right speed
            property string page: "main" // keeps showing the last page while it closes
            onWantedChanged: {
                if (wanted)
                    page = wanted;
                if (wanted === "main") {
                    mainPage.reset();
                    search.forceActiveFocus();
                }
                if (wanted === "assistant")
                    talk.start();
                if (wanted === "notifications")
                    root.notifications.read();
                growing = wanted !== "";
                open = growing;
            }

            screen: modelData
            color: "transparent"
            anchors.top: true
            implicitWidth: 800 // room for the open notch and its shadow; only the notch itself takes clicks
            implicitHeight: 640
            exclusiveZone: 28
            WlrLayershell.namespace: "stjarnfall-bar"
            WlrLayershell.layer: open ? WlrLayer.Overlay : WlrLayer.Top
            WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region {
                item: notch
            }

            Notch {
                id: notch
                visible: !root.assistant.aside // out of the way while the assistant looks at the screen
                readonly property Item view: window.page === "wifi" ? wifi : window.page === "power" ? powerPage : window.page === "notifications" ? messages : window.page === "assistant" ? talk : mainPage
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

                width: mix(mixTold(time.implicitWidth + 32 + 12 * hover + 22 * belled, message.width + 20), pageWidth)
                height: mix(mixTold(28 + 3 * hover, message.y + message.height + 10), pageHeight)
                corner: mix(mixTold(12, 24), 28)
                flare: 8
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
                    anchors.horizontalCenterOffset: -11 * notch.belled
                    y: notch.mix(notch.mixTold(-3 + 1.5 * notch.hover, 0), 4)
                    height: 34
                    text: Qt.formatDateTime(clock.date, "HH:mm")
                    font.bold: true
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
                                onClicked: root.popup = "main"
                            }
                        }
                        Label {
                            visible: window.page === "main"
                            anchors.right: parent.right
                            anchors.rightMargin: 24
                            height: parent.height
                            text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "dddd d MMMM")
                            color: "#99ffffff"
                            font.pixelSize: 13
                        }
                    }

                    NotchPage {
                        id: mainPage
                        current: window.page === "main"
                        width: 638
                        height: 54 + (searching ? Math.min(3.5, Math.max(askHeight > 0 ? 0 : 1, Math.ceil(grid.count / grid.columns))) * grid.cellHeight + askHeight : Math.max(month.height, side.height) + (news.visible ? 44 : 0))
                        property bool browsing: false // showing all apps
                        readonly property int askHeight: root.assistant.usable && search.text.trim() !== "" ? 50 : 0
                        function ask() { // the assistant
                            const text = search.text;
                            root.popup = "assistant";
                            root.assistant.ask(text);
                        }
                        readonly property bool searching: browsing || search.text.trim() !== ""

                        function start(app) {
                            if (!app)
                                return;
                            root.popup = "";
                            root.apps.launch(app.id);
                        }
                        function reset() {
                            browsing = false;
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
                                text: root.assistant.usable ? "Search apps, or ask something" : "Search apps"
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
                                        if (mainPage.askHeight > 0 && (grid.count === 0 || event.modifiers & Qt.ControlModifier))
                                            mainPage.ask();
                                        else if (mainPage.searching)
                                            mainPage.start(grid.model[grid.currentIndex]);
                                    } else if (by !== undefined && mainPage.searching) {
                                        grid.currentIndex = Math.max(0, Math.min(grid.count - 1, grid.currentIndex + by));
                                    } else if (event.key === Qt.Key_Down) {
                                        mainPage.browsing = true;
                                    } else {
                                        return;
                                    }
                                    event.accepted = true;
                                }
                            }
                            Rectangle { // all apps, or back to the calendar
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
                                        mainPage.browsing = showAll;
                                    }
                                }
                            }
                        }

                        GridView {
                            id: grid
                            readonly property int columns: 6
                            y: 54
                            width: parent.width
                            height: parent.height - y - mainPage.askHeight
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
                        Label {
                            y: 54
                            width: parent.width
                            height: grid.cellHeight
                            horizontalAlignment: Text.AlignHCenter
                            visible: mainPage.searching && grid.count === 0 && mainPage.askHeight === 0
                            text: "No apps found"
                            color: "#80ffffff"
                        }
                        Item { // how far the assistant's model is
                            id: news
                            visible: !mainPage.searching && root.assistant.installing !== ""
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 30
                            Label {
                                height: 20
                                width: parent.width
                                elide: Text.ElideRight
                                text: root.assistant.installing
                                color: overNews.containsMouse ? "#ffffff" : "#99ffffff"
                                font.pixelSize: 12
                            }
                            Rectangle {
                                anchors.bottom: parent.bottom
                                width: parent.width
                                height: 3
                                radius: 1.5
                                color: "#26ffffff"
                                Rectangle {
                                    width: parent.width * root.assistant.progress
                                    height: parent.height
                                    radius: 1.5
                                    color: "#ffffff"
                                }
                            }
                            Hover {
                                id: overNews
                                onClicked: root.popup = "assistant"
                            }
                        }
                        Rectangle { // asks the assistant instead
                            visible: mainPage.askHeight > 0
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 44
                            radius: 14
                            color: overAsk.containsMouse ? "#29ffffff" : grid.count === 0 ? "#33ffffff" : "transparent"
                            Image {
                                x: 13
                                anchors.verticalCenter: parent.verticalCenter
                                width: 20
                                height: 20
                                sourceSize: Qt.size(40, 40)
                                source: "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg"
                            }
                            Label {
                                x: 42
                                width: parent.width - 150
                                height: parent.height
                                elide: Text.ElideRight
                                text: `Ask “${search.text.trim()}”`
                            }
                            Label {
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                height: parent.height
                                text: grid.count === 0 ? "Enter" : "Ctrl + Enter"
                                color: "#80ffffff"
                                font.pixelSize: 12
                            }
                            Hover {
                                id: overAsk
                                onClicked: mainPage.ask()
                            }
                        }

                        Loader {
                            id: month
                            y: 54
                            visible: !mainPage.searching
                            active: inner.visible
                            sourceComponent: calendar
                            height: 276
                        }
                        Column {
                            id: side
                            y: 54
                            visible: !mainPage.searching
                            anchors.right: parent.right
                            width: 320
                            spacing: 14
                            Row {
                                spacing: 10
                                NotchButton {
                                    icon: root.networkIcon
                                    name: root.network === "wired" ? "Wired" : "Wi-Fi"
                                    onPressed: root.popup = "wifi"
                                }
                                NotchButton {
                                    icon: root.notifications.silent ? "\u{f009b}" : "\u{f009a}"
                                    name: root.notifications.silent ? "Silent" : "Notifications"
                                    lit: root.notifications.unread
                                    onPressed: event => {
                                        if (event.button === Qt.RightButton)
                                            root.notifications.silent = !root.notifications.silent;
                                        else
                                            root.popup = "notifications";
                                    }
                                }
                                NotchButton {
                                    icon: "\u{f0425}"
                                    name: "Power"
                                    onPressed: root.popup = "power"
                                }
                            }
                            Loader {
                                active: inner.visible
                                sourceComponent: volumeView
                            }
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
                    AssistantPage {
                        id: talk
                        current: window.page === "assistant"
                        assistant: root.assistant
                    }
                    NotificationList {
                        id: messages
                        current: window.page === "notifications"
                        notifications: root.notifications
                        now: clock.date
                        onDone: root.popup = ""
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
