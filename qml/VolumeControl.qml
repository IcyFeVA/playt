import QtQuick

// The slider slides out on hover. Scrolling over it still seeks, like everywhere
// else on a video: the wheel means one thing.
Item {
    id: root
    required property MpvPlayer player
    readonly property bool busy: drag.pressed
    readonly property bool open: hover.hovered || drag.pressed
    readonly property real level: player.muted ? 0 : player.volume / 100

    implicitHeight: 36
    implicitWidth: button.width + slider.width
    HoverHandler { id: hover }

    IconButton {
        id: button
        label: root.player.muted ? qsTr("Unmute") : qsTr("Mute")
        shortcut: "M"
        icon: "M4 9.5v5h3.5l4.5 4v-13l-4.5 4z"
            + (root.level === 0 ? "M16 9.5l5 5M21 9.5l-5 5" : "M15.5 9a4.2 4.2 0 0 1 0 6")
            + (root.level > 0.5 ? "M18.2 6.5a8 8 0 0 1 0 11" : "")
        onClicked: root.player.muted = !root.player.muted
    }

    Item {
        id: slider
        anchors { left: button.right; verticalCenter: parent.verticalCenter }
        width: root.open ? 84 : 0
        height: parent.height
        clip: true
        Behavior on width { NumberAnimation { duration: Theme.smooth; easing.type: Easing.OutCubic } }

        Item {
            id: rail
            x: 6
            width: 68
            height: parent.height
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width; height: 4; radius: 2
                color: Theme.ink; opacity: 0.3
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * root.level; height: 4; radius: 2
                color: Theme.ink
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: parent.width * root.level - 2
                width: 4; height: 14; radius: 2
                color: Theme.ink
            }
        }
        MouseArea {
            id: drag
            anchors.fill: parent
            preventStealing: true
            function apply(x: real) {
                root.player.muted = false
                root.player.volume = Math.max(0, Math.min(1, (x - rail.x) / rail.width)) * 100
            }
            onPressed: mouse => apply(mouse.x)
            onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
        }
    }
}
