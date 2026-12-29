// The assistant: answers questions and carries out requests, from the corner of the screen or with Super+A. assistant-door
// starts the assistant in its container and carries out what it picks; AssistantPage draws what the door reports
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    required property var apps
    required property var notifications
    property bool open: false // its page is showing
    signal closed // it wants its page closed
    signal wanted // a notification about finished research was clicked

    // How far the language model is, reported by assistant-setup
    property bool usable: false
    property string install: "" // "installing", "waiting", "problem", "ready", or empty before it has started
    property string installText: ""
    property real progress: 0
    property string need: ""
    readonly property string stage: usable ? "ready" : "setup"
    readonly property string installing: usable ? "" : install === "installing" ? `Local AI model is installing · ${Math.floor(progress * 100)}%`
        : install === "waiting" ? `Local AI model: ${installText.charAt(0).toLowerCase()}${installText.slice(1)}`
        : install === "problem" ? "The local AI model couldn't be installed" : ""

    property bool busy: false
    property bool aside: false // out of the way while a picture is taken
    property var past: [] // earlier questions and answers of this conversation, only kept here in memory
    property string question: ""
    property string answer: ""
    property string status: ""
    property bool problem: false
    property var found: [] // apps
    property string keywords: ""
    property var sources: [] // web pages it has read
    property var tasks: [] // research in the background: { id, question, stage, status, answer, sources }
    property int shown: 0 // the finished research on the page, or 0
    readonly property var running: tasks.filter(t => ["waiting", "running"].includes(t.stage))
    property var saw: null // what it has read from the screen
    property bool acting: false // it's using the mouse and keyboard
    property var asking: null // something that needs a yes
    property int picked: 0 // the button picked with the arrow keys: no, yes, or yes to all

    readonly property var examples: ["What does this window say?", "Check for updates", "Find me an app for editing photos"]

    function send(message) {
        if (helper.running)
            helper.write(JSON.stringify(message) + "\n");
    }
    function clear() {
        root.question = root.answer = root.status = root.keywords = "";
        root.found = [];
        root.sources = [];
        root.shown = 0;
        root.saw = root.asking = null;
        root.problem = false;
    }
    function moveUp() { // what was said last becomes a part of the conversation so far. Pictures of the screen aren't kept
        if (root.question)
            root.past = [...root.past.slice(-19), { question: root.question, answer: root.answer || "Stopped", problem: root.problem, sources: root.sources, task: root.shown,
                saw: root.saw ? { text: root.saw.text } : null, found: root.found, keywords: root.keywords }];
        root.clear();
    }
    function ask(text) {
        if (!text.trim() || root.busy || root.stage !== "ready")
            return;
        root.moveUp();
        root.question = text.trim();
        root.busy = true;
        root.send({ do: "ask", text: root.question });
    }
    function reply(yes, all = false) { // all: the other steps of this request in this window too
        root.asking = null;
        root.send({ do: "answer", yes: yes, all: all });
    }
    function restart() {
        if (root.busy)
            root.send({ do: "stop" });
        root.clear();
        root.past = [];
        root.send({ do: "new" });
    }
    function showTask(id) {
        const task = root.tasks.find(t => t.id === id);
        if (!task || root.busy || !task.answer)
            return;
        root.past = root.past.filter(p => p.task !== id);
        root.moveUp();
        root.shown = id;
        root.question = task.question;
        root.answer = task.answer;
        root.problem = task.stage === "problem";
        root.sources = task.sources;
    }
    function openPage(address, task) { // in the user's own browser. task: the research it comes from, or 0
        root.send(task ? { do: "task_page", id: task, address: address } : { do: "page", address: address });
        root.closed();
    }
    function setup() {
        root.install = "";
        root.send({ do: "setup" });
    }
    onOpenChanged: {
        if (open) {
            helper.running = true;
            root.send({ do: "open", apps: root.apps.all.map(a => ({ id: a.id, name: a.name })) });
        } else {
            if (acting && busy) // closing it stops it
                send({ do: "stop" });
            else if (asking)
                reply(false);
        }
    }

    Timer { // a conversation that was left alone is forgotten, here and by the assistant
        interval: 600000
        running: !root.open && !root.busy && root.question !== ""
        onTriggered: root.restart()
    }

    // Apps only take part in the interface for screen readers when it's on as they start. assistant-reader uses it
    Process {
        running: root.usable
        command: ["busctl", "--user", "set-property", "org.a11y.Bus", "/org/a11y/bus", "org.a11y.Status", "IsEnabled", "b", "true"]
    }
    Process {
        id: helper
        command: ["/usr/bin/python3", `${Quickshell.shellDir}/assistant-door`]
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let news;
                try {
                    news = JSON.parse(line);
                } catch (error) {
                    console.warn("assistant: unexpected answer from the door");
                    return;
                }
                switch (news.type) {
                case "status":
                    root.status = news.text;
                    break;
                case "text":
                    root.status = "";
                    root.answer = news.text;
                    break;
                case "problem":
                    root.answer = news.text;
                    root.problem = true;
                    break;
                case "apps":
                    root.found = news.apps;
                    root.keywords = news.keywords;
                    break;
                case "sources":
                    root.sources = news.pages;
                    break;
                case "tasks":
                    root.tasks = news.tasks;
                    break;
                case "open_task":
                    root.showTask(news.id);
                    root.wanted();
                    break;
                case "saw":
                    root.saw = news;
                    break;
                case "confirm":
                    if (!root.open) { // nobody is there to answer
                        root.send({ do: "answer", yes: false });
                        break;
                    }
                    root.found = []; // it's about one of them now
                    root.picked = 0;
                    root.asking = news;
                    break;
                case "acting":
                    root.acting = news.on;
                    break;
                case "silent":
                    root.notifications.silent = news.on;
                    break;
                case "launch":
                    root.apps.launch(news.id);
                    break;
                case "hide":
                    root.aside = true;
                    gone.restart();
                    break;
                case "show":
                    root.aside = false;
                    break;
                case "done":
                    root.busy = false;
                    root.status = "";
                    root.asking = null;
                    break;
                }
            }
        }
        onExited: {
            if (root.busy) {
                root.answer = "The assistant stopped unexpectedly. Try again.";
                root.problem = true;
            }
            root.busy = root.aside = root.acting = false;
            root.tasks = [];
            root.status = "";
            root.asking = null;
        }
    }
    Timer { // long enough for the screen to have been drawn without the panel
        id: gone
        interval: 150
        onTriggered: root.send({ do: "hidden" })
    }

    FileView {
        id: setupState
        path: `${Quickshell.env("XDG_RUNTIME_DIR")}/stjarnfall-assistant-setup.json`
        printErrors: false // it isn't there before the first login is done
        onLoaded: {
            try {
                const state = JSON.parse(text());
                root.usable = state.usable;
                root.progress = state.part;
                root.need = state.size;
                root.installText = state.text ?? "";
                root.install = state.stage;
            } catch (error) {
                console.warn("assistant: the setup file can't be read");
            }
        }
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.install !== "ready"
        onTriggered: setupState.reload()
    }

    IpcHandler {
        target: "assistant"
        function state(): string { // without what was asked or answered
            return JSON.stringify({ open: root.open, stage: root.stage, install: root.install, part: root.progress, busy: root.busy, asking: root.asking !== null, apps: root.found.length, saw: root.saw !== null, problem: root.problem });
        }
    }
}
