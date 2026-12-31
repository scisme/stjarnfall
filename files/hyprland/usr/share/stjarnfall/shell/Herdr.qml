// The coding agents that run in Herdr, for the corner. herdr-helper asks Herdr about them
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property var agents: [] // those that wait for the user come first. Empty when Herdr isn't running
    property bool running: false // Herdr itself
    property string message: "" // why going to one didn't work
    signal shown // an agent's window is in front now

    readonly property var looks: ({
        blocked: { icon: "\u{f0028}", color: "#ffd08a", text: "Needs you" },
        done: { icon: "\u{f05e0}", color: "#b4c4ff", text: "Finished" },
        working: { icon: "\u{f0996}", color: "#ffffff", text: "Working" },
        idle: { icon: "\u{f04b2}", color: "#80ffffff", text: "Idle" },
        unknown: { icon: "\u{f0625}", color: "#80ffffff", text: "Unknown" }
    })
    readonly property string most: agents[0]?.status ?? "unknown" // what matters most right now
    readonly property int count: agents.filter(a => a.status === most).length
    readonly property string summary: agents.length === 0 ? "" : most === "blocked" ? (count === 1 ? "1 agent needs you" : `${count} agents need you`)
        : `${count} ${count === 1 ? "agent" : "agents"} ${looks[most].text.toLowerCase()}`

    function show(agent) {
        if (agent)
            helper.write(JSON.stringify({ do: "open", session: agent.session, pane: agent.pane }) + "\n");
    }

    function start() { // its window, which starts it too
        helper.write(JSON.stringify({ do: "start" }) + "\n");
    }

    Process {
        id: helper
        running: true
        command: ["/usr/bin/python3", `${Quickshell.shellDir}/herdr-helper`]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                try {
                    const news = JSON.parse(line);
                    if (news.opened) {
                        root.shown();
                    } else {
                        root.message = news.message;
                        root.agents = news.agents;
                        root.running = news.running;
                    }
                } catch (error) {
                    console.warn("herdr: unexpected answer from the helper");
                }
            }
        }
        onExited: {
            root.agents = [];
            root.running = false;
            again.start();
        }
    }
    Timer {
        id: again
        interval: 5000
        onTriggered: helper.running = true
    }
}
