// Stjärnfall desktop parts: the notch, the dock, the clipboard history and the workspaces.
// Set aside for now, so nothing uses them: the files of the assistant (Assistant*, assistant*) and of the agents in Herdr (Agents*, Herdr*, herdr-helper)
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
        onPopupChanged: if (popup) spaces.open = history.open = false // only one menu at a time
    }
    Workspaces {
        id: spaces
        onOpenChanged: if (open) {
            notch.popup = "";
            history.open = false;
        }
    }
    WorkspaceDots {
        workspaces: spaces
        apps: appList
    }
    Dock {
        apps: appList
    }
    Clipboard {
        id: history
        bar: notch
        onOpenChanged: if (open) {
            notch.popup = "";
            spaces.open = false;
        }
    }
}
