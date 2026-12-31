import QtQuick

// Fits the window until zoomed. Mouse wheel zooms at the pointer; a touchpad
// pans with two fingers and zooms with a pinch or Ctrl.
Item {
    id: root
    property url source
    property size natural
    property bool vector: false

    readonly property real dpr: Screen.devicePixelRatio
    readonly property size pixels: natural.width > 0 ? natural : Qt.size(image.implicitWidth, image.implicitHeight)
    readonly property real fitScale: pixels.width > 0
        ? Math.min(vector ? Infinity : 1 / dpr, width / pixels.width, height / pixels.height) : 1
    property bool fitted: true
    property real zoom: 1                               // Used when not fitted.
    readonly property real shownScale: fitted ? fitScale : zoom
    readonly property int percent: Math.round(shownScale * dpr * 100)
    readonly property bool pannable: image.width > width + 0.5 || image.height > height + 0.5
    property real panX: 0
    property real panY: 0
    signal failed()

    function reset() { fitted = true; panX = 0; panY = 0 }

    function panTo(x: real, y: real) {
        const maxX = Math.max(0, (pixels.width * shownScale - width) / 2)
        const maxY = Math.max(0, (pixels.height * shownScale - height) / 2)
        panX = Math.max(-maxX, Math.min(maxX, x))
        panY = Math.max(-maxY, Math.min(maxY, y))
    }

    function zoomTo(scale: real, px: real, py: real) {
        const before = shownScale
        const next = Math.min(scale, 32 / dpr)
        if (next <= fitScale) {
            reset()
            return
        }
        const rx = px - width / 2, ry = py - height / 2
        fitted = false
        zoom = next
        panTo(rx - (rx - panX) * next / before, ry - (ry - panY) * next / before)
    }
    function zoomBy(factor: real, px: real, py: real) { zoomTo(shownScale * factor, px, py) }
    function step(direction: int) { zoomBy(direction > 0 ? 1.25 : 0.8, width / 2, height / 2) }
    function actualSize() { zoomTo(1 / dpr, width / 2, height / 2) }

    onWidthChanged: panTo(panX, panY)
    onHeightChanged: panTo(panX, panY)
    onSourceChanged: reset()

    Image {
        id: image
        source: root.source
        width: root.pixels.width * root.shownScale
        height: root.pixels.height * root.shownScale
        x: (root.width - width) / 2 + root.panX
        y: (root.height - height) / 2 + root.panY
        asynchronous: true
        autoTransform: true
        retainWhileLoading: true
        cache: false
        mipmap: true
        // Past 400% people are looking at pixels, so show pixels.
        smooth: root.vector || root.shownScale * root.dpr < 4
        onStatusChanged: if (status === Image.Error) root.failed()
    }

    // Vectors are drawn again at the size they are shown.
    Binding {
        target: image
        property: "sourceSize"
        when: root.vector
        value: Qt.size(redraw.w, redraw.h)
    }
    Timer {
        id: redraw
        property real w: 1024
        property real h: 1024
        interval: 120
        onTriggered: {
            const scale = Math.min(root.shownScale * root.dpr, 8192 / Math.max(root.pixels.width, root.pixels.height))
            w = Math.ceil(root.pixels.width * scale)
            h = Math.ceil(root.pixels.height * scale)
        }
    }
    onShownScaleChanged: if (vector) redraw.restart()

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse
        onWheel: event => root.zoomBy(Math.pow(1.2, event.angleDelta.y / 120), event.x, event.y)
    }
    WheelHandler {
        acceptedDevices: PointerDevice.TouchPad
        onWheel: event => {
            const delta = event.pixelDelta.x || event.pixelDelta.y ? event.pixelDelta : event.angleDelta
            if (event.modifiers & Qt.ControlModifier)
                root.zoomBy(Math.pow(1.01, delta.y), event.x, event.y)
            else
                root.panTo(root.panX + delta.x, root.panY + delta.y)
        }
    }
    PinchHandler {
        target: null
        property real last: 1
        onActiveChanged: last = 1
        onActiveScaleChanged: {
            root.zoomBy(activeScale / last, centroid.position.x, centroid.position.y)
            last = activeScale
        }
    }
}
