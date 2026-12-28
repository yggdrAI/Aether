import QtQuick
import qs.components
import qs.services
import qs.popup

// The things wanted most often, on one small sheet. The name under a button opens its page; everything else is in the Control Center.
Column {
    id: root
    spacing: 10
    Component.onCompleted: Brightness.refresh()
    component Key: Item {
        id: key
        property string icon
        property string title
        property bool on: false
        property string page // of the popup
        signal toggled()
        width: root.width / 5; height: 66
        opacity: enabled ? 1 : 0.4
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 42; height: 42; radius: 21
            color: key.on ? Qt.alpha(Tone.on, touch.containsMouse ? 0.27 : 0.2) : Theme.ink(touch.containsMouse ? 0.13 : 0.07)
            scale: touch.pressed ? 0.94 : 1
            activeFocusOnTab: key.enabled
            Accessible.role: Accessible.CheckBox; Accessible.name: key.title; Accessible.checked: key.on
            Keys.onSpacePressed: key.toggled()
            Keys.onReturnPressed: key.toggled()
            Behavior on color { ColorAnimation { duration: Theme.fast } }
            Behavior on scale { NumberAnimation { duration: Theme.fast } }
            Ring {}
            Lucide { anchors.centerIn: parent; size: 18; name: key.icon; soft: true; color: key.on ? Tone.on : Theme.textMuted }
            MouseArea { id: touch; anchors.fill: parent; hoverEnabled: true; onClicked: key.toggled() }
        }
        Label {
            y: 47; width: parent.width; height: 18; horizontalAlignment: Text.AlignHCenter; text: key.title; font.pixelSize: 10
            color: words.containsMouse && key.page ? Theme.text : Theme.textMuted
            MouseArea { id: words; anchors.fill: parent; hoverEnabled: true; onClicked: if (key.page) Ui.flyout = key.page; else key.toggled() }
        }
    }
    Row {
        Key { icon: Net.wired || Net.wifiOn ? "wifi" : "wifi-off"; title: "Wi-Fi"; enabled: Net.wifi !== null; on: Net.wifiOn; page: "wifi"; onToggled: Net.toggleWifi() }
        Key { icon: Net.btLine; title: "Bluetooth"; enabled: Net.adapter !== null; on: Net.btOn; page: "bluetooth"; onToggled: Net.adapter.enabled = !Net.adapter.enabled }
        Key { icon: Audio.micMuted ? "mic-off" : "mic"; title: "Mic"; enabled: Audio.source !== null; on: !Audio.micMuted; page: "mic"; onToggled: Audio.toggleMic() }
        Key { icon: "moon"; title: "Night"; on: NightLight.active; onToggled: NightLight.toggle() }
        Key { icon: Notifs.dnd ? "bell-off" : "bell"; title: "Quiet"; on: Notifs.dnd; onToggled: Notifs.toggleDnd() }
    }
    Rule {}
    Dial { title: Audio.sink?.description ?? "No output"; icon: Audio.line; words: Audio.muted ? "Muted" : ""; enabled: Audio.sink !== null; tint: Tone.on; value: Audio.volume; dim: Audio.muted; onMoved: v => Audio.setVolume(v); onPressed: Audio.toggleMute() }
    Dial { visible: Brightness.available; title: "Brightness"; icon: "sun"; value: Brightness.value; onMoved: v => Brightness.set(v) }
    Rule {}
    PowerModes {}
    Column {
        width: parent.width; spacing: 1
        Pick { icon: "volume-2"; title: "Sound and output"; onClicked: Ui.flyout = "audio" }
        Pick { icon: "bell"; title: "Notifications"; word: Notifs.dnd ? "Do Not Disturb " + Notifs.dndText.toLowerCase() : Notifs.unread ? Notifs.unread + " new" : ""; onClicked: Ui.openCenter("") }
        Pick { icon: "sliders-horizontal"; title: "Control Center"; onClicked: Ui.openControl("") }
    }
}
