// The glass strip along the top or bottom of the screen, which curves away from the edge at both sides.
// Its other edges are just outside the screen, so only the line towards the windows shows
import QtQuick
import QtQuick.Shapes

Shape {
    id: glass
    property bool atBottom: false
    property int thickness: 34
    readonly property int corner: 14

    anchors {
        left: parent.left
        right: parent.right
        top: atBottom ? undefined : parent.top
        bottom: atBottom ? parent.bottom : undefined
    }
    height: thickness + corner
    preferredRendererType: Shape.CurveRenderer
    transform: Scale { // the bottom one is the top one upside down
        origin.y: glass.height / 2
        yScale: glass.atBottom ? -1 : 1
    }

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
