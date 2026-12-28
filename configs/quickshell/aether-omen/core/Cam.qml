pragma Singleton
import QtQuick
// Where the camera stood last, so that the next page starts from there and flies on
QtObject { property var pose: null; property bool met: false; property real clock: 0; property var eased: null; property real holo: 1; property real lift: 1.3 }
