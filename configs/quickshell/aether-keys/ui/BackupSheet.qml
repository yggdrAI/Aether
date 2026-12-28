import QtQuick
import qs.components
import qs.core

// What differs between a backup and now, and which of it to put back
Sheet {
    id: root
    readonly property var b: Nav.backup
    property var picks: ({})
    readonly property var chosen: Object.keys(picks).filter(k => picks[k])
    open: !!b; wide: 660; high: Math.min(620, 200 + 42 * (b?.rows.length ?? 0))
    onDismissed: Nav.backup = null
    onBChanged: picks = ({})
    Label { height: 28; text: "Backup of " + Api.when(root.b?.t ?? 0); font { family: "Inter Display"; pixelSize: 18; weight: Font.DemiBold } }
    Note { y: 30; text: root.b?.rows.length ? `${root.b.rows.length} of ${root.b.count} files are different now. Choose which ones to put back as they were.` : "Everything is the same as in this backup." }
    ListView { id: view; anchors { fill: parent; topMargin: 66; bottomMargin: 80 } clip: true; model: root.b?.rows ?? []
        delegate: Row2 { id: r; required property var modelData; height: 40; readonly property bool on: !!root.picks[modelData.file]; symbol: on ? "check_box" : "check_box_outline_blank"; title: "~/" + modelData.file; aether: true; onClicked: root.picks = Object.assign({}, root.picks, { [modelData.file]: !on }); Tag { anchors.verticalCenter: parent.verticalCenter; text: r.modelData.state } }
        Scroll { view: view } }
    Note { anchors { bottom: parent.bottom; bottomMargin: 40 } color: Theme.textFaint; visible: root.chosen.length > 0; text: "How things are now is backed up first. Hyprland test-reads the result before it is kept." }
    Row { anchors { bottom: parent.bottom; right: parent.right } spacing: 6; Chip { implicitHeight: 32; text: "Close"; onClicked: Nav.backup = null } Chip { implicitHeight: 32; on: true; enabled: root.chosen.length > 0 && !Nav.busy; icon: "settings_backup_restore"; text: root.chosen.length ? `Replace ${root.chosen.length} ${root.chosen.length === 1 ? "file" : "files"}` : "Replace"; onClicked: Store.change("backup.restore", { id: root.b.id, files: root.chosen }, () => Nav.backup = null) } }
}
