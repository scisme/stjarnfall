// A see-through window over the whole screen, for a menu that slides out from under the bar or the dock.
// A click outside the menu, or Esc, asks for it to be closed
import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: window
    property bool shown: false
    property bool fromTop: true
    // 0 is tucked away under the bar or dock, 1 is fully out
    property real slide: shown && backingWindowVisible ? 1 : 0
    default property alias content: area.data
    signal dismissed

    Behavior on slide {
        NumberAnimation {
            duration: window.shown ? 280 : 200
            easing.type: window.shown ? Easing.OutCubic : Easing.InCubic
        }
    }

    visible: shown || slide > 0
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.namespace: "stjarnfall-popup"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: shown ? null : nothing // clicks go through while it slides away

    Region {
        id: nothing
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: window.dismissed()
    }
    // Cut off at the edge of the bar or dock, so the menu seems to come out from under it
    FocusScope {
        id: area
        anchors.fill: parent
        anchors.topMargin: window.fromTop ? 34 : 0
        anchors.bottomMargin: window.fromTop ? 0 : 58
        clip: true
        focus: true
        Keys.onEscapePressed: window.dismissed()
    }
}
