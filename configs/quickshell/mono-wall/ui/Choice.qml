import QtQuick

// A row of chips where one is picked. options: [[value, label], ...]
Flow {
    id: root
    property var options: []
    property var value
    signal picked(var value)
    spacing: 6
    Repeater { model: root.options; Chip { required property var modelData; text: modelData[1]; on: root.value === modelData[0]; onClicked: root.picked(modelData[0]) } }
}
