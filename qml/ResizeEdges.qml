import QtQuick

// The window draws no frame, so it brings its own edges to resize by.
Item {
    id: root
    readonly property int grip: 6

    component Edge: MouseArea {
        required property int edges
        cursorShape: edges === Qt.LeftEdge || edges === Qt.RightEdge ? Qt.SizeHorCursor
                   : edges === Qt.TopEdge || edges === Qt.BottomEdge ? Qt.SizeVerCursor
                   : edges === (Qt.TopEdge | Qt.LeftEdge) || edges === (Qt.BottomEdge | Qt.RightEdge) ? Qt.SizeFDiagCursor
                   : Qt.SizeBDiagCursor
        onPressed: Window.window.startSystemResize(edges)
    }

    Edge { edges: Qt.LeftEdge; width: root.grip; height: parent.height }
    Edge { edges: Qt.RightEdge; width: root.grip; height: parent.height; anchors.right: parent.right }
    Edge { edges: Qt.TopEdge; height: root.grip; width: parent.width }
    Edge { edges: Qt.BottomEdge; height: root.grip; width: parent.width; anchors.bottom: parent.bottom }
    Edge { edges: Qt.TopEdge | Qt.LeftEdge; width: 12; height: 12 }
    Edge { edges: Qt.TopEdge | Qt.RightEdge; width: 12; height: 12; anchors.right: parent.right }
    Edge { edges: Qt.BottomEdge | Qt.LeftEdge; width: 12; height: 12; anchors.bottom: parent.bottom }
    Edge { edges: Qt.BottomEdge | Qt.RightEdge; width: 12; height: 12; anchors { right: parent.right; bottom: parent.bottom } }
}
