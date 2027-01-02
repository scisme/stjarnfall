// A black tab that hangs from the screen's top edge, stands on the bottom edge, or sticks out from the left one. It curves out into the edge, is rounded
// at the other end, and throws a soft shadow. Or it's made of glass: see-through, with a bright rim. Hyprland blurs what is behind it.
// Its content is cut off at its edges, so it can grow and shrink around it
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

Item {
    id: notch
    property real corner: 14
    property int flare: 10 // how far it curves out into the edge
    property int beyond: 0 // how far it goes on past the screen's edge, so that the edge isn't one of the glass
    property bool atBottom: false
    property bool atLeft: false
    readonly property real along: atLeft ? height : width // along the edge, and away from it
    readonly property real away: atLeft ? width : height
    property bool glass: false
    property bool glow: glass // light in the lower end, which the plugin hyprglass has by itself
    property real rim: glass ? 2 : 0 // how thick the bright line along the edge is
    property real tint: 1 // how dark the glass is, from 0 to 1
    default property alias content: inside.data

    Shape {
        // Drawn as if it hangs from the top, and turned around its middle
        x: (notch.atLeft ? (notch.away - notch.beyond) / 2 : notch.width / 2) - width / 2
        y: (notch.atLeft ? notch.height / 2 : (notch.height + (notch.atBottom ? notch.beyond : -notch.beyond)) / 2) - height / 2
        width: notch.along + 2 * notch.flare
        height: notch.away + notch.beyond
        rotation: notch.atLeft ? -90 : notch.atBottom ? 180 : 0
        preferredRendererType: Shape.CurveRenderer
        layer.enabled: true
        layer.samples: 4
        layer.effect: MultiEffect {
            shadowEnabled: !notch.glass // it would show through
            shadowColor: "#000000"
            shadowOpacity: 0.45
            shadowBlur: 0.8
            shadowVerticalOffset: 3
        }

        ShapePath {
            id: line
            readonly property real left: notch.flare
            readonly property real right: notch.flare + notch.along
            readonly property real top: notch.beyond
            readonly property real bottom: notch.away + notch.beyond
            fillColor: notch.glass ? Qt.rgba(0, 0, 0, notch.tint) : "#000000"
            strokeWidth: -1
            startX: 0
            startY: 0
            PathLine { x: 0; y: line.top }
            PathArc { x: line.left; y: line.top + notch.flare; radiusX: notch.flare; radiusY: notch.flare }
            PathLine { x: line.left; y: line.bottom - notch.corner }
            PathArc { x: line.left + notch.corner; y: line.bottom; radiusX: notch.corner; radiusY: notch.corner; direction: PathArc.Counterclockwise }
            PathLine { x: line.right - notch.corner; y: line.bottom }
            PathArc { x: line.right; y: line.bottom - notch.corner; radiusX: notch.corner; radiusY: notch.corner; direction: PathArc.Counterclockwise }
            PathLine { x: line.right; y: line.top + notch.flare }
            PathArc { x: line.right + notch.flare; y: line.top; radiusX: notch.flare; radiusY: notch.flare }
            PathLine { x: line.right + notch.flare; y: 0 }
        }
        ShapePath { // light that falls on the glass: a rim along the edge, and a soft glow at the lower end
            id: light
            readonly property real half: notch.rim / 2 // the line stays inside the shape
            fillGradient: LinearGradient {
                y1: line.top
                y2: line.bottom
                GradientStop { position: 0; color: "#00ffffff" }
                GradientStop { position: Math.max(0, 1 - 70 / Math.max(1, notch.away)); color: "#00ffffff" }
                GradientStop { position: 1; color: notch.glow ? "#1cffffff" : "#00ffffff" }
            }
            strokeColor: notch.rim > 0 ? "#38ffffff" : "transparent"
            strokeWidth: notch.rim > 0 ? notch.rim : -1
            startX: 0
            startY: line.top - light.half
            PathArc { x: line.left + light.half; y: line.top + notch.flare; radiusX: notch.flare + light.half; radiusY: notch.flare + light.half }
            PathLine { x: line.left + light.half; y: line.bottom - notch.corner }
            PathArc { x: line.left + notch.corner; y: line.bottom - light.half; radiusX: notch.corner - light.half; radiusY: notch.corner - light.half; direction: PathArc.Counterclockwise }
            PathLine { x: line.right - notch.corner; y: line.bottom - light.half }
            PathArc { x: line.right - light.half; y: line.bottom - notch.corner; radiusX: notch.corner - light.half; radiusY: notch.corner - light.half; direction: PathArc.Counterclockwise }
            PathLine { x: line.right - light.half; y: line.top + notch.flare }
            PathArc { x: line.right + notch.flare; y: line.top - light.half; radiusX: notch.flare + light.half; radiusY: notch.flare + light.half }
        }
    }
    FocusScope {
        id: inside
        anchors.fill: parent
        clip: true
        focus: true
    }
}
