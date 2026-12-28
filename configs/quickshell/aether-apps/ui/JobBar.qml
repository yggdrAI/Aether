import QtQuick
import qs.components
import qs.core

// The queue, at the bottom of the window. Opens to the live log.
Rectangle {
    id: root
    readonly property var job: Api.active ?? (Nav.jobOpen ? Api.jobs[0] ?? null : null)
    readonly property bool live: Api.active !== null
    property var last: null
    onJobChanged: if (job) last = job
    readonly property bool open: Nav.jobOpen && job !== null
    height: job ? open ? 330 : 58 : 0; visible: height > 1; radius: 18; clip: true
    color: Qt.rgba(Theme.glass.r, Theme.glass.g, Theme.glass.b, 1); border { width: 1; color: Theme.borderBright }
    Behavior on height { NumberAnimation { duration: Theme.slow; easing.type: Easing.OutQuint } }
    MouseArea { anchors.fill: parent; onClicked: Nav.jobOpen = !Nav.jobOpen }
    Item {
        width: parent.width; height: 58; visible: !!root.last
        Icon { x: 18; height: 58; size: 22; name: ({ done: "check_circle", failed: "error", cancelled: "cancel", queued: "schedule" })[root.last?.state] ?? "progress_activity"; color: root.last?.state === "failed" ? Theme.red : Theme.accent
            RotationAnimation on rotation { running: root.last?.state === "running"; loops: Animation.Infinite; from: 0; to: 360; duration: 1200; onRunningChanged: if (!running) parent.rotation = 0 } }
        Column {
            x: 54; y: 10; width: parent.width - 54 - buttons.width - 30
            Label { width: parent.width; text: root.last?.title ?? ""; font.weight: Font.DemiBold }
            Label { width: parent.width; color: root.last?.state === "failed" ? Theme.red : Theme.textMuted; font.pixelSize: 11; textFormat: Text.PlainText
                text: { const j = root.last; if (!j) return ""; if (j.state === "failed") return j.error; const waiting = Api.jobs.filter(x => x.state === "queued").length; return [j.phase, j.total ? `${j.done} of ${j.total}` : "", j.current, waiting && j.state === "running" ? `${waiting} waiting` : ""].filter(v => v).join("  ·  "); } }
        }
        Row {
            id: buttons
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 6
            Label { height: 28; visible: root.last?.state === "running"; text: Math.round((root.last?.progress ?? 0) * 100) + "%"; color: Theme.textMuted; rightPadding: 6 }
            Chip { visible: root.last?.canCancel ?? false; text: "Cancel"; onClicked: Api.act("job.cancel", { id: root.last.id }) }
            Chip { visible: !root.live; text: "Close"; onClicked: Nav.jobOpen = false }
            Chip { icon: root.open ? "keyboard_arrow_down" : "keyboard_arrow_up"; onClicked: Nav.jobOpen = !Nav.jobOpen }
        }
        Rectangle { x: 18; y: 54; width: parent.width - 36; height: 3; radius: 2; color: Theme.surface; visible: root.last?.state === "running"
            Rectangle { height: 3; radius: 2; color: Theme.accent; width: parent.width * (root.last?.progress ?? 0); Behavior on width { NumberAnimation { duration: Theme.ms(200) } } } }
    }
    Note { id: hint; x: 18; y: 62; width: parent.width - 36; visible: root.open && !!root.last?.hint; text: root.last?.hint ?? ""; color: Theme.text }
    Code { x: 18; y: hint.visible ? hint.y + hint.height + 8 : 66; width: parent.width - 36; height: parent.height - y - 16; visible: root.height > 120; follow: true; text: (root.last?.tail ?? []).join("\n") || "Nothing printed yet" }
}
