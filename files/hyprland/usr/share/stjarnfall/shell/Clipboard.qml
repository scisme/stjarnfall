// The clipboard history, opened with Super+Shift+V: search, and click or press Enter to copy something again
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Scope {
    id: root
    required property var bar // knows which screen is in use
    property bool open: false
    property var onScreen: null
    property var items: []

    function toggle() {
        if (!root.open) {
            root.onScreen = root.bar.focusedScreen();
            search.text = "";
            list.currentIndex = 0;
            list.positionViewAtBeginning();
            history.running = true;
        }
        root.open = !root.open;
    }
    function copy(item) {
        root.open = false;
        Hyprland.dispatch(`hl.dsp.exec_cmd("cliphist decode ${item.id} | wl-copy")`); // the number only, never the text
    }
    function icon(item) { // a picture, a link, a color or text
        return item.image ? "\u{f02e9}" : /^(https?:\/\/|www\.)\S+$/i.test(item.text) ? "\u{f0339}"
            : /^#([0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(item.text) ? "\u{f03d8}" : "\u{f0219}";
    }
    function found(text) {
        const wanted = text.trim().toLowerCase();
        return wanted ? root.items.filter(i => i.text.toLowerCase().includes(wanted)) : root.items;
    }

    // Each line is a number, a tab and the beginning of the text. The newest comes first
    Process {
        id: history
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: root.items = text.split("\n").map(line => line.match(/^(\d+)\t(.*)$/)).filter(m => m).map(m => {
                const image = m[2].match(/^\[\[ binary data (.+) (\w+) (\d+)x(\d+) \]\]$/);
                return { id: m[1], image: image !== null, text: image ? `Image, ${image[3]} × ${image[4]}` : m[2].trim() };
            })
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle(): void {
            root.toggle();
        }
        function count(): int {
            return root.items.length;
        }
    }

    SlidePanel {
        id: panel
        shown: root.open
        onDismissed: root.open = false
        screen: root.onScreen ?? Quickshell.screens[0]

        Rectangle {
            x: (parent.width - width) / 2
            y: 36 - (1 - panel.slide) * (height + 36)
            width: 520
            height: 460
            radius: 22
            color: "#8c08080c"
            border.width: 1
            border.color: "#33ffffff"

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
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
                    text: "Search clipboard history"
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
                    onTextChanged: list.currentIndex = 0
                    Keys.onPressed: event => {
                        const moves = { [Qt.Key_Up]: -1, [Qt.Key_Down]: 1, [Qt.Key_Tab]: 1, [Qt.Key_Backtab]: -1 };
                        if (event.key === Qt.Key_Escape)
                            root.open = false;
                        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            const item = list.model[list.currentIndex];
                            if (item)
                                root.copy(item);
                        } else if (moves[event.key] !== undefined)
                            list.currentIndex = Math.max(0, Math.min(list.count - 1, list.currentIndex + moves[event.key]));
                        else
                            return;
                        event.accepted = true;
                    }
                }
            }

            ListView {
                id: list
                x: 16
                width: parent.width - 32
                anchors.top: field.bottom
                anchors.topMargin: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                spacing: 2
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                highlightMoveDuration: 120
                model: root.found(search.text)

                delegate: Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: list.width
                    height: 38
                    radius: 11
                    color: ListView.isCurrentItem ? "#33ffffff" : over.containsMouse ? "#1fffffff" : "transparent"
                    Text {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.icon(row.modelData)
                        color: "#99ffffff"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 17
                    }
                    Text {
                        x: 42
                        width: parent.width - 54
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.text
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        color: "#ffffff"
                        font.family: "Noto Sans"
                        font.pixelSize: 14
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.copy(row.modelData)
                    }
                }
            }
            Nothing {
                anchors.centerIn: list
                visible: list.count === 0
                icon: search.text === "" ? "\u{f014c}" : "\u{f0980}"
                text: search.text === "" ? "Nothing copied yet" : "Nothing found"
            }
        }
    }
}
