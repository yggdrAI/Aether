import QtQuick

// Shows where the keyboard is
Rectangle {
    anchors { fill: parent; margins: -2 }
    radius: (parent?.radius ?? 8) + 2
    color: "transparent"; border { width: 2; color: Theme.accent }
    visible: parent?.activeFocus ?? false
}
