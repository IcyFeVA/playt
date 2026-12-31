import QtQuick
import QtQuick.Shapes

// One bracket of the loop range. Its x is the edge it marks; the grab area
// extends outwards, so the two brackets never fight over the pointer.
Item {
    id: root
    property bool closing: false
    readonly property bool active: area.containsMouse || area.pressed
    readonly property alias dragging: area.pressed
    signal moved(real timelineX)
    signal released()
    signal reset()

    width: 0
    height: 26

    Shape {
        width: 7
        height: parent.height
        x: root.closing ? 0 : -width
        preferredRendererType: Shape.CurveRenderer
        scale: root.active ? 1.18 : 1
        Behavior on scale { NumberAnimation { duration: Theme.fast } }
        ShapePath {
            strokeColor: Theme.pencil
            strokeWidth: 3
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin
            startX: root.closing ? 0 : 7; startY: 1.5
            PathLine { x: root.closing ? 5.5 : 1.5; y: 1.5 }
            PathLine { x: root.closing ? 5.5 : 1.5; y: root.height - 1.5 }
            PathLine { x: root.closing ? 0 : 7; y: root.height - 1.5 }
        }
    }

    MouseArea {
        id: area
        property real grab: 0
        width: 18
        height: parent.height + 14
        y: -7
        x: root.closing ? 0 : -width
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.SizeHorCursor
        onPressed: mouse => grab = mapToItem(root, mouse.x, 0).x
        onPositionChanged: mouse => {
            if (pressed)
                root.moved(mapToItem(root.parent, mouse.x, 0).x - grab)
        }
        onReleased: root.released()
        onDoubleClicked: root.reset()
    }
}
