// Stjärnfall desktop parts: the top bar, the dock, the start menu, the clipboard history and the workspace overview
import QtQuick
import Quickshell

ShellRoot {
    Apps {
        id: appList
    }
    Bar {
        id: bar
        startMenu: menu
        onPopupChanged: if (popup) menu.open = history.open = false // only one menu at a time
    }
    Overview {}
    Dock {
        apps: appList
    }
    StartMenu {
        id: menu
        apps: appList
        onOpenChanged: if (open) {
            bar.popup = "";
            history.open = false;
        }
    }
    Clipboard {
        id: history
        startMenu: menu
        onOpenChanged: if (open) {
            bar.popup = "";
            menu.open = false;
        }
    }
}
