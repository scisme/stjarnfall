// One page of the open notch. Pages fade over into each other
import QtQuick

Item {
    property bool current: false
    anchors.horizontalCenter: parent?.horizontalCenter
    y: 50
    visible: opacity > 0
    enabled: current
    opacity: current ? 1 : 0
    Behavior on opacity {
        NumberAnimation {
            duration: 180
        }
    }
}
