import QtQuick
import qs.components

// Result of one health check, opening to its details
Column {
    id: root
    property var c: ({})
    property bool open: c.state === "bad"
    signal fix()
    width: parent?.width ?? 0
    Row2 {
        x: -8; width: root.width + 16; clickable: (root.c.items?.length ?? 0) > 0; title: root.c.title ?? ""; note: root.c.text ?? ""; onClicked: root.open = !root.open
        symbol: ({ ok: "check_circle", bad: "error", warn: "warning", note: "info", off: "do_not_disturb_on" })[root.c.state] ?? "info"
        Chip { visible: !!root.c.fix; text: root.c.fixLabel ?? "Fix"; onClicked: root.fix() }
        Icon { height: 28; visible: (root.c.items?.length ?? 0) > 0; name: root.open ? "expand_less" : "expand_more"; color: Theme.textFaint }
    }
    Code { visible: root.open && (root.c.items?.length ?? 0) > 0; x: 40; width: root.width - 40; height: visible ? Math.min(190, 30 + 17 * root.c.items.length) : 0; text: (root.c.items ?? []).join("\n") }
}
