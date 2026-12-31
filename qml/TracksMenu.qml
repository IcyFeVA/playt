import QtQuick

Rectangle {
    id: root
    required property MpvPlayer player
    property bool open: false
    signal addSubtitles()

    width: 260
    height: Math.min(column.implicitHeight + 12, maxHeight)
    property real maxHeight: 400
    radius: 10
    color: Theme.panel
    visible: opacity > 0
    opacity: open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }

    component Heading: Text {
        leftPadding: 12
        topPadding: 8
        bottomPadding: 4
        color: Theme.inkSoft
        font { family: Theme.font; pixelSize: Theme.textSmall }
    }

    component Entry: Item {
        id: entry
        property string text
        property bool selected: false
        signal picked()
        width: column.width
        height: 32
        activeFocusOnTab: root.open
        Accessible.role: Accessible.MenuItem
        Accessible.name: text
        Keys.onReturnPressed: picked()
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: Theme.ink
            opacity: area.containsMouse || entry.activeFocus ? 0.12 : 0
        }
        Text {
            anchors { fill: parent; leftMargin: 12; rightMargin: 34 }
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            text: entry.text
            textFormat: Text.PlainText
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textBase; weight: entry.selected ? Font.DemiBold : Font.Normal }
        }
        Icon {
            anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter }
            width: 16; height: 16
            visible: entry.selected
            path: "M5 12.5l4.5 4.5L19 7.5"
        }
        MouseArea { id: area; anchors.fill: parent; hoverEnabled: true; onClicked: entry.picked() }
    }

    MouseArea { anchors.fill: parent; hoverEnabled: true }

    Flickable {
        anchors { fill: parent; margins: 6 }
        contentHeight: column.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        Column {
            id: column
            width: parent.width

            Heading { text: qsTr("Subtitles") }
            Entry {
                text: qsTr("Off")
                selected: !root.player.subtitleTracks.some(t => t.selected)
                onPicked: root.player.selectSubtitle(0)
            }
            Repeater {
                model: root.player.subtitleTracks
                Entry {
                    required property var modelData
                    text: modelData.label
                    selected: modelData.selected
                    onPicked: root.player.selectSubtitle(modelData.trackId)
                }
            }
            Entry { text: qsTr("Add subtitle file…"); onPicked: root.addSubtitles() }

            Heading { text: qsTr("Audio"); visible: root.player.audioTracks.length > 1 }
            Repeater {
                model: root.player.audioTracks.length > 1 ? root.player.audioTracks : []
                Entry {
                    required property var modelData
                    text: modelData.label
                    selected: modelData.selected
                    onPicked: root.player.selectAudio(modelData.trackId)
                }
            }
        }
    }
}
