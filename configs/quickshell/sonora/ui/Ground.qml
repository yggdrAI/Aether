import QtQuick
import QtQuick.Effects
import qs.core
import qs.components
// What lies behind everything: near black, lit by the cover.
// Spotify wants its covers left as they are, so there only their colours are used, not the picture.
Item {
    id: root
    property real dense: 1
    property bool deep: false
    Rectangle { anchors.fill: parent; color: Qt.rgba(0.026, 0.027, 0.032, root.dense) }
    Rectangle { anchors.fill: parent; opacity: 0.5; gradient: Gradient { orientation: Gradient.Horizontal; GradientStop { position: 0; color: Qt.alpha(O.a, 0.62) } GradientStop { position: 0.55; color: Qt.alpha(O.b, 0.3) } GradientStop { position: 1; color: Qt.alpha(O.b, 0.08) } } }
    Item { id: pic; anchors.fill: parent; visible: false; layer.enabled: true; layer.textureSize: Qt.size(128, 72); Art { anchors.fill: parent; radius: 0; crop: true; color: "transparent"; sign: ""; source: S.spot ? "" : S.small(S.cover) } }
    MultiEffect { anchors.fill: parent; source: pic; blurEnabled: true; blurMax: 64; blur: 1; saturation: 0.15; brightness: -0.1; opacity: S.spot || !S.cover ? 0 : root.deep ? 0.55 : 0.34; Behavior on opacity { NumberAnimation { duration: Theme.ms(700) } } }
    Rectangle { anchors.fill: parent; gradient: Gradient { GradientStop { position: 0; color: Qt.rgba(0.02, 0.02, 0.025, 0.25) } GradientStop { position: 0.55; color: Qt.rgba(0.02, 0.02, 0.025, 0.5) } GradientStop { position: 1; color: Qt.rgba(0.02, 0.02, 0.025, 0.9) } } }
}
