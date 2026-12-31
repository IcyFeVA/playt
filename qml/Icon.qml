import QtQuick
import QtQuick.Shapes

// A 24-unit line icon.
Item {
    id: root
    property string path
    property color color: Theme.ink
    property bool filled: false
    implicitWidth: 22
    implicitHeight: 22

    Shape {
        width: 24
        height: 24
        scale: root.width / 24
        transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.filled ? 1 : 1.8
            fillColor: root.filled ? root.color : "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.path }
        }
    }
}
