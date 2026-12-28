import QtQuick
import qs.core
// A quiet light behind everything, from above
Rectangle { visible: D.conf.grid ?? true; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.62, 0.72, 0.9, 0.05) } GradientStop { position: 0.5; color: "transparent" } } }
