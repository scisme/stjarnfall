// The assistant's page in the open corner
import QtQuick

NotchPage {
    id: page
    required property var assistant
    width: 540
    height: 42 + (body.height > 0 ? Math.min(body.height, 470) + 14 : 0)
    function start() {
        search.text = "";
        search.forceActiveFocus();
    }

    component Label: Text {
        color: "#ffffff"
        textFormat: Text.PlainText // never links or pictures from the model
        font.family: "Noto Sans"
        font.pixelSize: 14
    }
    component Glyph: Text {
        color: "#ffffff"
        font.family: "Symbols Nerd Font"
        font.pixelSize: 15
    }
    component Button: Rectangle {
        id: button
        property string icon
        property string text
        property bool strong: false
        property bool picked: false
        signal clicked
        width: caption.width + 32
        height: 34
        radius: 11
        color: strong ? (over.containsMouse ? "#ffffff" : "#e6ffffff") : over.containsMouse ? "#33ffffff" : "#1affffff"
        border.width: picked ? 2 : 0
        border.color: strong ? "#8c9fb4ff" : "#b3ffffff"
        Row {
            id: caption
            anchors.centerIn: parent
            spacing: 7
            Glyph {
                anchors.verticalCenter: parent.verticalCenter
                visible: button.icon !== ""
                text: button.icon
                color: button.strong ? "#08080c" : "#ffffff"
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: button.text
                color: button.strong ? "#08080c" : "#ffffff"
            }
        }
        MouseArea {
            id: over
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }

    Rectangle {
        id: field
        anchors.bottom: parent.bottom // stays in place while the answer grows above it
        width: parent.width
        height: 42
        radius: 14
        color: "#1affffff"
        Image {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 20
            height: 20
            sourceSize: Qt.size(40, 40)
            source: "file:///usr/share/icons/hicolor/scalable/places/stjarnfall-logo.svg"
        }
        Label {
            x: 42
            anchors.verticalCenter: parent.verticalCenter
            visible: search.text === ""
            text: page.assistant.stage === "setup" ? "The assistant isn't ready yet" : page.assistant.question ? "Ask something more" : "Ask or tell me something"
            color: "#66ffffff"
            font.pixelSize: 15
        }
        // The keys keep working while it's busy, so that Esc and the yes and no buttons can be used
        TextInput {
            id: search
            x: 42
            width: parent.width - 90
            anchors.verticalCenter: parent.verticalCenter
            focus: page.current
            clip: true
            readOnly: page.assistant.stage !== "ready" || page.assistant.asking !== null
            maximumLength: 2000
            color: "#ffffff"
            selectionColor: "#66ffffff"
            font.family: "Noto Sans"
            font.pixelSize: 15
            Keys.onPressed: event => {
                const enter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
                if (event.key === Qt.Key_Escape) {
                    page.assistant.closed();
                } else if (page.assistant.asking) {
                    const buttons = page.assistant.asking.all ? 3 : 2;
                    if ([Qt.Key_Right, Qt.Key_Tab].includes(event.key))
                        page.assistant.picked = (page.assistant.picked + 1) % buttons;
                    else if ([Qt.Key_Left, Qt.Key_Backtab].includes(event.key))
                        page.assistant.picked = (page.assistant.picked + buttons - 1) % buttons;
                    else if (enter && !event.isAutoRepeat)
                        page.assistant.reply(page.assistant.picked > 0, page.assistant.picked === 2);
                } else if (enter) {
                    page.assistant.ask(text);
                    text = "";
                } else if (event.key === Qt.Key_N && event.modifiers & Qt.ControlModifier) {
                    page.assistant.restart();
                    text = "";
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
        Text { // stop, or start over
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: parent.verticalCenter
            visible: page.assistant.busy || page.assistant.question !== ""
            text: page.assistant.busy ? "\u{f04db}" : "\u{f0450}"
            color: corner.containsMouse ? "#ffffff" : "#99ffffff"
            font.family: "Symbols Nerd Font"
            font.pixelSize: 18
            MouseArea {
                id: corner
                anchors.fill: parent
                anchors.margins: -8
                hoverEnabled: true
                onClicked: page.assistant.busy ? page.assistant.send({ do: "stop" }) : page.assistant.restart()
            }
        }
    }

    Flickable {
        id: scroll
        anchors.top: parent.top
        anchors.bottom: field.top
        anchors.bottomMargin: 14
        x: 4
        width: parent.width - 8
        contentHeight: body.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: body
            width: scroll.width
            spacing: 12

            // Before the first use
            Label {
                visible: page.assistant.stage === "setup"
                width: parent.width
                wrapMode: Text.Wrap
                lineHeight: 1.15
                text: "The assistant uses an AI model that runs entirely on this computer" + (page.assistant.need ? `. It's ${page.assistant.need} and installs by itself in the background.` : ".") + "\n\nIt looks at your screen only when you ask about it, and asks before it clicks, types, installs or removes anything."
            }
            Label {
                visible: page.assistant.stage === "setup" && text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: page.assistant.install === "installing" ? `Installing · ${Math.floor(page.assistant.progress * 100)}%` : page.assistant.installText
                color: page.assistant.install === "problem" ? "#ff8fa3" : "#99ffffff"
            }
            Rectangle {
                visible: page.assistant.stage === "setup" && ["installing", "waiting"].includes(page.assistant.install)
                width: parent.width
                height: 4
                radius: 2
                color: "#26ffffff"
                Rectangle {
                    width: parent.width * page.assistant.progress
                    height: parent.height
                    radius: 2
                    color: "#ffffff"
                }
            }
            Button {
                visible: page.assistant.stage === "setup" && (["problem", ""].includes(page.assistant.install) || page.assistant.installText.includes("data limit"))
                strong: true
                icon: page.assistant.install === "problem" ? "\u{f0450}" : "\u{f01da}"
                text: page.assistant.install === "waiting" ? "Download anyway" : page.assistant.install === "problem" ? "Try again" : "Install"
                onClicked: page.assistant.setup()
            }

            // Before the first question
            Repeater {
                model: page.assistant.stage === "ready" && !page.assistant.question && !page.assistant.busy && !page.assistant.answer ? page.assistant.examples : []
                Label {
                    required property string modelData
                    leftPadding: 24
                    text: modelData
                    color: hint.containsMouse ? "#ffffff" : "#80ffffff"
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f0674}"
                        color: parent.color
                    }
                    MouseArea {
                        id: hint
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: page.assistant.ask(parent.modelData)
                    }
                }
            }

            Label {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                text: page.assistant.question
                color: "#80ffffff"
            }

            Row { // what it has seen
                visible: page.assistant.saw !== null
                spacing: 12
                Rectangle {
                    visible: glimpse.source != ""
                    width: glimpse.width + 2
                    height: glimpse.height + 2
                    color: "transparent"
                    border.width: 1
                    border.color: "#40ffffff"
                    Image {
                        id: glimpse
                        x: 1
                        y: 1
                        height: 72
                        width: Math.min(200, implicitHeight > 0 ? implicitWidth / implicitHeight * 72 : 0)
                        fillMode: Image.PreserveAspectCrop
                        source: page.assistant.saw?.picture ?? ""
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 290)
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: page.assistant.saw?.text ?? ""
                    color: "#80ffffff"
                    font.pixelSize: 12
                }
            }

            Label {
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                lineHeight: 1.15
                text: page.assistant.answer
                color: page.assistant.problem ? "#ff8fa3" : "#ffffff"
            }

            Column { // web pages it has read, which open in the user's own browser
                visible: page.assistant.sources.length > 0 && !page.assistant.busy
                width: parent.width
                spacing: 4
                Repeater {
                    model: page.assistant.sources
                    Label {
                        id: source
                        required property var modelData
                        leftPadding: 21
                        width: Math.min(implicitWidth, body.width)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: modelData.title && modelData.title !== modelData.site ? `${modelData.site}  ·  ${modelData.title}` : modelData.site
                        color: visit.containsMouse ? "#ffffff" : "#99b4c4ff"
                        font.pixelSize: 12
                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u{f059f}"
                            color: source.color
                            font.pixelSize: 14
                        }
                        MouseArea {
                            id: visit
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: page.assistant.openPage(source.modelData.address)
                        }
                    }
                }
            }

            Column { // apps it has found
                visible: page.assistant.found.length > 0
                width: parent.width
                spacing: 2
                Repeater {
                    model: page.assistant.found
                    Rectangle {
                        id: row
                        required property var modelData
                        width: body.width
                        height: 46
                        radius: 11
                        color: pick.containsMouse ? "#24ffffff" : "transparent"
                        Label {
                            x: 10
                            y: 5
                            width: parent.width - 100
                            elide: Text.ElideRight
                            text: row.modelData.name
                        }
                        Label {
                            x: 10
                            y: 25
                            width: parent.width - 100
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            text: row.modelData.summary
                            color: "#80ffffff"
                            font.pixelSize: 12
                        }
                        Glyph {
                            anchors.right: installed.left
                            anchors.rightMargin: 5
                            anchors.verticalCenter: parent.verticalCenter
                            visible: installed.text !== ""
                            text: row.modelData.installed ? "\u{f05e0}" : "\u{f03cc}"
                            color: "#99ffffff"
                            font.pixelSize: 14
                        }
                        Label {
                            id: installed
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: row.modelData.installed ? "Installed" : pick.containsMouse ? "Show" : ""
                            color: "#99ffffff"
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: pick
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                page.assistant.send({ do: "store", id: row.modelData.id });
                                page.assistant.closed();
                            }
                        }
                    }
                }
                Label {
                    x: 10
                    leftPadding: 23
                    height: 30
                    verticalAlignment: Text.AlignVCenter
                    text: "Show more in Bazaar"
                    color: more.containsMouse ? "#ffffff" : "#99ffffff"
                    font.pixelSize: 13
                    Glyph {
                        anchors.verticalCenter: parent.verticalCenter
                        text: "\u{f04dc}"
                        color: parent.color
                    }
                    MouseArea {
                        id: more
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            page.assistant.send({ do: "store", keywords: page.assistant.keywords });
                            page.assistant.closed();
                        }
                    }
                }
            }

            Column { // something that needs a yes
                visible: page.assistant.asking !== null
                width: parent.width
                spacing: 12
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.15
                    text: page.assistant.asking?.text ?? ""
                    maximumLineCount: 12
                    elide: Text.ElideRight
                }
                Image { // where it's going to click
                    visible: status === Image.Ready
                    source: page.assistant.asking?.picture ?? ""
                    width: 440
                    height: 140
                }
                Row {
                    spacing: 8
                    Button {
                        icon: "\u{f0156}"
                        text: "Cancel"
                        picked: page.assistant.picked === 0
                        onClicked: page.assistant.reply(false)
                    }
                    Button {
                        icon: "\u{f012c}"
                        text: page.assistant.asking?.button ?? ""
                        strong: true
                        picked: page.assistant.picked === 1
                        onClicked: page.assistant.reply(true)
                    }
                    Button {
                        visible: page.assistant.asking?.all ?? false
                        text: "Allow all for this request"
                        picked: page.assistant.picked === 2
                        onClicked: page.assistant.reply(true, true)
                    }
                }
            }

            Label {
                visible: page.assistant.busy && page.assistant.status !== "" && !page.assistant.asking
                text: `${page.assistant.status}…`
                color: "#99ffffff"
                SequentialAnimation on opacity {
                    running: page.assistant.busy && page.assistant.open
                    loops: Animation.Infinite
                    NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }

            Column { // what is being looked into in the background
                visible: page.assistant.tasks.length > 0 && !page.assistant.asking
                width: parent.width
                spacing: 2
                Repeater {
                    model: page.assistant.tasks.filter(t => t.id !== page.assistant.shown)
                    Rectangle {
                        id: task
                        required property var modelData
                        readonly property bool finished: ["done", "problem"].includes(modelData.stage)
                        width: body.width
                        height: 46 + (finished || modelData.parts.length === 0 ? 0 : parts.height + 8)
                        radius: 11
                        color: openTask.containsMouse && finished ? "#24ffffff" : "#0fffffff"
                        Label {
                            x: 10
                            y: 5
                            width: parent.width - 50
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            text: task.modelData.question
                            font.pixelSize: 13
                        }
                        Label {
                            x: 10
                            y: 25
                            width: parent.width - 50
                            elide: Text.ElideRight
                            maximumLineCount: 1
                            text: task.modelData.stage === "done" ? "Finished. Click to read" : task.modelData.stage === "problem" ? "Couldn't find out" : `${task.modelData.status}…`
                            color: task.modelData.stage === "done" ? "#99b4c4ff" : "#80ffffff"
                            font.pixelSize: 12
                        }
                        Column { // the questions it was divided into
                            id: parts
                            x: 10
                            y: 46
                            visible: !task.finished
                            spacing: 5
                            Repeater {
                                model: task.modelData.parts
                                Row {
                                    id: part
                                    required property var modelData
                                    readonly property bool finished: modelData.stage === "done"
                                    spacing: 8
                                    Glyph {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 14
                                        text: part.finished ? "\u{f05e0}" : part.modelData.stage === "problem" ? "\u{f0028}" : "\u{f0996}"
                                        color: part.finished ? "#b4c4ff" : part.modelData.stage === "problem" ? "#ff8fa3" : "#66ffffff"
                                        font.pixelSize: 14
                                    }
                                    Label {
                                        width: Math.min(implicitWidth, 270)
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        text: part.modelData.question
                                        color: "#b3ffffff"
                                        font.pixelSize: 12
                                    }
                                    Label {
                                        width: Math.min(implicitWidth, 190)
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        text: part.finished ? "Finished" : part.modelData.stage === "problem" ? "Couldn't find out" : `${part.modelData.status}…`
                                        color: "#66ffffff"
                                        font.pixelSize: 12
                                    }
                                }
                            }
                        }
                        MouseArea {
                            id: openTask
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: page.assistant.showTask(task.modelData.id)
                        }
                        Text { // stop it, or remove it from the list
                            anchors.right: parent.right
                            anchors.rightMargin: 14
                            y: (46 - height) / 2
                            text: "\u{f0156}"
                            color: drop.containsMouse ? "#ffffff" : "#80ffffff"
                            font.family: "Symbols Nerd Font"
                            font.pixelSize: 16
                            MouseArea {
                                id: drop
                                anchors.fill: parent
                                anchors.margins: -8
                                hoverEnabled: true
                                onClicked: page.assistant.send({ do: "drop_task", id: task.modelData.id })
                            }
                        }
                    }
                }
            }
        }
    }
}
