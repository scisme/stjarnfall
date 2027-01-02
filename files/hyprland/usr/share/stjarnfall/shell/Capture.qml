// Screenshots and recordings. stjarnfall-capture makes them; this starts and stops it, and knows how long it has recorded
import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: root
    property bool video: false // what the page is set to
    property bool sound: true // in recordings
    property bool recording: false
    property int seconds: 0
    readonly property string time: `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, "0")}`

    function take(what) {
        later.what = what;
        later.start();
    }
    function stop() {
        recorder.signal(2);
    }

    Timer { // the menu has gone by then
        id: later
        property string what
        interval: 420
        onTriggered: {
            if (!root.video) {
                Quickshell.execDetached(["/usr/libexec/stjarnfall-capture", "picture", what]);
            } else if (!recorder.running) {
                recorder.command = ["/usr/libexec/stjarnfall-capture", "video", what, ...(root.sound ? ["sound"] : [])];
                recorder.running = true;
            }
        }
    }
    Process {
        id: recorder
        stdout: SplitParser {
            onRead: line => {
                try {
                    root.recording = JSON.parse(line).recording;
                    root.seconds = 0;
                } catch (error) {
                    console.warn("capture: unexpected answer");
                }
            }
        }
        onExited: root.recording = false
    }
    Timer {
        interval: 1000
        repeat: true
        running: root.recording
        onTriggered: root.seconds++
    }
}
