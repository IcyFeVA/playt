import QtQuick

// A short confirmation, with at most one way to undo it.
Rectangle {
    id: root
    property string message
    property string action
    property var callback: null

    function show(text: string, actionText = "", then = null) {
        message = text
        action = actionText
        callback = then
        opacity = 1
        timer.interval = actionText ? 6000 : 1600
        timer.restart()
    }
    function hide() { timer.stop(); opacity = 0 }

    width: row.implicitWidth + 28
    height: 38
    radius: 8
    color: Theme.panel
    opacity: 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
    Timer { id: timer; onTriggered: root.opacity = 0 }
    Accessible.role: Accessible.AlertMessage
    Accessible.name: message

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 14
        Text {
            text: root.message
            textFormat: Text.PlainText
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textBase; features: { "tnum": 1 } }
        }
        Text {
            visible: root.action !== ""
            text: root.action
            color: Theme.ink
            font { family: Theme.font; pixelSize: Theme.textBase; weight: Font.DemiBold; underline: area.containsMouse }
            MouseArea {
                id: area
                anchors { fill: parent; margins: -10 }
                hoverEnabled: true
                onClicked: {
                    root.hide()
                    root.callback()
                }
            }
        }
    }
}
