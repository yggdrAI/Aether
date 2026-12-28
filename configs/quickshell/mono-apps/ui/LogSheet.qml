import QtQuick
import qs.components
import qs.core

Sheet {
    id: root
    property string text: ""
    open: Nav.logOf !== ""; wide: 980; high: 760
    onDismissed: Nav.logOf = ""
    onOpenChanged: if (open) { text = "Reading…"; Api.call("job.log", { id: Nav.logOf }, r => text = r.trim(), e => text = e); }
    Label { height: 28; text: "Operation log"; font { family: "Inter Display"; pixelSize: 19; weight: Font.DemiBold } }
    Chip { anchors.right: parent.right; icon: "close"; onClicked: root.dismissed() }
    Code { anchors { fill: parent; topMargin: 42 } text: root.text }
}
