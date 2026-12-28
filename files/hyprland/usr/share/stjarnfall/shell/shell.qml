// Stjärnfall desktop parts: the notch, the dock, the clipboard history, the assistant and the workspaces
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
        reading: notch.popup === "notifications"
    }
    Bar {
        id: notch
        notifications: inbox
        assistant: helper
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
    Dock {
        workspaces: spaces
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
    Assistant {
        id: helper
        apps: appList
        open: notch.popup === "assistant"
        onClosed: notch.popup = ""
    }
}
