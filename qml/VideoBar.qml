import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property MpvPlayer player
    property bool fullscreen: false
    property bool tracksOpen: false
    readonly property bool busy: timeline.busy || volume.busy
    readonly property alias timeline: timeline
    signal toggleFullscreen()
    signal toggleTracks()
    signal toggleLoop()

    implicitHeight: 52

    component Clock: Text {
        color: Theme.ink
        font { family: Theme.font; pixelSize: Theme.textBase; weight: Font.Medium; features: { "tnum": 1 } }
    }

    // Clicks between the controls are not clicks on the video.
    MouseArea { anchors.fill: parent; hoverEnabled: true }

    RowLayout {
        anchors { fill: parent; leftMargin: 10; rightMargin: 10; bottomMargin: 8 }
        spacing: 2

        IconButton {
            label: root.player.paused || root.player.ended ? qsTr("Play") : qsTr("Pause")
            shortcut: qsTr("Space")
            filled: true
            icon: root.player.ended || root.player.paused ? "M8 5.5v13l10.5-6.5z" : "M7 5.5h3v13h-3zM14 5.5h3v13h-3z"
            onClicked: root.player.togglePlay()
        }
        Clock {
            Layout.leftMargin: 6
            text: Theme.time(timeline.busy ? timeline.timeFor(timeline.xFor(root.player.position)) : root.player.position, false)
        }
        Timeline {
            id: timeline
            player: root.player
            Layout.fillWidth: true
            Layout.leftMargin: 20
            Layout.rightMargin: 20
        }
        Clock {
            Layout.rightMargin: 6
            text: Theme.time(root.player.duration, false)
            color: Theme.inkSoft
            visible: root.width > 520
        }
        IconButton {
            label: root.player.loop ? qsTr("Stop looping") : qsTr("Loop")
            shortcut: "L"
            icon: "M17 2.8l3.2 3.2-3.2 3.2M3.8 11.2v-2.2a3 3 0 0 1 3-3h13.2M7 21.2l-3.2-3.2 3.2-3.2M20.2 12.8v2.2a3 3 0 0 1-3 3h-13.2"
            iconColor: root.player.loop ? Theme.pencil : Theme.ink
            onClicked: root.toggleLoop()
        }
        VolumeControl {
            id: volume
            player: root.player
            visible: root.player.audioTracks.length > 0
        }
        IconButton {
            label: qsTr("Subtitles and audio")
            showTip: !root.tracksOpen
            icon: "M4 5.5h16v13h-16zM7.5 11.5h3M13.5 11.5h3M7.5 15h6M16.4 15h.1"
            visible: root.width > 440
            onClicked: root.toggleTracks()
        }
        IconButton {
            label: root.fullscreen ? qsTr("Leave full screen") : qsTr("Full screen")
            shortcut: "F"
            icon: root.fullscreen ? "M9 4v5h-5M15 4v5h5M9 20v-5h-5M15 20v-5h5" : "M4 9v-5h5M20 9v-5h-5M4 15v5h5M20 15v5h-5"
            onClicked: root.toggleFullscreen()
        }
    }
}
