// One question and its answer, as bubbles: the user's on the right, the assistant's on the left
import QtQuick

Column {
    id: talk
    required property var assistant
    property string question: ""
    property string answer: ""
    property bool problem: false
    property var sources: [] // web pages it has read, which open in the user's own browser
    property int task: 0 // the research that it comes from, or 0
    property var saw: null // what it has read from the screen
    property var found: [] // apps
    property string keywords: ""
    property var asking: null // something that needs a yes
    property string status: "" // what it's doing, while it's busy
    spacing: 8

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
        visible: talk.question !== ""
        anchors.right: parent.right
        width: said.width + 28
        height: said.height + 18
        radius: 17
        bottomRightRadius: 5
        color: "#4d8c9fff"
        Label {
            id: said
            x: 14
            y: 9
            width: Math.min(implicitWidth, talk.width * 0.8 - 28)
            wrapMode: Text.Wrap
            lineHeight: 1.1
            text: talk.question
        }
    }

    Rectangle {
        readonly property bool wide: talk.asking !== null || talk.found.length > 0
        visible: wide || talk.answer !== "" || talk.saw !== null || talk.status !== ""
        width: wide ? talk.width : Math.min(inside.widest, talk.width * 0.88 - 28) + 28
        height: inside.height + 20
        radius: 17
        bottomLeftRadius: 5
        color: "#1affffff"

        Column {
            id: inside
            readonly property real widest: Math.max(answered.implicitWidth, talk.saw ? glance.implicitWidth : 0, talk.status === "" ? pages.widest : thinking.width)
            x: 14
            y: 10
            width: parent.width - 28
            spacing: 10

            Row { // what it has seen
                id: glance
                visible: talk.saw !== null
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
                        source: talk.saw?.picture ?? ""
                    }
                }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 290)
                    wrapMode: Text.Wrap
                    maximumLineCount: 3
                    elide: Text.ElideRight
                    text: talk.saw?.text ?? ""
                    color: "#80ffffff"
                    font.pixelSize: 12
                }
            }

            Label {
                id: answered
                visible: text !== ""
                width: parent.width
                wrapMode: Text.Wrap
                lineHeight: 1.15
                text: talk.answer
                color: talk.problem ? "#ff8fa3" : "#ffffff"
            }

            Column {
                id: pages
                property real widest: 0
                visible: talk.sources.length > 0 && talk.status === ""
                width: parent.width
                spacing: 4
                Repeater {
                    model: talk.sources
                    Label {
                        id: source
                        required property var modelData
                        leftPadding: 21
                        Component.onCompleted: pages.widest = Math.max(pages.widest, implicitWidth)
                        width: Math.min(implicitWidth, inside.width)
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: modelData.title && modelData.title !== modelData.site ? `${modelData.site}  ·  ${modelData.title}` : modelData.site
                        color: visit.containsMouse ? "#ffffff" : "#b3b4c4ff"
                        font.pixelSize: 12
                        Glyph {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "\u{f059f}"
                            color: source.color
                        }
                        MouseArea {
                            id: visit
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: talk.assistant.openPage(source.modelData.address, talk.task)
                        }
                    }
                }
            }

            Column { // apps it has found
                visible: talk.found.length > 0
                width: parent.width
                spacing: 2
                Repeater {
                    model: talk.found
                    Rectangle {
                        id: row
                        required property var modelData
                        width: inside.width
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
                                talk.assistant.send({ do: "store", id: row.modelData.id });
                                talk.assistant.closed();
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
                            talk.assistant.send({ do: "store", keywords: talk.keywords });
                            talk.assistant.closed();
                        }
                    }
                }
            }

            Column { // something that needs a yes
                visible: talk.asking !== null
                width: parent.width
                spacing: 12
                Label {
                    width: parent.width
                    wrapMode: Text.Wrap
                    lineHeight: 1.15
                    text: talk.asking?.text ?? ""
                    maximumLineCount: 12
                    elide: Text.ElideRight
                }
                Image { // where it's going to click
                    visible: status === Image.Ready
                    source: talk.asking?.picture ?? ""
                    width: Math.min(440, inside.width)
                    height: width * 140 / 440
                }
                Row {
                    spacing: 8
                    AssistantButton {
                        icon: "\u{f0156}"
                        text: "Cancel"
                        picked: talk.assistant.picked === 0
                        onClicked: talk.assistant.reply(false)
                    }
                    AssistantButton {
                        icon: "\u{f012c}"
                        text: talk.asking?.button ?? ""
                        strong: true
                        picked: talk.assistant.picked === 1
                        onClicked: talk.assistant.reply(true)
                    }
                    AssistantButton {
                        visible: talk.asking?.all ?? false
                        text: "Allow all for this request"
                        picked: talk.assistant.picked === 2
                        onClicked: talk.assistant.reply(true, true)
                    }
                }
            }

            Row { // three dots that take turns, and what it's doing
                id: thinking
                visible: talk.status !== "" && talk.asking === null
                spacing: 5
                Repeater {
                    model: 3
                    Rectangle {
                        id: dot
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: 6
                        height: 6
                        radius: 3
                        color: "#ffffff"
                        opacity: 0.3
                        SequentialAnimation on opacity {
                            running: thinking.visible && talk.assistant.open
                            loops: Animation.Infinite
                            PauseAnimation { duration: dot.index * 200 }
                            NumberAnimation { to: 0.9; duration: 350; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 0.3; duration: 350; easing.type: Easing.InOutSine }
                            PauseAnimation { duration: 700 - dot.index * 200 }
                        }
                    }
                }
                Label {
                    leftPadding: 5
                    width: Math.min(implicitWidth, talk.width * 0.7)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    text: talk.status
                    color: "#99ffffff"
                    font.pixelSize: 13
                }
            }
        }
    }
}
