pragma Singleton
import QtQuick

// The few colours of the status bar and its popups, on dark and on light ground. Everything else there is a shade of grey.
QtObject {
    function ice(light: bool): color { return light ? "#0b6c85" : "#8edcec"; }     // active
    function amber(light: bool): color { return light ? "#935a05" : "#e3b46c"; }   // warning
    function red(light: bool): color { return light ? "#b3353c" : "#ee7b80"; }     // critical
    readonly property color on: ice(Theme.light)
    readonly property color warn: amber(Theme.light)
    readonly property color bad: red(Theme.light)
}
