// A black tab that hangs from the screen's top edge, or stands on the bottom edge. It curves out into the edge, is rounded
// at the other end, and throws a soft shadow. Its content is cut off at its edges, so it can grow and shrink around it
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: notch
    property real corner: 14
    property int flare: 10 // how far it curves out into the edge
    property bool atBottom: false
    default property alias content: inside.data

    Shape {
        x: -notch.flare
        width: notch.width + 2 * notch.flare
        height: notch.height
        rotation: notch.atBottom ? 180 : 0
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: true
        layer.samples: 4
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.45
            shadowBlur: 0.8
            shadowVerticalOffset: 3
        }

        ShapePath {
            id: line
            readonly property real left: notch.flare
            readonly property real right: notch.flare + notch.width
            readonly property real bottom: notch.height
            fillColor: "#000000"
            strokeWidth: -1
            startX: 0
            startY: 0
            PathArc { x: line.left; y: notch.flare; radiusX: notch.flare; radiusY: notch.flare }
            PathLine { x: line.left; y: line.bottom - notch.corner }
            PathArc { x: line.left + notch.corner; y: line.bottom; radiusX: notch.corner; radiusY: notch.corner; direction: PathArc.Counterclockwise }
            PathLine { x: line.right - notch.corner; y: line.bottom }
            PathArc { x: line.right; y: line.bottom - notch.corner; radiusX: notch.corner; radiusY: notch.corner; direction: PathArc.Counterclockwise }
            PathLine { x: line.right; y: notch.flare }
            PathArc { x: line.right + notch.flare; y: 0; radiusX: notch.flare; radiusY: notch.flare }
        }
    }
    FocusScope {
        id: inside
        anchors.fill: parent
        clip: true
        focus: true
    }
}
