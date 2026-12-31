import QtQuick

// Scrubbing and looping in one strip. With the loop on, brackets sit around
// whatever repeats: the whole video at first, less once they are dragged in.
Item {
    id: root
    required property MpvPlayer player
    readonly property bool busy: scrub.pressed || opening.dragging || closing.dragging
    readonly property real duration: Math.max(player.duration, 0.001)

    property real scrubTime: 0
    property bool wasPaused: false

    implicitHeight: 36

    function xFor(time: real): real { return Math.max(0, Math.min(1, time / duration)) * width }
    function timeFor(x: real): real { return Math.max(0, Math.min(1, x / width)) * duration }

    function beginDrag() {
        wasPaused = player.paused
        player.paused = true
    }
    function endDrag() { player.paused = wasPaused }

    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: 4
        radius: 2
        color: Theme.ink
        opacity: 0.3
    }

    Rectangle {
        id: played
        readonly property real from: root.player.loop ? root.xFor(root.player.loopStart) : 0
        anchors.verticalCenter: parent.verticalCenter
        x: Math.min(from, playhead.centre)
        width: Math.max(0, playhead.centre - x)
        height: 4
        radius: 2
        color: Theme.ink
    }

    Rectangle {
        anchors.verticalCenter: parent.verticalCenter
        x: root.xFor(root.player.loopStart)
        width: root.xFor(root.player.loopEnd) - x
        height: 4
        color: Theme.pencil
        opacity: root.player.loop ? (scrub.containsMouse ? 0.9 : 0.75) : 0
        Behavior on opacity { NumberAnimation { duration: Theme.smooth } }
    }

    MouseArea {
        id: scrub
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        onPressed: mouse => {
            root.beginDrag()
            root.scrubTime = root.timeFor(mouse.x)
            root.player.seek(root.scrubTime)
        }
        onPositionChanged: mouse => {
            if (!pressed)
                return
            root.scrubTime = root.timeFor(mouse.x)
            root.player.seek(root.scrubTime)
        }
        onReleased: root.endDrag()
        onCanceled: root.endDrag()
    }

    Rectangle {
        id: playhead
        readonly property real centre: root.xFor(scrub.pressed ? root.scrubTime : root.player.position)
        x: centre - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: scrub.containsMouse || root.busy ? 20 : 14
        radius: 2
        color: Theme.ink
        Behavior on height { NumberAnimation { duration: Theme.fast } }
    }

    LoopHandle {
        id: opening
        x: root.xFor(root.player.loopStart)
        anchors.verticalCenter: parent.verticalCenter
        opacity: root.player.loop ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.smooth } }
        onDraggingChanged: if (dragging) root.beginDrag()
        onMoved: x => {
            const time = Math.min(root.timeFor(x), root.player.loopEnd - 0.1)
            root.player.setLoopStart(time)
            root.player.seek(time)
        }
        onReleased: {
            root.player.seek(root.player.loopStart)
            root.endDrag()
        }
        onReset: root.player.clearRange()
    }

    LoopHandle {
        id: closing
        closing: true
        x: root.xFor(root.player.loopEnd)
        anchors.verticalCenter: parent.verticalCenter
        opacity: opening.opacity
        visible: opacity > 0
        onDraggingChanged: if (dragging) root.beginDrag()
        onMoved: x => {
            const time = Math.max(root.timeFor(x), root.player.loopStart + 0.1)
            root.player.setLoopEnd(time)
            root.player.seek(time)
        }
        // Land just before the seam, so the new loop can be judged at once.
        onReleased: {
            root.player.seek(Math.max(root.player.loopStart, root.player.loopEnd - 1.2))
            root.endDrag()
        }
        onReset: root.player.clearRange()
    }

    Rectangle {
        id: bubble
        readonly property bool onHandle: opening.active || closing.active
        readonly property real at: opening.active ? opening.x
                                 : closing.active ? closing.x
                                 : scrub.mouseX
        visible: scrub.containsMouse || scrub.pressed || (onHandle && opening.visible)
        x: Math.max(0, Math.min(root.width - width, at - width / 2))
        y: -height - 6
        width: label.implicitWidth + 16
        height: 26
        radius: 6
        color: onHandle ? Theme.pencil : Theme.panel
        Text {
            id: label
            anchors.centerIn: parent
            text: {
                const p = root.player
                if (!bubble.onHandle)
                    return Theme.time(root.timeFor(scrub.mouseX), root.duration < 60)
                return Theme.time(opening.active ? p.loopStart : p.loopEnd, true)
                    + " (" + (p.loopEnd - p.loopStart).toFixed(1) + " s loop)"
            }
            color: bubble.onHandle ? Theme.booth : Theme.ink
            font { family: Theme.font; pixelSize: Theme.textSmall; weight: Font.Medium; features: { "tnum": 1 } }
        }
    }
}
