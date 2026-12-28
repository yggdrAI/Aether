import QtQuick
import Quickshell
import Quickshell.Widgets

// The app's own icon, in full colour
IconImage {
    property string icon
    property bool lit: false
    source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon || "application-x-executable", "application-x-executable")
    asynchronous: true
}
