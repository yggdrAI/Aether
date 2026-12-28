import QtQuick
Flickable {
    id: root
    default property alias content: col.data
    property alias spacing: col.spacing
    // Width of one of n panels side by side; fewer fit into a narrow window
    function part(n: int): real { const w = width - 10, c = w > 940 ? n : w > 600 ? Math.min(n, 2) : 1; return Math.floor((w - 14 * (c - 1)) / c); }
    contentHeight: col.height + 24; boundsBehavior: Flickable.StopAtBounds; clip: true
    Column { id: col; width: root.width - 10; spacing: 14 }
    Bar { parent: root; of: root }
}
