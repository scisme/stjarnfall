// Stjärnfall desktop parts: the notch, the dock, the clipboard history, the agents in Herdr and the workspaces.
// The assistant is set aside for now: Assistant.qml and AssistantCorner.qml aren't used
import QtQuick
import Quickshell

ShellRoot {
    Apps {
        id: appList
    }
    Notifications {
        id: inbox
        apps: appList
        gaming: spaces.gaming
        reading: notch.reading
    }
    Bar {
        id: notch
        notifications: inbox
        apps: appList
        onPopupChanged: if (popup) spaces.open = history.open = corner.open = false // only one menu at a time
    }
    Workspaces {
        id: spaces
        onOpenChanged: if (open) {
            notch.popup = "";
            history.open = corner.open = false;
        }
    }
    Dock {
        workspaces: spaces
        apps: appList
    }
    Clipboard {
        id: history
        bar: notch
        onOpenChanged: if (open) {
            notch.popup = "";
            spaces.open = corner.open = false;
        }
    }
    Herdr {
        id: agents
    }
    AgentsCorner {
        id: corner
        herdr: agents
        onOpenChanged: if (open) {
            notch.popup = "";
            spaces.open = history.open = false;
        }
    }
}
