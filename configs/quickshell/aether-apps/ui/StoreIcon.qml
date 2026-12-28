import QtQuick
import Quickshell
import qs.components

// Icon of something not installed: from the catalogue's files, or your theme if it knows the name
Image {
    id: root
    property string icon
    property int size: 44
    width: size; height: size; sourceSize: Qt.size(size * 1.5, size * 1.5); asynchronous: true; fillMode: Image.PreserveAspectFit; smooth: true; mipmap: true
    source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon || "application-x-executable", "application-x-executable")
}
