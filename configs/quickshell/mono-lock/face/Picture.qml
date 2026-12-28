import QtQuick

// The wallpaper. Its still picture comes first; a moving one starts once the screen is locked.
Item {
    id: root
    property var item: null
    property bool live: false
    property bool hold: false
    readonly property bool ready: !item || still.status === Image.Ready || still.status === Image.Error || !item.still && (item.kind !== "shader" || drawn) // a generative one has no still picture
    readonly property bool moving: live && !hold && motion.item !== null && (motion.item.ready ?? false)
    readonly property var opt: item?.opt ?? ({})
    readonly property real nw: item?.w || Math.max(1, width)
    readonly property real nh: item?.h || Math.max(1, height)
    readonly property bool stretch: opt.fit === "stretch" || item?.kind === "shader"
    readonly property real ratio: (opt.fit === "fit" ? Math.min(width / nw, height / nh) : opt.fit === "center" ? 1 : Math.max(width / nw, height / nh)) * (opt.fit === "fill" ? 1 : opt.zoom ?? 1)
    readonly property bool drawn: motion.item?.ready ?? false
    clip: true
    Item {
        id: spot
        width: root.stretch ? root.width : root.nw * root.ratio; height: root.stretch ? root.height : root.nh * root.ratio
        x: (root.width - width) * (root.opt.fit === "fill" ? 0.5 : root.opt.x ?? 0.5); y: (root.height - height) * (root.opt.fit === "fill" ? 0.5 : root.opt.y ?? 0.5)
        Image {
            id: still
            anchors.fill: parent; asynchronous: true; autoTransform: true; fillMode: Image.Stretch
            sourceSize: width > 1 && width < root.nw ? Qt.size(Math.ceil(width), Math.ceil(height)) : undefined
            source: Look.url(root.item?.still ?? "")
        }
        Loader {
            id: motion
            anchors.fill: parent
            active: root.item !== null && (root.item.kind === "shader" || root.item.kind === "video" && root.live) // a generative one always draws at least one frame
            onActiveChanged: if (active) begin()
            Component.onCompleted: if (active) begin()
            function begin(): void { if (root.item.kind === "video") { if (root.item.file) setSource("Film.qml", { file: root.item.file, speed: root.opt.speed ?? 1, hold: Qt.binding(() => root.hold) }); } else setSource("Shade.qml", { file: root.item.qsb, speed: root.opt.speed ?? 1, hold: Qt.binding(() => root.hold || !root.live) }); }
            opacity: item?.ready ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 500 } }
        }
    }
}
