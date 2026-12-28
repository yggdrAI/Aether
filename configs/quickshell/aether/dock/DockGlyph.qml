import QtQuick
import Quickshell

// Loaded once at 128px and scaled, so magnifying never re-renders the artwork
Image {
    property string icon
    width: 64; height: 64
    source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon || "application-x-executable", "application-x-executable")
    sourceSize: Qt.size(128, 128)
    fillMode: Image.PreserveAspectFit
    smooth: true; mipmap: true; asynchronous: true
}
