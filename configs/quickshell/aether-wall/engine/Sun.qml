pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Sunrise and sunset, worked out offline. Without coordinates in Settings it uses
// the city of the system time zone, which is usually within a few minutes.
Singleton {
    id: root
    property var guess: null
    readonly property real lat: Config.c.location.lat ?? guess?.[0] ?? 0
    readonly property real lon: Config.c.location.lon ?? guess?.[1] ?? 0

    // Minutes after local midnight; polar days and nights fall back to 6:00 and 18:00
    function minutes(date: var, rise: bool): int {
        const rad = Math.PI / 180, day = Math.floor((Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - Date.UTC(date.getFullYear(), 0, 0)) / 864e5);
        const g = 2 * Math.PI / 365 * (day - 1 + 0.5);
        const eq = 229.18 * (0.000075 + 0.001868 * Math.cos(g) - 0.032077 * Math.sin(g) - 0.014615 * Math.cos(2 * g) - 0.040849 * Math.sin(2 * g));
        const dec = 0.006918 - 0.399912 * Math.cos(g) + 0.070257 * Math.sin(g) - 0.006758 * Math.cos(2 * g) + 0.000907 * Math.sin(2 * g) - 0.002697 * Math.cos(3 * g) + 0.00148 * Math.sin(3 * g);
        const cosH = Math.cos(90.833 * rad) / (Math.cos(lat * rad) * Math.cos(dec)) - Math.tan(lat * rad) * Math.tan(dec);
        if (Math.abs(cosH) > 1) return rise ? 360 : 1080;
        const ha = Math.acos(cosH) / rad, utc = 720 - 4 * (lon + (rise ? ha : -ha)) - eq;
        return Math.round(((utc - date.getTimezoneOffset()) % 1440 + 1440) % 1440);
    }
    // "07:30", "sunrise", "sunset-45"
    function parse(at: string, date: var): int {
        const s = at.match(/^(sunrise|sunset)\s*([+-]\s*\d+)?$/);
        if (s) return ((minutes(date, s[1] === "sunrise") + Number((s[2] ?? "0").replace(/\s/g, ""))) % 1440 + 1440) % 1440;
        const m = at.match(/^(\d{1,2}):(\d{2})$/);
        return m && m[1] < 24 && m[2] < 60 ? m[1] * 60 + Number(m[2]) : -1;
    }
    function clock(min: int): string { return `${String(Math.floor(min / 60)).padStart(2, "0")}:${String(min % 60).padStart(2, "0")}`; }

    Process {
        running: true
        command: ["sh", "-c", "z=$(readlink /etc/localtime | sed 's|.*/zoneinfo/||'); awk -F'\\t' -v z=\"$z\" '$3==z{print $2}' /usr/share/zoneinfo/zone1970.tab /usr/share/zoneinfo/zone.tab 2>/dev/null | head -n1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = text.trim().match(/^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$/);
                if (m) root.guess = [(m[1] === "-" ? -1 : 1) * (Number(m[2]) + m[3] / 60), (m[5] === "-" ? -1 : 1) * (Number(m[6]) + m[7] / 60)];
            }
        }
    }
}
