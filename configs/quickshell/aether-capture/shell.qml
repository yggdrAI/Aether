//@ pragma AppId aether-capture
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components
import qs.core
import qs.ui

// Aether Capture: the window. Captures and recordings are the service's work, so closing this never ends a recording.
ShellRoot {
    IpcHandler {
        target: "aether-capture"
        function open(page: string, id: string): void { Nav.go(page || "overview", parseInt(id) || 0); }
        function close(): void { win.leave(); }
        function state(): string { return JSON.stringify({ page: Nav.page, id: Nav.id, on: S.on, note: S.note, question: S.question?.title ?? "", phase: S.phase }); }
    }
    FloatingWindow {
        id: win
        title: "Aether Capture"; color: "transparent"; implicitWidth: S.conf.compact ? 1000 : 1280; implicitHeight: S.conf.compact ? 660 : 820; minimumSize: Qt.size(720, 480)
        function leave(): void { if (Nav.guard && !Nav.guard(() => Qt.quit())) return; Qt.quit(); }
        onClosed: Qt.quit()
        property bool begun: false
        Connections { target: S; function onOnChanged() { if (!S.on || win.begun) return; win.begun = true; const p = Quickshell.env("CAPTURE_PAGE"); Nav.go(p && Nav.known(p) ? p : S.conf.landing ?? "overview", parseInt(Quickshell.env("CAPTURE_ID")) || 0); } }
        Rectangle {
            id: body; anchors.fill: parent; focus: true; readonly property real a: S.conf.glass ?? 0.9
            gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.043, 0.051, 0.062, body.a) } GradientStop { position: 1; color: Qt.rgba(0.016, 0.019, 0.024, Math.min(1, body.a + 0.04)) } }
            Shortcut { sequence: "Escape"; enabled: !S.question && Nav.page !== "editor"; onActivated: win.leave() }
            Shortcut { sequence: "Ctrl+Q"; onActivated: win.leave() }
            Shortcut { sequence: "F11"; onActivated: win.fullscreen = !win.fullscreen }
            Repeater { model: Nav.pages.length; Item { required property int index; Shortcut { sequence: "Ctrl+" + (index + 1); onActivated: Nav.go(Nav.pages[index][0]) } } }
            readonly property bool slim: width < 1060 || Nav.page === "editor" || Nav.page === "clip" || (S.conf.compact ?? false); readonly property real nw: slim ? 60 : 196
            Column { visible: !body.slim; x: 22; y: 20; T { text: "Aether"; color: O.dim; font.pixelSize: 12 } T { text: "Capture"; font { family: O.display; pixelSize: 20; weight: Font.DemiBold } } }
            L { visible: body.slim; x: 20; y: 26; name: "camera"; size: 20; color: O.acc }
            Rectangle { x: body.nw - 1; width: 1; height: parent.height; color: O.ink_(0.05) }
            Item { id: nav; x: 10; y: 88; width: body.nw - 20; height: Nav.pages.length * 38
                readonly property int at: Nav.pages.findIndex(p => p[0] === (Nav.page === "clip" ? "library" : Nav.page))
                Rectangle { width: parent.width; height: 36; radius: 12; color: O.ink_(0.09); y: nav.at * 38; Behavior on y { NumberAnimation { duration: O.ms(260); easing.type: Easing.OutQuint } } }
                Repeater { model: Nav.pages; Item { id: e; required property var modelData; required property int index; readonly property bool on: nav.at === index; y: index * 38; width: nav.width; height: 36
                    L { x: body.slim ? 11 : 12; height: 36; name: e.modelData[1]; size: 18; color: e.on ? O.acc : nm.containsMouse ? O.ink : O.dim } T { visible: !body.slim; x: 42; height: 36; text: e.modelData[2]; color: e.on || nm.containsMouse ? O.ink : O.dim }
                    Rectangle { visible: e.modelData[0] === "record" && (S.busy || !!S.st.replay); anchors { right: parent.right; rightMargin: body.slim ? 5 : 13 } y: body.slim ? 6 : 15; width: 7; height: 7; radius: 4; color: S.busy ? O.hot : O.warm }
                    MouseArea { id: nm; anchors.fill: parent; hoverEnabled: true; onClicked: Nav.go(e.modelData[0]) } Tip { host: e; shown: body.slim && nm.containsMouse; text: e.modelData[2]; keys: "Ctrl+" + (e.index + 1) } } } }
            Column { visible: !body.slim && S.on; x: 22; anchors { bottom: parent.bottom; bottomMargin: 20 } spacing: 3; M { text: "Free on this disk"; color: O.faint } N { text: O.bytes(S.room); color: O.dim } }
            Loader { id: page; x: body.nw; width: parent.width - x; height: parent.height; focus: true; active: S.on && Nav.page !== ""; transform: Translate { id: slide }
                source: !Nav.page ? "" : "pages/" + ({ overview: "Overview", aether-capture: "Capture", record: "Record", editor: "Editor", library: "Library", clip: "Clip", settings: "Settings" })[Nav.page] + ".qml"
                onLoaded: { item.forceActiveFocus(); if (!O.still) appear.restart(); } ParallelAnimation { id: appear; NumberAnimation { target: page; property: "opacity"; from: 0; to: 1; duration: O.ms(200); easing.type: Easing.OutCubic } NumberAnimation { target: slide; property: "y"; from: 8; to: 0; duration: O.ms(300); easing.type: Easing.OutQuint } } }
            Column { visible: !S.on; anchors.centerIn: parent; spacing: 12; L { anchors.horizontalCenter: parent.horizontalCenter; name: S.lost ? "triangle-alert" : "camera"; size: 34; color: O.faint } T { anchors.horizontalCenter: parent.horizontalCenter; text: S.lost ? "The aether-capture service does not answer" : "Starting"; color: O.dim } N { visible: S.lost; anchors.horizontalCenter: parent.horizontalCenter; text: "systemctl --user status aether-capture.socket" } }
            // What just happened
            Rectangle { z: 5500; anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: S.note ? 22 : 8 } opacity: S.note ? 1 : 0; visible: opacity > 0; width: Math.min(parent.width - 40, nt.implicitWidth + (S.bad ? 56 : 36)); height: 38; radius: 19; color: "#fa1a1e24"; border { width: 1; color: S.bad ? Qt.alpha(O.hot, 0.5) : O.ink_(0.12) } Behavior on opacity { NumberAnimation { duration: O.ms(160) } } Behavior on anchors.bottomMargin { NumberAnimation { duration: O.ms(220); easing.type: Easing.OutCubic } }
                L { visible: S.bad; x: 15; height: parent.height; name: "triangle-alert"; size: 16; color: O.hot } T { id: nt; property string kept: ""; Connections { target: S; function onNoteChanged() { if (S.note) nt.kept = S.note; } } x: S.bad ? 38 : 18; width: parent.width - x - 16; height: parent.height; text: kept } }
            Confirm {}
        }
    }
}
