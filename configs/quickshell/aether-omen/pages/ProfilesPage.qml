import QtQuick
import qs.core
import qs.ui
Item {
    readonly property string tab: Nav.part || "profiles"
    Pick { options: [["profiles", "Profiles"], ["automation", "Automation"], ["adaptive", "Adaptive"], ["own", "Your own"]]; value: parent.tab; onPicked: v => Nav.part = v }
    Loader { y: 42; width: parent.width; height: parent.height - 42; source: (({ profiles: "ProfileCards", automation: "Automation", adaptive: "Adaptive", own: "OwnProfiles" })[parent.tab] ?? "ProfileCards") + ".qml" }
}
