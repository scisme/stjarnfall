// A thick slider with an icon in its left end, like the volume
import QtQuick

Rectangle {
    id: slide
    property real value: 0 // from 0 to 1
    property string icon: ""
    property bool faded: false
    signal moved(real value)
    signal released
    signal pressedIcon
    readonly property real level: Math.max(0, Math.min(1, value))
    width: parent?.width ?? 0
    height: 26
    radius: 13
    color: "#1fffffff"
    Rectangle {
        width: parent.height + (parent.width - parent.height) * slide.level
        height: parent.height
        radius: 13
        color: slide.faded ? "#73ffffff" : "#ffffff"
    }
    MouseArea {
        anchors.fill: parent
        function follow(x) {
            slide.moved(Math.max(0, Math.min(1, (x - height) / (width - height))));
        }
        onPressed: event => follow(event.x)
        onPositionChanged: event => follow(event.x)
        onReleased: slide.released()
        onWheel: event => {
            slide.moved(Math.max(0, Math.min(1, slide.level + (event.angleDelta.y > 0 ? 0.05 : -0.05))));
            slide.released();
        }
    }
    Text {
        width: 26
        height: parent.height
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: slide.icon
        color: "#08080c"
        font.family: "Symbols Nerd Font"
        font.pixelSize: 15
        MouseArea {
            anchors.fill: parent
            onClicked: slide.pressedIcon()
        }
    }
}
