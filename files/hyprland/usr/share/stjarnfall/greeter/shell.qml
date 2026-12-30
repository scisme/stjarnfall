// The login screen. greetd checks the password; this only asks for it
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Greetd
import Quickshell.Wayland

ShellRoot {
    id: root

    property var users: [] // { name, title }
    property int chosen: 0
    readonly property var user: users[chosen] ?? null
    property string answer: "" // the password, until greetd asks for it
    property bool busy: false
    property string question: "" // anything else greetd asks for, such as a one-time code
    property bool secret: true
    property string message: ""
    property bool problem: false
    signal refused

    function submit(text) {
        if (root.busy || !root.user)
            return;
        root.message = "";
        root.busy = true;
        if (root.question !== "") {
            root.question = "";
            Greetd.respond(text);
        } else {
            root.answer = text;
            Greetd.createSession(root.user.name);
        }
    }
    function fail(text) {
        root.answer = "";
        root.question = "";
        root.secret = true;
        root.busy = false;
        root.message = text;
        root.problem = true;
        root.refused();
    }
    function choose(index) {
        if (root.busy)
            return;
        if (root.question !== "")
            Greetd.cancelSession();
        root.question = "";
        root.secret = true;
        root.message = "";
        root.chosen = index;
    }

    Connections {
        target: Greetd
        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (!responseRequired) {
                root.message = message;
                root.problem = error;
            } else if (root.answer !== "" && !echoResponse) {
                const answer = root.answer;
                root.answer = "";
                Greetd.respond(answer);
            } else {
                root.question = message.replace(/:\s*$/, "") || "Answer";
                root.secret = !echoResponse;
                root.busy = false;
            }
        }
        function onAuthFailure(message) {
            root.fail("Wrong password");
        }
        function onError(error) {
            root.fail(`Couldn't log in: ${error}`);
        }
        function onReadyToLaunch() {
            last.setText(root.user.name + "\n");
            root.message = "";
            leave.start();
        }
    }
    Timer { // lets the card fade out first
        id: leave
        interval: 260
        onTriggered: Greetd.launch(["start-hyprland"], ["XDG_SESSION_TYPE=wayland", "XDG_CURRENT_DESKTOP=Hyprland"])
    }

    FileView {
        id: last
        path: "/var/lib/greetd/last-user"
        blockLoading: true
        printErrors: false
    }
    FileView {
        path: "/etc/passwd"
        blockLoading: true
        onLoaded: {
            root.users = text().split("\n").map(line => line.split(":"))
                .filter(f => f.length >= 7 && Number(f[2]) >= 1000 && Number(f[2]) < 60000 && !/(nologin|false)$/.test(f[6]))
                .map(f => ({ name: f[0], title: f[4].split(",")[0] || f[0] }));
            root.chosen = Math.max(0, root.users.findIndex(u => u.name === last.text().trim()));
        }
    }
    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    // Tells stjarnfall-greeter that the login screen is up
    Process {
        id: ready
        command: ["touch", "/var/lib/greetd/login/ready"]
    }

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText
        font.family: "Noto Sans"
        horizontalAlignment: Text.AlignHCenter
    }
    component Glyph: Text {
        color: "#ffffff"
        font.family: "Symbols Nerd Font"
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: window
            required property var modelData
            readonly property bool main: modelData === Quickshell.screens[0]
            screen: modelData
            color: "#4d08080c" // Hyprland blurs the wallpaper behind this, see hyprland.lua
            exclusionMode: ExclusionMode.Ignore
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            WlrLayershell.namespace: "stjarnfall-login"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: main ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            onBackingWindowVisibleChanged: if (backingWindowVisible) ready.running = true

            Item {
                id: scene
                visible: window.main
                anchors.fill: parent
                property real shown: 0
                readonly property real fit: Math.min(1, height / 860) // smaller on small screens
                opacity: shown
                Component.onCompleted: shown = 1
                Behavior on shown {
                    NumberAnimation {
                        duration: leave.running ? 240 : 500
                        easing.type: Easing.OutCubic
                    }
                }
                Connections {
                    target: leave
                    function onRunningChanged() {
                        if (leave.running)
                            scene.shown = 0;
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height * 0.14
                    scale: scene.fit
                    transformOrigin: Item.Top
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Qt.formatDateTime(clock.date, "HH:mm")
                        font.pixelSize: 112
                        font.weight: Font.Light
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: clock.date.toLocaleDateString(Qt.locale("en_GB"), "dddd d MMMM")
                        color: "#ccffffff"
                        font.pixelSize: 22
                    }
                }

                Rectangle {
                    id: card
                    property real shake: 0
                    x: (parent.width - width) / 2 + shake
                    y: parent.height * 0.44 + (1 - scene.shown) * 24
                    scale: scene.fit
                    transformOrigin: Item.Top
                    width: 380
                    height: inside.height + 56
                    radius: 28
                    color: "#6608080c"
                    border.width: 1
                    border.color: "#33ffffff"

                    SequentialAnimation {
                        id: shaking
                        NumberAnimation { target: card; property: "shake"; to: -10; duration: 60 }
                        NumberAnimation { target: card; property: "shake"; to: 9; duration: 70 }
                        NumberAnimation { target: card; property: "shake"; to: -5; duration: 70 }
                        NumberAnimation { target: card; property: "shake"; to: 0; duration: 80 }
                    }
                    Connections {
                        target: root
                        function onRefused() {
                            field.text = "";
                            shaking.restart();
                        }
                    }

                    Column {
                        id: inside
                        x: 28
                        y: 28
                        width: parent.width - 56
                        spacing: 16

                        Image {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 72
                            height: 72
                            sourceSize: Qt.size(144, 144)
                            source: "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg"
                        }
                        Label {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.user?.title ?? "No user found"
                            font.pixelSize: 22
                            font.bold: true
                        }
                        Row { // only when several people use the computer
                            anchors.horizontalCenter: parent.horizontalCenter
                            visible: root.users.length > 1
                            spacing: 6
                            Repeater {
                                model: root.users.length > 1 ? root.users : []
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    width: who.implicitWidth + 42
                                    height: 28
                                    radius: 14
                                    color: index === root.chosen ? "#ffffff" : pick.containsMouse ? "#33ffffff" : "#1affffff"
                                    Glyph {
                                        x: 11
                                        height: parent.height
                                        text: "\u{f0004}"
                                        color: who.color
                                        font.pixelSize: 14
                                    }
                                    Label {
                                        id: who
                                        x: 31
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: parent.modelData.name
                                        color: parent.index === root.chosen ? "#08080c" : "#ffffff"
                                        font.pixelSize: 13
                                    }
                                    MouseArea {
                                        id: pick
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: root.choose(parent.index)
                                    }
                                }
                            }
                        }
                        Rectangle {
                            width: parent.width
                            height: 48
                            radius: 16
                            color: "#1fffffff"
                            border.width: 1
                            border.color: field.activeFocus ? "#80ffffff" : "#33ffffff"
                            opacity: root.busy ? 0.6 : 1
                            Glyph {
                                x: 16
                                height: parent.height
                                text: root.secret ? "\u{f033e}" : "\u{f030c}"
                                color: "#99ffffff"
                                font.pixelSize: 17
                            }
                            Label {
                                x: 44
                                anchors.verticalCenter: parent.verticalCenter
                                visible: field.text === ""
                                text: root.busy ? "Logging in…" : root.question || "Password"
                                color: "#80ffffff"
                                font.pixelSize: 15
                            }
                            TextInput {
                                id: field
                                x: 44
                                width: parent.width - 100
                                height: parent.height
                                focus: true
                                clip: true
                                verticalAlignment: TextInput.AlignVCenter
                                readOnly: root.busy
                                echoMode: root.secret ? TextInput.Password : TextInput.Normal
                                passwordCharacter: "●"
                                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                                color: "#ffffff"
                                selectionColor: "#66ffffff"
                                font.family: "Noto Sans"
                                font.pixelSize: 15
                                onAccepted: {
                                    if (text === "" || root.busy)
                                        return;
                                    const entered = text;
                                    text = "";
                                    root.submit(entered);
                                }
                                Keys.onEscapePressed: text = ""
                            }
                            Rectangle {
                                anchors.right: parent.right
                                anchors.rightMargin: 7
                                anchors.verticalCenter: parent.verticalCenter
                                width: 34
                                height: 34
                                radius: 12
                                color: field.text !== "" ? "#ffffff" : "#1affffff"
                                Behavior on color {
                                    ColorAnimation {
                                        duration: 150
                                    }
                                }
                                Glyph {
                                    anchors.centerIn: parent
                                    text: "\u{f0142}"
                                    color: field.text !== "" ? "#08080c" : "#80ffffff"
                                    font.pixelSize: 22
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: field.accepted()
                                }
                            }
                        }
                        Label {
                            width: parent.width
                            visible: text !== ""
                            wrapMode: Text.Wrap
                            text: root.message
                            color: root.problem ? "#ff8fa3" : "#ccffffff"
                            font.pixelSize: 13
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: 24
                    spacing: 8
                    Repeater {
                        model: [
                            { name: "Sleep", icon: "\u{f04b2}", run: ["systemctl", "suspend"] },
                            { name: "Restart", icon: "\u{f0709}", run: ["systemctl", "reboot"] },
                            { name: "Shut down", icon: "\u{f0425}", run: ["systemctl", "poweroff"] }
                        ]
                        Rectangle {
                            id: action
                            required property var modelData
                            width: wide.implicitWidth + 52
                            height: 40
                            radius: 14
                            color: over.containsMouse ? "#66303038" : "#6608080c"
                            border.width: 1
                            border.color: "#33ffffff"
                            Glyph {
                                x: 14
                                height: parent.height
                                text: action.modelData.icon
                                font.pixelSize: 17
                            }
                            Label {
                                id: wide
                                x: 38
                                height: parent.height
                                verticalAlignment: Text.AlignVCenter
                                text: action.modelData.name
                                font.pixelSize: 13
                            }
                            MouseArea {
                                id: over
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Quickshell.execDetached(action.modelData.run)
                            }
                        }
                    }
                }
            }
        }
    }
}
