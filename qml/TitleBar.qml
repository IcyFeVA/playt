import QtQuick
import QtQuick.Layouts

Item {
    id: root
    property string title
    signal minimize()
    signal close()

    implicitHeight: 48
    RowLayout {
        anchors { fill: parent; leftMargin: 16; rightMargin: 8 }
        spacing: 2
        Text {
            Layout.fillWidth: true
            text: root.title
            textFormat: Text.PlainText
            elide: Text.ElideMiddle
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textBase; weight: Font.Medium }
        }
        IconButton {
            label: qsTr("Minimize"); tipBelow: true
            icon: "M6 17h12"
            onClicked: root.minimize()
        }
        IconButton {
            label: qsTr("Close"); shortcut: "Q"; tipBelow: true
            icon: "M6.5 6.5l11 11M17.5 6.5l-11 11"
            onClicked: root.close()
        }
    }
}
