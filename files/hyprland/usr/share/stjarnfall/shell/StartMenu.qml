// The start menu: search, categories, all apps and the power buttons
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root
    required property var apps
    property bool open: false
    property var onScreen: null
    property real centerX: 0
    property string category: "All apps"
    property string confirming: "" // restart and shut down need a second click

    readonly property var categories: [
        { name: "All apps", icon: "\u{f003b}", match: [] },
        { name: "Games", icon: "\u{f0297}", match: ["Game"] },
        { name: "Internet", icon: "\u{f059f}", match: ["Network", "WebBrowser", "Chat", "InstantMessaging"] },
        { name: "Office", icon: "\u{f0219}", match: ["Office", "TextEditor"] },
        { name: "Media", icon: "\u{f040a}", match: ["AudioVideo", "Audio", "Video", "Graphics"] },
        { name: "Tools", icon: "\u{f05b7}", match: ["Utility", "Development"] },
        { name: "System", icon: "\u{f0493}", match: ["System", "Settings"] }
    ]
    readonly property var power: [
        { name: "Lock", icon: "\u{f033e}", run: "loginctl lock-session" },
        { name: "Sleep", icon: "\u{f04b2}", run: "systemctl suspend" },
        { name: "Log out", icon: "\u{f0343}", ask: true, exit: true },
        { name: "Restart", icon: "\u{f0709}", ask: true, run: "systemctl reboot" },
        { name: "Shut down", icon: "\u{f0425}", ask: true, run: "systemctl poweroff" }
    ]

    function toggle(screen, x) {
        if (!root.open) {
            root.onScreen = screen;
            root.centerX = x;
            root.category = "All apps";
            root.confirming = "";
            search.text = "";
            grid.currentIndex = 0;
            grid.positionViewAtBeginning();
        }
        root.open = !root.open;
    }
    function start(id) {
        root.open = false;
        root.apps.launch(id);
    }
    // Names that begin with the search text come first
    function found(text) {
        const wanted = text.trim().toLowerCase();
        if (!wanted) {
            const match = root.categories.find(c => c.name === root.category)?.match ?? [];
            return match.length === 0 ? root.apps.all : root.apps.all.filter(a => (a.categories ?? []).some(c => match.includes(c)));
        }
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
        return root.apps.all.map(app => [rank(app), app]).filter(p => p[0] < 9).sort((a, b) => a[0] - b[0]).map(p => p[1]);
    }

    IpcHandler {
        target: "start"
        function toggle(): void {
            const screen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0];
            root.toggle(screen, screen.width / 2);
        }
        function find(text: string): string {
            return root.found(text).slice(0, 5).map(a => a.name).join(", ");
        }
        function count(): string {
            return root.categories.map(c => {
                root.category = c.name;
                return `${c.name} ${root.found("").length}`;
            }).join(", ");
        }
    }

    SlidePanel {
        id: panel
        fromTop: false
        shown: root.open
        onDismissed: root.open = false
        screen: root.onScreen ?? Quickshell.screens[0]

        Rectangle {
            id: card
            x: Math.max(8, Math.min(parent.width - width - 8, root.centerX - width / 2))
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10 - (1 - panel.slide) * (height + 10)
            width: 660
            height: 560
            radius: 22
            color: "#8c08080c"
            border.width: 1
            border.color: "#33ffffff"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: root.confirming = ""
            }

            Rectangle {
                id: field
                x: 16
                y: 16
                width: parent.width - 32
                height: 42
                radius: 14
                color: "#1affffff"
                Text {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    text: "\u{f0349}"
                    color: "#99ffffff"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 18
                }
                Text {
                    x: 42
                    anchors.verticalCenter: parent.verticalCenter
                    visible: search.text === ""
                    text: "Search apps"
                    color: "#66ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 15
                }
                TextInput {
                    id: search
                    x: 42
                    width: parent.width - 56
                    anchors.verticalCenter: parent.verticalCenter
                    focus: true
                    clip: true
                    color: "#ffffff"
                    selectionColor: "#66ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 15
                    onTextChanged: grid.currentIndex = 0
                    Keys.onPressed: event => {
                        const moves = { [Qt.Key_Left]: -1, [Qt.Key_Right]: 1, [Qt.Key_Up]: -grid.columns, [Qt.Key_Down]: grid.columns, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 };
                        if (event.key === Qt.Key_Escape)
                            root.open = false;
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            const app = grid.model[grid.currentIndex];
                            if (app)
                                root.start(app.id);
                        } else if (moves[event.key] !== undefined && event.modifiers === Qt.NoModifier || event.key === Qt.Key_Backtab)
                            grid.currentIndex = Math.max(0, Math.min(grid.count - 1, grid.currentIndex + moves[event.key]));
                        else
                            return;
                        event.accepted = true;
                    }
                }
            }

            Column {
                id: side
                x: 16
                anchors.top: field.bottom
                anchors.topMargin: 14
                width: 140
                spacing: 2

                Repeater {
                    model: root.categories

                    Rectangle {
                        required property var modelData
                        readonly property bool chosen: root.category === modelData.name && search.text === ""
                        width: side.width
                        height: 36
                        radius: 11
                        color: chosen ? "#ffffff" : pick.containsMouse ? "#24ffffff" : "transparent"
                        Text {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.icon
                            color: parent.chosen ? "#08080c" : "#bfffffff"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 17
                        }
                        Text {
                            x: 40
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.name
                            color: parent.chosen ? "#08080c" : "#ffffff"
                            font.family: "Noto Sans"
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: pick
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                search.text = "";
                                root.category = parent.modelData.name;
                                grid.currentIndex = 0;
                                grid.positionViewAtBeginning();
                            }
                        }
                    }
                }
            }

            GridView {
                id: grid
                readonly property int columns: 4
                anchors.left: side.right
                anchors.leftMargin: 14
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.top: side.top
                anchors.bottom: footer.top
                anchors.bottomMargin: 10
                cellWidth: Math.floor(width / columns)
                cellHeight: 104
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: root.found(search.text)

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
                        color: over.containsMouse ? "#29ffffff" : tile.GridView.isCurrentItem && search.text !== "" ? "#33ffffff" : "transparent"
                        Image {
                            id: picture
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 10
                            width: 44
                            height: 44
                            sourceSize: Qt.size(88, 88)
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                            source: panel.visible ? root.apps.icon(tile.modelData.id) : ""
                        }
                        Text {
                            anchors.top: picture.bottom
                            anchors.topMargin: 6
                            x: 4
                            width: parent.width - 8
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 2
                            elide: Text.ElideRight
                            text: tile.modelData.name
                            textFormat: Text.PlainText
                            color: "#ffffff"
                            font.family: "Noto Sans"
                            font.pixelSize: 12
                            lineHeight: 0.9
                        }
                        Rectangle { // kept in the dock
                            visible: root.apps.pinned.includes(tile.modelData.id)
                            x: parent.width - 14
                            y: 8
                            width: 5
                            height: 5
                            radius: 2.5
                            color: "#99ffffff"
                        }
                        MouseArea {
                            id: over
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton
                            onClicked: event => {
                                const id = tile.modelData.id;
                                if (event.button === Qt.RightButton)
                                    root.apps.keep(id, !root.apps.pinned.includes(id));
                                else
                                    root.start(id);
                            }
                        }
                    }
                }
            }
            Text {
                anchors.centerIn: grid
                visible: grid.count === 0
                text: "Nothing found"
                color: "#80ffffff"
                font.family: "Noto Sans"
                font.pixelSize: 14
            }

            Item {
                id: footer
                x: 16
                width: parent.width - 32
                height: 52
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                Rectangle {
                    width: parent.width
                    height: 1
                    color: "#1fffffff"
                }
                Text {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: Quickshell.env("USER") ?? ""
                    color: "#ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 14
                    font.bold: true
                }
                Text {
                    x: 120
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Right-click an app to add or remove it in the dock"
                    visible: root.confirming === ""
                    color: "#66ffffff"
                    font.family: "Noto Sans"
                    font.pixelSize: 11
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4

                    Repeater {
                        model: root.power

                        Rectangle {
                            id: action
                            required property var modelData
                            readonly property bool sure: root.confirming === modelData.name
                            width: sure ? sureText.implicitWidth + 24 : 36
                            height: 36
                            radius: 12
                            color: sure ? "#ff8fa3" : press.containsMouse ? "#29ffffff" : "transparent"
                            Behavior on width {
                                NumberAnimation {
                                    duration: 160
                                    easing.type: Easing.OutCubic
                                }
                            }
                            Text {
                                visible: !action.sure
                                anchors.centerIn: parent
                                text: action.modelData.icon
                                color: "#d9ffffff"
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 18
                            }
                            Text {
                                id: sureText
                                visible: action.sure
                                anchors.centerIn: parent
                                text: `${action.modelData.name}?`
                                color: "#08080c"
                                font.family: "Noto Sans"
                                font.pixelSize: 13
                                font.bold: true
                            }
                            MouseArea {
                                id: press
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: {
                                    const it = action.modelData;
                                    if (it.ask && !action.sure) {
                                        root.confirming = it.name;
                                        return;
                                    }
                                    root.open = false;
                                    Hyprland.dispatch(it.exit ? "hl.dsp.exit()" : `hl.dsp.exec_cmd("${it.run}")`);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
