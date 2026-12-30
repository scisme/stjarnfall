// The assistant's page in the open corner
import QtQuick

NotchPage {
    id: page
    required property var assistant
    required property var herdr
    width: 500
    height: 42 + (body.height > 0 ? Math.min(body.height, 530) + 14 : 0)
    function start() {
        search.text = "";
        search.forceActiveFocus();
        page.herdr.message = ""; // from the last time
        agents.picked = -1;
        scroll.follow = true;
        scroll.toEnd();
    }

    function write() {
        if (page.assistant.busy || !search.text.trim())
            return;
        page.assistant.ask(search.text);
        search.text = "";
        scroll.follow = true;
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
        font.pixelSize: 14
    }
    Rectangle {
        id: field
        anchors.bottom: parent.bottom // stays in place while the answer grows above it
        width: parent.width
        height: 42
        radius: 21
        color: "#1affffff"
        Image {
            x: 14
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
            text: page.assistant.stage === "setup" ? "The assistant isn't ready yet" : page.assistant.question ? "Write a message" : "Ask or tell me something"
            color: "#66ffffff"
            font.pixelSize: 15
        }
        // The keys keep working while it's busy, so that Esc and the yes and no buttons can be used
        TextInput {
            id: search
            x: 42
            width: buttons.x - x - 10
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
                } else if ([Qt.Key_Up, Qt.Key_Down].includes(event.key) && agents.visible && agents.whole) {
                    agents.move(event.key === Qt.Key_Up ? -1 : 1);
                } else if (enter && agents.picked >= 0 && !text.trim()) {
                    page.herdr.show(page.herdr.agents[agents.picked]);
                } else if (enter) {
                    page.write();
                } else if ([Qt.Key_PageUp, Qt.Key_PageDown].includes(event.key)) {
                    scroll.move(event.key === Qt.Key_PageUp ? -200 : 200);
                } else if (event.key === Qt.Key_N && event.modifiers & Qt.ControlModifier) {
                    page.assistant.restart();
                    text = "";
                } else {
                    return;
                }
                event.accepted = true;
            }
        }
        Row {
            id: buttons
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Item { // start over
                visible: !page.assistant.busy && page.assistant.question !== ""
                width: 30
                height: 30
                Text {
                    anchors.centerIn: parent
                    text: "\u{f0450}"
                    color: over.containsMouse ? "#ffffff" : "#80ffffff"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: 18
                }
                MouseArea {
                    id: over
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: page.assistant.restart()
                }
            }
            Rectangle { // send, or stop
                readonly property bool useful: page.assistant.busy || search.text.trim() !== ""
                width: 30
                height: 30
                radius: 15
                color: !useful ? "#1affffff" : go.containsMouse ? "#ffffff" : "#e6ffffff"
                Text {
                    anchors.centerIn: parent
                    text: page.assistant.busy ? "\u{f04db}" : "\u{f005d}"
                    color: parent.useful ? "#08080c" : "#66ffffff"
                    font.family: "Symbols Nerd Font"
                    font.pixelSize: page.assistant.busy ? 15 : 18
                }
                MouseArea {
                    id: go
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: page.assistant.busy ? page.assistant.send({ do: "stop" }) : page.write()
                }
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

        // The newest message stays in view, unless the user has scrolled up to read something
        property bool follow: true
        function toEnd() {
            contentY = Math.max(0, contentHeight - height);
        }
        function move(by) {
            contentY = Math.max(0, Math.min(contentHeight - height, contentY + by));
            follow = contentY >= contentHeight - height - 20;
        }
        onMovementEnded: follow = contentY >= contentHeight - height - 20
        onContentHeightChanged: if (follow) toEnd()
        onHeightChanged: if (follow) toEnd()

        Column {
            id: body
            width: scroll.width
            spacing: 14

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
            AssistantButton {
                visible: page.assistant.stage === "setup" && (["problem", ""].includes(page.assistant.install) || page.assistant.installText.includes("data limit"))
                strong: true
                icon: page.assistant.install === "problem" ? "\u{f0450}" : "\u{f01da}"
                text: page.assistant.install === "waiting" ? "Download anyway" : page.assistant.install === "problem" ? "Try again" : "Install"
                onClicked: page.assistant.setup()
            }

            Flow { // before the first question
                visible: page.assistant.stage === "ready" && !page.assistant.question
                width: parent.width
                spacing: 8
                Repeater {
                    model: page.assistant.examples
                    AssistantButton {
                        required property string modelData
                        icon: "\u{f0674}"
                        text: modelData
                        radius: 17
                        onClicked: page.assistant.ask(modelData)
                    }
                }
            }

            Repeater { // the conversation so far
                model: page.assistant.past
                AssistantTalk {
                    required property var modelData
                    width: body.width
                    assistant: page.assistant
                    question: modelData.question
                    answer: modelData.answer
                    problem: modelData.problem
                    sources: modelData.sources
                    task: modelData.task
                    saw: modelData.saw
                    found: modelData.found
                    keywords: modelData.keywords
                }
            }
            AssistantTalk {
                visible: page.assistant.question !== ""
                width: parent.width
                assistant: page.assistant
                question: page.assistant.question
                answer: page.assistant.answer
                problem: page.assistant.problem
                sources: page.assistant.sources
                task: page.assistant.shown
                saw: page.assistant.saw
                found: page.assistant.found
                keywords: page.assistant.keywords
                asking: page.assistant.asking
                status: page.assistant.busy ? page.assistant.status : ""
            }

            HerdrAgents {
                id: agents
                width: parent.width
                herdr: page.herdr
                talking: page.assistant.question !== ""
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
                                    }
                                    Label {
                                        width: Math.min(implicitWidth, 260)
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                        text: part.modelData.question
                                        color: "#b3ffffff"
                                        font.pixelSize: 12
                                    }
                                    Label {
                                        width: Math.min(implicitWidth, 170)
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
