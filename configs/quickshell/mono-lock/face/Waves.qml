import QtQuick

// What answers instead of a password field. It knows how many characters there are, not which.
QtObject {
    id: root
    required property var auth
    property bool on: false
    property bool demo: false // the settings page
    property real now: 0
    property real last: -10
    property int slot: 0
    property int had: 0
    property var rings: [none, none, none, none, none, none]
    readonly property vector4d none: Qt.vector4d(-10, 0, 0, 0)
    readonly property bool checking: on && auth.state === "checking"
    readonly property bool busy: on && (now - last < 1.7 || breath > 0.001 || checking)
    property real breath: 0
    signal key()
    signal wrong()
    function send(kind: int, strength: real): void {
        if (!on) return;
        const n = rings.slice(); n[slot] = Qt.vector4d(now, strength, kind, 0); rings = n; slot = (slot + 1) % 6; last = now;
    }
    function shorter(): void { if (auth.state === "idle") send(1, 0.8); } // not when it was sent off
    property FrameAnimation tick: FrameAnimation {
        running: root.busy
        onTriggered: {
            const s = Math.min(0.05, frameTime); root.now += s;
            root.breath = root.checking ? Math.min(1, root.breath + s * 2.5) : Math.max(0, root.breath - s * 4);
        }
    }
    property Connections link: Connections {
        target: root.auth; ignoreUnknownSignals: true
        function onTypedChanged() {
            const n = root.auth.typed.length;
            if (n > root.had) { root.send(0, 1); root.key(); } else if (n < root.had) Qt.callLater(root.shorter);
            root.had = n;
        }
        function onRefused() { root.send(2, 1.3); root.wrong(); }
        function onStateChanged() { if (root.auth.state === "ok") root.send(3, 2); }
    }
    property Timer show: Timer { interval: 900; repeat: true; running: root.demo && root.on; onTriggered: { root.send(0, 1); root.key(); } }
}
