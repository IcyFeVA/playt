import QtCore
import QtQuick
import QtQuick.Dialogs

Window {
    id: win

    property string mode: "empty" // "empty", "video" or "image"
    property url current
    property string fileName
    property bool sized: false
    readonly property bool fullscreen: visibility === Window.FullScreen
    readonly property alias player: player
    readonly property alias imageView: imageView
    readonly property alias bar: videoBar
    readonly property alias toast: toast
    readonly property alias chromeShown: chrome.shown

    width: 960
    height: 540
    minimumWidth: 380
    minimumHeight: 214
    visible: true
    title: fileName || "Playt"
    color: mode === "image" ? Theme.wall : mode === "video" ? "black" : Theme.booth
    flags: Qt.Window | Qt.FramelessWindowHint

    function open(url: url) {
        const info = Files.inspect(url)
        if (info.kind === "missing") {
            toast.show(qsTr("Can't find %1").arg(info.name))
            return
        }
        remember()
        settle.stop()
        toast.hide()
        tracks.open = false
        current = url
        fileName = info.name
        sized = false

        if (info.kind === "image") {
            player.stop()
            mode = "image"
            imageView.vector = info.vector
            imageView.natural = Qt.size(info.width, info.height)
            imageView.source = url
            if (info.width > 0)
                fitWindow(info.width / Screen.devicePixelRatio, info.height / Screen.devicePixelRatio)
        } else {
            mode = "video"
            imageView.source = ""
            player.loop = info.animated === true
            const resume = info.animated ? 0 : Files.resumePosition(url)
            player.load(url, resume)
            if (resume > 0)
                toast.show(qsTr("Resumed at %1").arg(Theme.time(resume, false)), qsTr("Start over"), () => player.seek(0))
        }
        chrome.poke()
    }

    function remember() {
        if (mode === "video" && player.loaded)
            Files.savePosition(current, player.position, player.duration)
    }

    // Wrap the window around the picture, within 80% of the screen.
    function fitWindow(w: real, h: real) {
        if (sized || w <= 0 || h <= 0)
            return
        sized = true
        if (visibility !== Window.Windowed)
            return
        const scale = Math.min(1, Screen.desktopAvailableWidth * 0.8 / w, Screen.desktopAvailableHeight * 0.8 / h)
        width = Math.max(minimumWidth, Math.round(w * scale))
        height = Math.max(minimumHeight, Math.round(h * scale))
    }

    function toggleFullscreen() { fullscreen ? showNormal() : showFullScreen() }

    function toggleLoop() {
        player.loop = !player.loop
        toast.show(!player.loop ? qsTr("Loop off")
                   : player.hasRange ? qsTr("Looping %1 to %2").arg(Theme.time(player.loopStart, true)).arg(Theme.time(player.loopEnd, true))
                   : qsTr("Loop on"))
        chrome.poke()
    }

    function nudgeVolume(by: real) {
        const volume = Math.max(0, Math.min(100, Math.round(player.volume + by)))
        player.muted = false
        player.volume = volume
        toast.show(qsTr("Volume %1%").arg(volume))
    }

    onClosing: remember()

    Settings {
        category: "player"
        property alias volume: player.volume
        property alias muted: player.muted
    }

    SleepInhibitor { active: win.mode === "video" && player.loaded && !player.paused && !player.ended }

    Item {
        id: stage
        anchors.fill: parent

        // Always present: mpv needs its surface before it can open a file.
        MpvPlayer {
            id: player
            anchors.fill: parent
            opacity: win.mode === "video" ? 1 : 0
            onVideoSizeChanged: win.fitWindow(videoSize.width / Screen.devicePixelRatio, videoSize.height / Screen.devicePixelRatio)
            onFailed: reason => {
                win.mode = "empty"
                win.fileName = ""
                toast.show(reason)
            }
        }

        ImageView {
            id: imageView
            anchors.fill: parent
            visible: win.mode === "image"
            onFailed: {
                win.mode = "empty"
                win.fileName = ""
                toast.show(qsTr("Playt can't read this format"))
            }
        }

        // Click plays, double-click goes full screen, drag moves the window (or
        // the image, once zoomed).
        MouseArea {
            id: surface
            property point origin
            property point pan
            property bool moved: false
            anchors.fill: parent
            cursorShape: !chrome.shown ? Qt.BlankCursor
                       : win.mode === "image" && imageView.pannable ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor)
                       : Qt.ArrowCursor
            onPressed: mouse => {
                origin = Qt.point(mouse.x, mouse.y)
                pan = Qt.point(imageView.panX, imageView.panY)
                moved = false
            }
            onPositionChanged: mouse => {
                const dx = mouse.x - origin.x, dy = mouse.y - origin.y
                if (!moved && Math.hypot(dx, dy) < Application.styleHints.startDragDistance)
                    return
                if (win.mode === "image" && imageView.pannable) {
                    imageView.panTo(pan.x + dx, pan.y + dy)
                } else if (!moved && !win.fullscreen) {
                    win.startSystemMove()
                }
                moved = true
            }
            onClicked: {
                if (moved)
                    return
                if (tracks.open)
                    tracks.open = false
                else if (win.mode === "video")
                    player.togglePlay()
            }
            onDoubleClicked: {
                if (win.mode === "video")
                    player.togglePlay() // Take back the first click.
                if (win.mode !== "empty")
                    win.toggleFullscreen()
            }
        }

        // Scrolling moves through the video, a hundredth of it per tick. Fast
        // ticks outrun the player, so they add up here instead.
        WheelHandler {
            id: wheel
            property real target: 0
            enabled: win.mode === "video" && player.loaded && !tracks.open && !videoBar.busy
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                const from = settle.running ? target : player.position
                const step = event.angleDelta.y / 120 * player.duration / 100
                target = Math.max(0, Math.min(player.duration - 0.1, from + step))
                settle.restart()
                player.seek(target)
                chrome.poke()
            }
        }
        Timer { id: settle; interval: 400 }

        EmptyState {
            anchors.fill: parent
            visible: win.mode === "empty"
            dropping: drop.containsDrag
            onBrowse: fileDialog.open()
            MouseArea {
                anchors.fill: parent
                z: -1
                onPressed: win.startSystemMove()
            }
        }
    }

    // Controls step aside when the pointer rests or leaves the window.
    Item {
        id: chrome
        property bool shown: true
        property point last
        readonly property bool held: win.mode === "empty" || tracks.open || videoBar.busy
            || topHover.hovered || bottomHover.hovered
        anchors.fill: parent
        opacity: shown ? 1 : 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Theme.smooth } }

        function poke() { shown = true; idle.restart() }
        onHeldChanged: idle.restart()

        Timer {
            id: idle
            interval: 1800
            running: true
            onTriggered: if (!chrome.held) chrome.shown = false
        }

        Rectangle {
            width: parent.width
            height: 96
            visible: win.mode !== "empty"
            gradient: Gradient {
                GradientStop { position: 0; color: "#99000000" }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Rectangle {
            width: parent.width
            height: 130
            anchors.bottom: parent.bottom
            visible: win.mode !== "empty"
            gradient: Gradient {
                GradientStop { position: 0; color: "transparent" }
                GradientStop { position: 1; color: "#cc000000" }
            }
        }

        TitleBar {
            width: parent.width
            title: win.fileName
            onMinimize: win.showMinimized()
            onClose: win.close()
            HoverHandler { id: topHover }
        }

        Item {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 52
            HoverHandler { id: bottomHover }
            VideoBar {
                id: videoBar
                anchors.fill: parent
                visible: win.mode === "video"
                player: player
                fullscreen: win.fullscreen
                tracksOpen: tracks.open
                onToggleFullscreen: win.toggleFullscreen()
                onToggleLoop: win.toggleLoop()
                onToggleTracks: tracks.open = !tracks.open
            }
            ImageBar {
                anchors.fill: parent
                visible: win.mode === "image"
                view: imageView
                fullscreen: win.fullscreen
                onToggleFullscreen: win.toggleFullscreen()
            }
        }

        TracksMenu {
            id: tracks
            anchors { right: parent.right; bottom: parent.bottom; rightMargin: 12; bottomMargin: 58 }
            maxHeight: win.height - 110
            player: player
            onAddSubtitles: {
                open = false
                subtitleDialog.open()
            }
        }
    }

    Toast {
        id: toast
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 72 }
    }

    ResizeEdges {
        anchors.fill: parent
        visible: win.visibility === Window.Windowed
    }

    HoverHandler {
        id: pointer
        onPointChanged: {
            // Items appearing under a resting pointer also report changes.
            if (Math.abs(point.position.x - chrome.last.x) + Math.abs(point.position.y - chrome.last.y) < 1)
                return
            chrome.last = point.position
            chrome.poke()
        }
        onHoveredChanged: if (!hovered && !chrome.held) chrome.shown = false
    }

    DropArea {
        id: drop
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: event => {
            if (!event.hasUrls)
                return
            const url = event.urls[0]
            if (win.mode === "video" && /\.(srt|ass|ssa|vtt|sub|sup)$/i.test(url.toString())) {
                player.addSubtitle(url)
                toast.show(qsTr("Subtitles added"))
            } else {
                win.open(url)
            }
        }
    }

    FileDialog {
        id: fileDialog
        title: qsTr("Open a video or image")
        onAccepted: win.open(selectedFile)
    }
    FileDialog {
        id: subtitleDialog
        title: qsTr("Add subtitles")
        nameFilters: [qsTr("Subtitles (*.srt *.ass *.ssa *.vtt *.sub *.sup)")]
        onAccepted: player.addSubtitle(selectedFile)
    }

    component Key: Shortcut { context: Qt.WindowShortcut; autoRepeat: false }
    component VideoKey: Key { enabled: win.mode === "video" }
    component ImageKey: Key { enabled: win.mode === "image" }

    Key { sequences: [StandardKey.Open]; onActivated: fileDialog.open() }
    Key { sequences: ["Q", StandardKey.Quit, StandardKey.Close]; onActivated: win.close() }
    Key { sequence: "F"; enabled: win.mode !== "empty"; onActivated: win.toggleFullscreen() }
    Key {
        sequence: "Escape"
        enabled: tracks.open || win.fullscreen
        onActivated: tracks.open ? tracks.open = false : win.showNormal()
    }

    VideoKey { sequence: "Space"; onActivated: player.togglePlay() }
    VideoKey { sequence: "Left"; autoRepeat: true; onActivated: { player.seekBy(-5); chrome.poke() } }
    VideoKey { sequence: "Right"; autoRepeat: true; onActivated: { player.seekBy(5); chrome.poke() } }
    VideoKey { sequence: ","; autoRepeat: true; onActivated: player.stepFrame(-1) }
    VideoKey { sequence: "."; autoRepeat: true; onActivated: player.stepFrame(1) }
    VideoKey { sequence: "Up"; autoRepeat: true; onActivated: win.nudgeVolume(5) }
    VideoKey { sequence: "Down"; autoRepeat: true; onActivated: win.nudgeVolume(-5) }
    VideoKey {
        sequence: "M"
        onActivated: {
            const mute = !player.muted
            player.muted = mute
            toast.show(mute ? qsTr("Muted") : qsTr("Sound on"))
        }
    }
    VideoKey { sequence: "L"; onActivated: win.toggleLoop() }
    VideoKey {
        sequence: "I"
        onActivated: {
            player.setLoopStart(player.position)
            toast.show(qsTr("Loop starts at %1").arg(Theme.time(player.loopStart, true)))
            chrome.poke()
        }
    }
    VideoKey {
        sequence: "O"
        onActivated: {
            player.setLoopEnd(player.position)
            toast.show(qsTr("Loop ends at %1").arg(Theme.time(player.loopEnd, true)))
            chrome.poke()
        }
    }
    VideoKey {
        sequence: "X"
        onActivated: {
            player.clearRange()
            toast.show(player.loop ? qsTr("Looping the whole video") : qsTr("Loop range cleared"))
            chrome.poke()
        }
    }

    ImageKey { sequences: ["+", "=", StandardKey.ZoomIn]; autoRepeat: true; onActivated: imageView.step(1) }
    ImageKey { sequences: ["-", StandardKey.ZoomOut]; autoRepeat: true; onActivated: imageView.step(-1) }
    ImageKey { sequence: "0"; onActivated: imageView.reset() }
    ImageKey { sequence: "1"; onActivated: imageView.actualSize() }
}
