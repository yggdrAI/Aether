import QtQuick
import qs.components
import qs.core
import qs.ui
// A command at work, its output and how it ended
Item {
    id: root
    readonly property var j: N.job ?? ({})
    readonly property bool live: j.state === "running"
    implicitHeight: Math.min(600, 118 + Math.max(60, out.contentHeight + 24) + 62)
    function grab(): void { catcher.forceActiveFocus(); }
    Component.onCompleted: grab()
    Item { id: catcher; Keys.forwardTo: [N.hub] }
    Icon { id: mark; x: 26; y: 22; height: 28; name: root.live ? "progress_activity" : root.j.state === "done" ? "check_circle" : root.j.state === "stopped" ? "stop_circle" : "error"; size: 25; color: root.live ? C.ink : root.j.state === "done" ? C.good : root.j.state === "stopped" ? C.dim : C.hot; RotationAnimator on rotation { running: root.live && N.up; from: 0; to: 360; duration: 1100; loops: Animation.Infinite; onRunningChanged: if (!running) mark.rotation = 0 } }
    T { x: 64; y: 16; width: parent.width - 90; height: 24; text: (root.j.command ?? "").replace(/\n/g, "; "); font { family: C.aether; pixelSize: 16 } }
    T { x: 64; y: 40; width: parent.width - 90; height: 20; color: C.dim; font.pixelSize: 12; text: { const s = Math.max(0, (root.live ? N.clock : root.j.end ?? 0) - (root.j.begin ?? 0)), t = s < 10 ? s.toFixed(1) + " s" : s < 90 ? Math.round(s) + " s" : Math.round(s / 60) + " min"; return (root.live ? (root.j.terminal ? "Running in a terminal" : "Running, " + t) : root.j.state === "stopped" ? "Stopped after " + t : (root.j.state === "done" ? "Finished" : "Failed") + ", exit status " + (root.j.code ?? "unknown") + ", " + t) + ", in " + (root.j.cwd ?? "~"); } }
    Rectangle { x: 18; y: 76; width: parent.width - 36; height: parent.height - 76 - 74; radius: 8; color: Qt.rgba(0, 0, 0, 0.36); border { width: 1; color: C.ink_(0.08) }
        Scroll { id: out; anchors { fill: parent; margins: 12 } contentHeight: tx.height; property bool stick: true; onMovementEnded: stick = contentY >= contentHeight - height - 20; onContentHeightChanged: if (stick) contentY = Math.max(0, contentHeight - height); onHeightChanged: if (stick) contentY = Math.max(0, contentHeight - height)
            TextEdit { id: tx; width: out.width - 8; text: N.out || (root.live ? "" : root.j.terminal ? "The output is in the terminal." : "It printed nothing."); textFormat: TextEdit.PlainText; readOnly: true; selectByMouse: true; activeFocusOnPress: false; wrapMode: TextEdit.WrapAnywhere; color: N.out ? C.ink : C.faint; selectionColor: C.ink_(0.28); selectedTextColor: C.ink; font { family: C.aether; pixelSize: 14 } } } }
    Item { anchors.bottom: parent.bottom; width: parent.width; height: 62
        T { x: 26; width: 240; height: 62; text: N.note; color: N.noteBad ? C.hot : C.ink }
        Row { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } spacing: 9
            Btn { visible: root.live && !root.j.terminal; danger: true; icon: "stop"; text: "Stop"; onClicked: N.ask("job.stop", { id: root.j.id }) }
            Btn { visible: !root.live && root.j.state === "failed"; icon: "auto_awesome"; text: "Explain the error"; onClicked: N.goAi("This command failed. Why, and how do I fix it?", ["job:" + root.j.id]) }
            Btn { visible: !root.live; icon: "refresh"; text: "Again"; onClicked: { const c = root.j.command; N.job = null; N.prepare(c, "you"); } }
            Btn { visible: N.out !== ""; icon: "content_copy"; text: "Copy"; onClicked: { N.ask("copy", { text: N.out }); N.say("Output copied", false); } }
            Btn { text: root.live ? "Hide" : "Back"; key: "Esc"; onClicked: { N.job = null; N.focusField(); } } } }
}
