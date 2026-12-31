import QtQuick
import QtQuick.Shapes

Rectangle {
    id: root
    property bool dropping: false
    signal browse()
    color: Theme.booth

    component Bracket: Shape {
        id: bracket
        property bool closing: false
        width: 20
        height: 132
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: Theme.pencil
            strokeWidth: 6
            fillColor: "transparent"
            capStyle: ShapePath.FlatCap
            joinStyle: ShapePath.MiterJoin
            startX: bracket.closing ? 0 : 20; startY: 3
            PathLine { x: bracket.closing ? 17 : 3; y: 3 }
            PathLine { x: bracket.closing ? 17 : 3; y: 129 }
            PathLine { x: bracket.closing ? 0 : 20; y: 129 }
        }
    }

    Column {
        id: words
        anchors.centerIn: parent
        spacing: 14
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: root.dropping ? qsTr("Let go to open") : qsTr("Drop a video or image")
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textLarge; weight: Font.DemiBold; letterSpacing: -0.3 }
        }
        Rectangle {
            id: button
            anchors.horizontalCenter: parent.horizontalCenter
            width: caption.implicitWidth + 32
            height: 38
            radius: 8
            color: area.pressed ? "#3d554e" : area.containsMouse ? "#354b44" : Theme.panel
            border { width: activeFocus ? 2 : 0; color: Theme.ink }
            opacity: root.dropping ? 0 : 1
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: caption.text
            Keys.onReturnPressed: root.browse()
            Text {
                id: caption
                anchors.centerIn: parent
                text: qsTr("Choose a file")
                color: Theme.ink
                font { family: Theme.font; pixelSize: Theme.textBase; weight: Font.Medium }
            }
            MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: root.browse() }
        }
    }

    property real reach: words.width / 2 + (dropping ? 58 : 36)
    Behavior on reach { NumberAnimation { duration: Theme.smooth; easing.type: Easing.OutBack } }
    Bracket { anchors.verticalCenter: parent.verticalCenter; x: root.width / 2 - root.reach - width }
    Bracket { anchors.verticalCenter: parent.verticalCenter; x: root.width / 2 + root.reach; closing: true }
}
