// A small live picture of a window, with the app's icon on it
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

Rectangle {
    required property var apps
    property string address
    property string appId
    property bool capture: true
    property bool icon: true
    readonly property size shape: view.sourceSize // of the window itself
    radius: 6
    color: "#66101016"
    border.width: 1
    border.color: "#33ffffff"
    clip: true
    ScreencopyView {
        id: view
        anchors.fill: parent
        anchors.margins: 1
        layer.enabled: true // otherwise a see-through window makes a hole in what is behind its picture
        live: true
        captureSource: parent.capture
            ? ToplevelManager.toplevels.values.find(t => `0x${t.HyprlandToplevel.address}` === parent.address) ?? null
            : null
    }
    Image {
        visible: parent.icon || !view.hasContent
        anchors.centerIn: parent
        width: Math.min(28, parent.width * 0.5, parent.height * 0.5)
        height: width
        sourceSize: Qt.size(56, 56)
        source: parent.appId ? parent.apps.icon(parent.apps.idOf(parent.appId)) : ""
    }
}
