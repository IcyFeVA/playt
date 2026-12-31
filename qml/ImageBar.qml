import QtQuick
import QtQuick.Layouts

Item {
    id: root
    required property ImageView view
    property bool fullscreen: false
    signal toggleFullscreen()

    implicitHeight: 52
    MouseArea { anchors.fill: parent; hoverEnabled: true }

    RowLayout {
        anchors { fill: parent; leftMargin: 16; rightMargin: 10; bottomMargin: 8 }
        spacing: 2
        Text {
            Layout.fillWidth: true
            text: root.view.pixels.width + " × " + root.view.pixels.height
            color: Theme.inkSoft
            font { family: Theme.font; pixelSize: Theme.textBase; features: { "tnum": 1 } }
        }
        IconButton {
            label: qsTr("Zoom out"); shortcut: "−"
            icon: "M6 12h12"
            onClicked: root.view.step(-1)
        }
        Item {
            id: level
            implicitWidth: 56
            implicitHeight: 36
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: qsTr("Switch between fit and actual size")
            function toggle() { root.view.fitted ? root.view.actualSize() : root.view.reset() }
            Keys.onReturnPressed: toggle()
            Rectangle {
                anchors.fill: parent
                radius: 8
                color: Theme.ink
                opacity: levelArea.containsMouse || level.activeFocus ? 0.14 : 0
            }
            Text {
                anchors.centerIn: parent
                text: root.view.percent + "%"
                color: Theme.ink
                font { family: Theme.font; pixelSize: Theme.textBase; weight: Font.Medium; features: { "tnum": 1 } }
            }
            MouseArea { id: levelArea; anchors.fill: parent; hoverEnabled: true; onClicked: level.toggle() }
        }
        IconButton {
            label: qsTr("Zoom in"); shortcut: "+"
            icon: "M6 12h12M12 6v12"
            onClicked: root.view.step(1)
        }
        IconButton {
            label: root.fullscreen ? qsTr("Leave full screen") : qsTr("Full screen")
            shortcut: "F"
            icon: root.fullscreen ? "M9 4v5h-5M15 4v5h5M9 20v-5h-5M15 20v-5h5" : "M4 9v-5h5M20 9v-5h-5M4 15v5h5M20 15v5h-5"
            onClicked: root.toggleFullscreen()
        }
    }
}
