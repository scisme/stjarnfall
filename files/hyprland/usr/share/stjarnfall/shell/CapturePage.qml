// The page for screenshots and recordings in the open notch. Print opens it, and Print or Enter takes an area
import QtQuick

NotchPage {
    id: page
    required property var capture
    signal done
    width: 340
    height: list.height
    function take(what) {
        page.capture.take(what);
        page.done();
    }
    focus: current
    Keys.onPressed: event => {
        const what = { [Qt.Key_Return]: "area", [Qt.Key_Enter]: "area", [Qt.Key_A]: "area", [Qt.Key_W]: "window", [Qt.Key_S]: "screen" }[event.key];
        if (page.capture.recording)
            return;
        if (what)
            page.take(what);
        else if ([Qt.Key_V, Qt.Key_Tab, Qt.Key_Left, Qt.Key_Right].includes(event.key))
            page.capture.video = !page.capture.video;
        else
            return;
        event.accepted = true;
    }

    Column {
        id: list
        width: parent.width
        spacing: 10
        Card {
            visible: page.capture.recording
            width: parent.width
            title: `Recording  ·  ${page.capture.time}`
            AssistantButton {
                strong: true
                icon: "\u{f04db}"
                text: "Stop"
                onClicked: {
                    page.capture.stop();
                    page.done();
                }
            }
        }
        Choice {
            visible: !page.capture.recording
            options: [{ text: "Picture", value: false }, { text: "Video", value: true }]
            value: page.capture.video
            onChosen: value => page.capture.video = value
        }
        Row {
            visible: !page.capture.recording
            spacing: 10
            Repeater {
                model: [{ what: "area", icon: "\u{f0489}", name: "Area" }, { what: "window", icon: "\u{f05af}", name: "Window" }, { what: "screen", icon: "\u{f0379}", name: "Whole screen" }]
                Rectangle {
                    id: button
                    required property var modelData
                    width: (list.width - 20) / 3
                    height: 76
                    radius: 18
                    color: over.containsMouse ? "#33ffffff" : "#14ffffff"
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 14
                        text: button.modelData.icon
                        color: "#ffffff"
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 24
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 48
                        text: button.modelData.name
                        color: "#ccffffff"
                        font.family: "Noto Sans"
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: over
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: page.take(button.modelData.what)
                    }
                }
            }
        }
        SettingRow {
            visible: page.capture.video && !page.capture.recording
            name: "Record the computer's sound"
            on: page.capture.sound
            onClicked: page.capture.sound = !page.capture.sound
        }
    }
}
