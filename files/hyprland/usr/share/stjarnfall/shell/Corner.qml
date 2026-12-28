// A black shape in the screen's bottom left corner, with the same curves and shadow as the notch
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: shape
    property real corner: 14
    property int flare: 10 // how far it curves out along the edges
    default property alias content: inside.data

    Shape {
        y: -shape.flare
        width: shape.width + shape.flare
        height: shape.height + shape.flare
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: true
        layer.samples: 4
        layer.effect: MultiEffect {
            shadowEnabled: true
            shadowColor: "#000000"
            shadowOpacity: 0.45
            shadowBlur: 0.8
        }

        ShapePath {
            id: line
            readonly property real top: shape.flare
            readonly property real bottom: shape.flare + shape.height
            fillColor: "#000000"
            strokeWidth: -1
            startX: 0
            startY: 0
            PathArc { x: shape.flare; y: line.top; radiusX: shape.flare; radiusY: shape.flare; direction: PathArc.Counterclockwise }
            PathLine { x: shape.width - shape.corner; y: line.top }
            PathArc { x: shape.width; y: line.top + shape.corner; radiusX: shape.corner; radiusY: shape.corner }
            PathLine { x: shape.width; y: line.bottom - shape.flare }
            PathArc { x: shape.width + shape.flare; y: line.bottom; radiusX: shape.flare; radiusY: shape.flare; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: line.bottom }
        }
    }
    FocusScope {
        id: inside
        anchors.fill: parent
        clip: true
        focus: true
    }
}
