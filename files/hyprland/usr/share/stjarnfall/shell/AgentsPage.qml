// The page with the agents that run in Herdr, in the open corner
import QtQuick

NotchPage {
    id: page
    required property var herdr
    width: 420
    height: 42 + (herdr.agents.length > 0 ? agents.height : 116)
    function start() {
        page.herdr.message = ""; // from the last time
        agents.picked = -1;
        page.forceActiveFocus();
    }

    Keys.onPressed: event => {
        if ([Qt.Key_Up, Qt.Key_Backtab].includes(event.key))
            agents.move(-1);
        else if ([Qt.Key_Down, Qt.Key_Tab].includes(event.key))
            agents.move(1);
        else if ([Qt.Key_Return, Qt.Key_Enter].includes(event.key) && !event.isAutoRepeat)
            agents.picked >= 0 ? page.herdr.show(page.herdr.agents[agents.picked]) : page.herdr.start();
        else
            return;
        event.accepted = true;
    }

    Text {
        x: 10
        height: 32
        verticalAlignment: Text.AlignVCenter
        text: "Agents"
        color: "#ffffff"
        font.family: "Noto Sans"
        font.pixelSize: 16
        font.bold: true
    }
    AssistantButton {
        anchors.right: parent.right
        height: 32
        icon: "\u{f018d}"
        text: "Open Herdr"
        onClicked: page.herdr.start()
    }
    HerdrAgents {
        id: agents
        y: 42
        width: parent.width
        herdr: page.herdr
        talking: false
        alone: true
        most: 8
    }
    Nothing {
        visible: page.herdr.agents.length === 0
        y: 42 + (116 - height) / 2
        width: parent.width
        icon: "\u{f06a9}"
        text: page.herdr.message || (page.herdr.running ? "No agents are running" : "Herdr isn't running")
    }
}
