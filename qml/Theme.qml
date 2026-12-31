pragma Singleton
import QtQuick

QtObject {
    // Yellow is reserved for the loop: the grease pencil editors mark film with.
    readonly property color pencil: "#ffcf33"
    readonly property color booth: "#1c2b27"     // Empty window
    readonly property color panel: "#263833"     // Menus, toasts, tooltips
    readonly property color ink: "#f4f7f5"       // Text and icons
    readonly property color inkSoft: "#b9c6c0"
    readonly property color wall: "#262626"      // Behind images: neutral, so colours read true

    readonly property string font: "Hanken Grotesk"
    readonly property int textSmall: 13
    readonly property int textBase: 14
    readonly property int textLarge: 26

    readonly property int fast: 120
    readonly property int smooth: 200

    function time(seconds: real, tenths: bool): string {
        const total = Math.max(0, tenths ? Math.round(seconds * 10) / 10 : Math.floor(seconds))
        const h = Math.floor(total / 3600)
        const m = Math.floor(total / 60) % 60
        const s = total % 60
        const ss = (s < 10 ? "0" : "") + (tenths ? s.toFixed(1) : s)
        return h > 0 ? h + ":" + (m < 10 ? "0" : "") + m + ":" + ss : m + ":" + ss
    }
}
