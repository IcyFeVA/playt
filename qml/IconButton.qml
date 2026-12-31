import QtQuick

Item {
    id: root
    property alias icon: glyph.path
    property alias filled: glyph.filled
    property alias iconColor: glyph.color
    property string label
    property string shortcut
    property bool tipBelow: false
    property bool showTip: true
    readonly property alias hovered: area.containsMouse
    signal clicked()

    implicitWidth: 36
    implicitHeight: 36
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label
    Accessible.onPressAction: clicked()
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: Theme.ink
        opacity: area.pressed ? 0.24 : area.containsMouse ? 0.14 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    }
    Rectangle {
        anchors.fill: parent
        radius: 8
        color: "transparent"
        border { width: 2; color: Theme.ink }
        visible: root.activeFocus
    }
    Icon { id: glyph; anchors.centerIn: parent }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        onClicked: root.clicked()
    }

    Rectangle {
        id: tip
        readonly property real wantedX: (root.width - width) / 2
        // Keep the tip inside the window.
        function place() {
            const left = root.mapToItem(null, 0, 0).x
            const room = root.Window.width
            x = Math.max(8 - left, Math.min(wantedX, room - 8 - left - width))
        }
        onVisibleChanged: if (visible) place()
        y: root.tipBelow ? root.height + 6 : -height - 10
        width: tipText.implicitWidth + 20
        height: 28
        radius: 6
        color: Theme.panel
        visible: opacity > 0
        opacity: 0
        Text {
            id: tipText
            anchors.centerIn: parent
            text: root.label + (root.shortcut ? "  <font color='" + Theme.inkSoft + "'>" + root.shortcut + "</font>" : "")
            textFormat: Text.StyledText
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textSmall }
        }
        states: State {
            name: "shown"
            when: area.containsMouse && root.showTip && !area.pressed
            PropertyChanges { tip.opacity: 1 }
        }
        transitions: Transition {
            to: "shown"
            SequentialAnimation {
                PauseAnimation { duration: 450 }
                NumberAnimation { property: "opacity"; duration: Theme.fast }
            }
        }
    }
}
