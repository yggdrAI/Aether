//@ pragma UseQApplication
//@ pragma AppId aether-lock
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import qs.components // found by face/, which is loaded separately so that a fault in it cannot stop the lock
import qs.face

// The lock screen. This file is the part that matters for security, and it is kept small:
//   - Hyprland locks the session (ext-session-lock) and shows nothing but these surfaces. If this
//     program dies, the session stays locked and ~/.local/bin/aether-lock starts hyprlock.
//   - The keyboard is read here and the password goes to PAM (/etc/pam.d/hyprlock) and nowhere else.
//   - Only a success from PAM unlocks. Exit code 42 says so to the script.
// How it looks is in face/. If that cannot be loaded, a plain field takes its place.
ShellRoot {
    id: root
    settings.watchFiles: false // an edited file must not reload a locked screen

    QtObject {
        id: auth
        property string typed: ""
        property string state: "idle" // idle, checking, wrong, ok
        property string message: ""
        property bool shown: false     // password visible
        property bool caps: false
        property bool awake: false     // someone is there
        readonly property bool secure: lock.secure
        property string secret: ""
        property bool asked: false     // PAM waits for an answer, a second factor for example
        signal refused()
        function wake(): void { awake = true; rest.restart(); }
        function submit(): void {
            if (typed === "" || state === "checking" || state === "ok") return;
            secret = typed; typed = ""; shown = false; message = ""; state = "checking"; slow.restart();
            if (asked) { asked = false; const s = secret; secret = ""; pam.respond(s); }
            else if (!pam.active && !pam.start()) fail("Could not check the password. Try again.");
        }
        function fail(text: string): void {
            secret = ""; asked = false; slow.stop();
            if (state === "ok") return;
            state = "wrong"; message = text; refused(); wake();
        }
    }
    PamContext {
        id: pam
        config: "hyprlock"
        onPamMessage: {
            if (responseRequired) {
                if (auth.secret !== "") { const s = auth.secret; auth.secret = ""; respond(s); }
                else { auth.asked = true; auth.state = "idle"; auth.message = message; auth.wake(); slow.stop(); }
            } else if (message) auth.message = message; // "The account is locked…" for example
        }
        onCompleted: result => {
            slow.stop(); auth.secret = "";
            if (result === PamResult.Success) { auth.state = "ok"; auth.message = ""; leave.start(); }
            else auth.fail(auth.message || (result === PamResult.Failed || result === PamResult.MaxTries ? "Wrong password" : "Could not check the password. Try again."));
        }
        onError: error => auth.fail("Could not check the password. Try again.")
    }
    Timer { id: slow; interval: 30000; onTriggered: { pam.abort(); auth.fail("The check took too long. Try again."); } }
    Timer { id: rest; interval: 25000; onTriggered: { auth.typed = ""; auth.shown = false; if (auth.state !== "checking") { auth.awake = false; if (!auth.asked) { auth.state = "idle"; auth.message = ""; } } } }
    // Long enough to see that it worked
    Timer { id: leave; interval: 160; onTriggered: { note.setText("open\n"); lock.locked = false; gone.start(); } }
    Timer { id: gone; interval: 120; onTriggered: Qt.exit(42) }

    FileView { id: note; path: (Quickshell.env("AETHER_RUNTIME") || Quickshell.env("XDG_RUNTIME_DIR")) + "/aether-lock.state"; blockWrites: true; printErrors: false }
    Process {
        id: led
        command: ["sh", "-c", "cat /sys/class/leds/*::capslock/brightness"]
        stdout: StdioCollector { onStreamFinished: auth.caps = /[1-9]/.test(text) }
    }
    Timer { id: ledSoon; interval: 120; onTriggered: led.running = true }

    WlSessionLock {
        id: lock
        locked: true
        onSecureChanged: if (secure) { note.setText("secure\n"); ledSoon.start(); }
        WlSessionLockSurface {
            id: surface
            color: "#0b0b0d"
            Loader {
                id: face
                anchors.fill: parent
                Component.onCompleted: setSource("face/Face.qml", { auth: auth, screen: Qt.binding(() => surface.screen) })
            }
            Loader { anchors.fill: parent; active: face.status === Loader.Error; sourceComponent: plain }
            MouseArea { anchors.fill: parent; z: -1; hoverEnabled: true; property real fromX: -1; property real fromY
                onPositionChanged: e => { if (fromX < 0) { fromX = e.x; fromY = e.y; } else if (Math.abs(e.x - fromX) + Math.abs(e.y - fromY) > 6) { fromX = e.x; fromY = e.y; auth.wake(); } } // not just because it was there
                onClicked: { auth.wake(); keys.forceActiveFocus(); } }
            TextInput { // not seen; the face draws what is typed
                id: keys
                width: 1; height: 1; opacity: 0; focus: true
                echoMode: TextInput.Password; maximumLength: 512
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                readOnly: auth.state === "checking" || auth.state === "ok"
                Component.onCompleted: forceActiveFocus()
                onActiveFocusChanged: if (!activeFocus) Qt.callLater(() => forceActiveFocus())
                onTextEdited: { auth.typed = text; if (auth.state === "wrong") { auth.state = "idle"; auth.message = ""; } auth.wake(); }
                Connections { target: auth; function onTypedChanged() { if (keys.text !== auth.typed) keys.text = auth.typed; } }
                Keys.onPressed: e => {
                    auth.wake();
                    if (e.key === Qt.Key_CapsLock) ledSoon.restart();
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { auth.submit(); e.accepted = true; }
                    else if (e.key === Qt.Key_Escape || e.key === Qt.Key_U && e.modifiers & Qt.ControlModifier) { auth.typed = ""; e.accepted = true; }
                    else if ([Qt.Key_Left, Qt.Key_Right, Qt.Key_Home, Qt.Key_End, Qt.Key_Up, Qt.Key_Down].includes(e.key)) e.accepted = true;
                    else if (e.modifiers & Qt.ControlModifier && [Qt.Key_C, Qt.Key_X, Qt.Key_A].includes(e.key)) e.accepted = true;
                }
            }
        }
    }
    Component {
        id: plain
        Item {
            Column {
                anchors.centerIn: parent; spacing: 16
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: "#f4f4f5"; font.pixelSize: 20; text: "Locked" }
                Rectangle {
                    width: 320; height: 46; radius: 14; color: "#1c1c20"; border { width: 1; color: "#55555c" }
                    Text { anchors.centerIn: parent; color: "#f4f4f5"; font.pixelSize: 16; text: auth.typed ? "•".repeat(Math.min(28, auth.typed.length)) : auth.state === "checking" ? "Checking…" : "Password" }
                }
                Text { anchors.horizontalCenter: parent.horizontalCenter; color: "#ff7a80"; font.pixelSize: 14; text: auth.message || " " }
            }
        }
    }
}
