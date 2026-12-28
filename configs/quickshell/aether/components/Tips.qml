pragma Singleton
import QtQuick
import Quickshell

// The hovered item and its tooltip; each bar draws the tip in its own window.
Singleton {
    id: root
    property Item item: null
    property string text: ""
    property bool shown: false

    function show(target: Item, tip: string): void {
        if (!tip) return;
        item = target; text = tip;
        if (!shown) delay.restart();
    }
    function hide(target: Item): void {
        if (item !== target) return;
        delay.stop(); shown = false;
    }
    Timer { id: delay; interval: 420; onTriggered: root.shown = true }
}
