// The glass strip along the top of the screen, which curves down at both sides.
// Its other edges are just outside the screen, so only the line towards the windows shows
import QtQuick
import QtQuick.Shapes

Shape {
    id: glass
    property int thickness: 34
    readonly property int corner: 14

    anchors {
        left: parent.left
        right: parent.right
        top: parent.top
    }
    height: thickness + corner
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        fillColor: "#a608080c"
        strokeColor: "#59ffffff"
        strokeWidth: 1
        startX: -1
        startY: -1
        PathLine { x: glass.width + 1; y: -1 }
        PathLine { x: glass.width + 1; y: glass.height }
        PathLine { x: glass.width; y: glass.height }
        PathArc {
            x: glass.width - glass.corner
            y: glass.thickness
            radiusX: glass.corner
            radiusY: glass.corner
            direction: PathArc.Counterclockwise
        }
        PathLine { x: glass.corner; y: glass.thickness }
        PathArc {
            x: 0
            y: glass.height
            radiusX: glass.corner
            radiusY: glass.corner
            direction: PathArc.Counterclockwise
        }
        PathLine { x: -1; y: glass.height }
        PathLine { x: -1; y: -1 }
    }
}
