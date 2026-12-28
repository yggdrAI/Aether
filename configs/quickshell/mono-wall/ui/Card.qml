import QtQuick
import qs.components

// Panel that holds one slideshow, schedule or group of settings
Rectangle {
    id: root
    default property alias content: col.data
    property alias spacing: col.spacing
    width: parent?.width ?? 0
    implicitHeight: col.implicitHeight + 32; radius: 16
    color: Theme.surface; border { width: 1; color: Theme.border }
    Column { id: col; x: 16; y: 16; width: parent.width - 32; spacing: 12 }
}
