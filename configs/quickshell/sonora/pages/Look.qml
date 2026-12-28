import QtQuick
import qs.core
import qs.ui
Item {
    id: root
    property bool full: false
    Viz { anchors { fill: parent; topMargin: root.full ? 0 : 56 } kind: S.conf.viz ?? "bars" }
    Row { visible: !Nav.still; spacing: 34; Pick { y: 3; options: [["bars", "Spectrum"], ["wave", "Wave"], ["circle", "Circle"], ["minimal", "Minimal"], ["immersive", "Immersive"]]; value: S.conf.viz; onPicked: v => S.set("viz", v) } }
    Row { visible: !Nav.still; anchors { right: parent.right; rightMargin: 12 } spacing: 18; T { height: 36; text: "Listens to"; color: O.faint } Pick { y: 3; options: [["music", "Your files"], ["speakers", "The speakers"]]; value: S.conf.vizSource; onPicked: v => S.set("vizSource", v) } }
}
