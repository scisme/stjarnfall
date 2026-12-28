// Stjärnfall desktop parts: the top bar, the dock, the start menu and the workspace overview
import QtQuick
import Quickshell

ShellRoot {
    Apps {
        id: appList
    }
    Bar {
        startMenu: menu
    }
    Overview {}
    Dock {
        apps: appList
    }
    StartMenu {
        id: menu
        apps: appList
    }
}
