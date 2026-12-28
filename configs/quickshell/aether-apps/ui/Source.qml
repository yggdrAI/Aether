import QtQuick
import qs.components
import qs.core

// Origin of a package. Community builds stand out from official ones.
Tag {
    property string origin
    text: Api.sources[origin] ?? origin
    strong: origin === "aur" || origin === "other"; tint: Theme.red
}
