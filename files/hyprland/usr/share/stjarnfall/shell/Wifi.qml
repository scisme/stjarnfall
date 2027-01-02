// The Wi-Fi list. wifi-helper talks to NetworkManager; this only draws what it reports
import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    property bool shown: false
    property var state: ({ on: true, adapter: true, networks: [], message: "", error: false, busy: false })
    property var asking: null // the network whose password is being typed
    property bool advanced: false // the settings of the connection in use
    signal changed // the advanced settings have been applied
    signal done // something else took over, so the menu can close

    readonly property var bars: ["\u{f091f}", "\u{f0922}", "\u{f0925}", "\u{f0928}"]

    width: 320
    height: asking ? ask.height : advanced ? details.height : list.height

    function send(message) {
        if (helper.running)
            helper.write(JSON.stringify(message) + "\n");
    }
    onShownChanged: {
        root.asking = null;
        root.advanced = false;
        if (root.shown && !helper.running)
            helper.running = true;
        else // it finishes connecting before it quits
            root.send({ do: root.shown ? "stay" : "quit" });
    }

    Process {
        id: helper
        command: ["/usr/bin/python3", `${Quickshell.shellDir}/wifi-helper`]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const news = JSON.parse(line);
                    if (news.ask)
                        root.asking = news.ask;
                    else if (news.close)
                        root.done();
                    else if (news.changed)
                        root.changed();
                    else
                        root.state = news;
                } catch (error) {
                    console.warn("wifi: unexpected answer from the helper");
                }
            }
        }
        onExited: if (root.shown) again.start()
    }
    Timer {
        id: again
        interval: 1000
        onTriggered: if (root.shown) helper.running = true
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
        verticalAlignment: Text.AlignVCenter
    }

    Column {
        id: list
        visible: !root.asking && !root.advanced
        width: parent.width
        spacing: 4

        Item {
            width: parent.width
            height: 32
            Label {
                x: 10
                height: parent.height
                text: "Wi-Fi"
                font.bold: true
                font.pixelSize: 16
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                visible: root.state.adapter
                width: 42
                height: 24
                radius: 12
                color: root.state.on ? "#ffffff" : "#33ffffff"
                Rectangle {
                    x: root.state.on ? 21 : 3
                    y: 3
                    width: 18
                    height: 18
                    radius: 9
                    color: root.state.on ? "#08080c" : "#ffffff"
                    Behavior on x {
                        NumberAnimation {
                            duration: 160
                            easing.type: Easing.OutCubic
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: root.send({ do: "power", on: !root.state.on })
                }
            }
        }
        Label {
            visible: text !== ""
            x: 10
            width: parent.width - 20
            bottomPadding: 4
            wrapMode: Text.Wrap
            font.pixelSize: 13
            color: root.state.error ? "#ff8fa3" : "#99ffffff"
            text: root.state.message || (!root.state.adapter ? "No Wi-Fi adapter found" : !root.state.on ? "Wi-Fi is off"
                : root.state.networks.length === 0 ? "Looking for networks…" : "")
        }
        ListView {
            width: parent.width
            height: Math.min(contentHeight, 380)
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel {
                values: root.state.networks.map(n => n.id)
            }
            delegate: Rectangle {
                id: line
                required property string modelData
                readonly property var network: root.state.networks.find(n => n.id === modelData) ?? { name: "", bars: 0, secured: false, here: false }
                width: ListView.view.width
                height: 36
                radius: 11
                color: over.containsMouse ? "#29ffffff" : network.here ? "#1affffff" : "transparent"
                Glyph {
                    x: 10
                    height: parent.height
                    text: root.bars[line.network.bars]
                }
                Label {
                    x: 42
                    width: parent.width - 80
                    height: parent.height
                    elide: Text.ElideRight
                    text: line.network.name
                    font.bold: line.network.here
                }
                Glyph {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    height: parent.height
                    text: line.network.here ? "\u{f012c}" : line.network.secured ? "\u{f033e}" : ""
                    color: line.network.here ? "#ffffff" : "#80ffffff"
                    font.pixelSize: line.network.here ? 17 : 14
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: if (!root.state.busy) root.send({ do: "pick", id: line.modelData })
                }
            }
        }
        Rectangle {
            visible: (root.state.links ?? []).length > 0
            width: parent.width
            height: 36
            radius: 11
            color: overAdvanced.containsMouse ? "#29ffffff" : "transparent"
            Glyph {
                x: 10
                height: parent.height
                text: "\u{f0493}"
                color: "#b3ffffff"
            }
            Label {
                x: 42
                height: parent.height
                text: "Advanced"
                color: "#b3ffffff"
            }
            MouseArea {
                id: overAdvanced
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    details.start();
                    root.advanced = true;
                }
            }
        }
    }

    NetworkDetails {
        id: details
        visible: root.advanced && !root.asking
        width: parent.width
        wifi: root
    }

    Column {
        id: ask
        visible: root.asking !== null
        width: parent.width
        spacing: 10

        Label {
            x: 10
            width: parent.width - 20
            height: 32
            elide: Text.ElideRight
            text: root.asking?.name ?? ""
            font.bold: true
            font.pixelSize: 16
        }
        Rectangle {
            width: parent.width
            height: 40
            radius: 12
            color: "#1affffff"
            border.width: 1
            border.color: "#40ffffff"
            Glyph {
                x: 14
                height: parent.height
                text: "\u{f033e}"
                color: "#99ffffff"
                font.pixelSize: 16
            }
            Label {
                x: 40
                height: parent.height
                visible: password.text === ""
                text: "Password"
                color: "#66ffffff"
            }
            TextInput {
                id: password
                x: 40
                width: parent.width - 54
                height: parent.height
                clip: true
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                color: "#ffffff"
                font.family: "Noto Sans"
                font.pixelSize: 14
                onVisibleChanged: {
                    text = "";
                    if (visible)
                        forceActiveFocus();
                }
                onAccepted: {
                    if (text.length < 8)
                        return;
                    root.send({ do: "join", id: root.asking.id, password: text });
                    root.asking = null;
                }
            }
        }
        Item {
            width: parent.width
            height: 34
            Label {
                x: 10
                height: parent.height
                visible: password.text.length > 0 && password.text.length < 8
                text: "At least 8 characters"
                color: "#80ffffff"
                font.pixelSize: 12
            }
            Row {
                anchors.right: parent.right
                spacing: 6
                Rectangle {
                    width: 72
                    height: 34
                    radius: 11
                    color: back.containsMouse ? "#29ffffff" : "transparent"
                    Label {
                        anchors.centerIn: parent
                        text: "Cancel"
                    }
                    MouseArea {
                        id: back
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: root.asking = null
                    }
                }
                Rectangle {
                    width: 86
                    height: 34
                    radius: 11
                    color: "#ffffff"
                    opacity: password.text.length < 8 ? 0.4 : 1
                    Label {
                        anchors.centerIn: parent
                        text: "Connect"
                        color: "#08080c"
                        font.bold: true
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: password.accepted()
                    }
                }
            }
        }
    }
}
