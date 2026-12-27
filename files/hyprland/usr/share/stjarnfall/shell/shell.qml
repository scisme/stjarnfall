// Stjärnfall desktop parts: the top bar, the dock, the start menu and the workspace overview
import QtQuick
import Quickshell

ShellRoot {
    Apps {
        id: appList
    }
    Bar {
        power: menu.power
    }
    Overview {}
    Dock {
        apps: appList
        startMenu: menu
    }
    StartMenu {
        id: menu
        apps: appList
    }
}
