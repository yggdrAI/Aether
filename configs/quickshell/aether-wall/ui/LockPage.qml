import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.components
import qs.engine
import qs.face

// Settings of the lock screen: ~/.config/aether-shell/lock.json
Page {
    id: root
    readonly property var c: Look.c
    readonly property var fonts: { const all = Qt.fontFamilies(); return ["Inter Display", "Inter", "Noto Sans", "Noto Serif", "Adwaita Sans", "Cantarell", "Fira Sans", "Open Sans", "Liberation Serif", "Hack", "JetBrains Mono", "Fira Code", "Noto Sans Mono", "Adwaita Mono"].filter(f => all.includes(f)); }
    component Head: Label { font { pixelSize: 14; weight: Font.DemiBold } }
    component Hint: Label { width: parent?.width ?? 0; wrapMode: Text.Wrap; color: Theme.textFaint; font.pixelSize: 11 }
    component Flip: Toggle { property string group; property string key; on: group ? root.c[group][key] : root.c[key]; onToggled: Look.put(group, key, !on) }
    component Half: Range { width: (parent.width - 20) / 2 }
    component Glassy: Half { property string key; readonly property var span: Theme.knobs[key]; from: span[0]; to: span[1]; step: span[1] > 3 ? 1 : 0.02; value: Theme.knob("lock", key); text: span[1] > 3 ? Math.round(value) + " px" : Math.round((value - from) / (to - from) * 100) + "%"; onMoved: v => Theme.set("lock", key, v) }

    // The real thing, small. Nothing can be typed into it.
    QtObject { id: stub; property string typed: "········"; property string state: "idle"; property string message: ""; property bool shown: false; property bool caps: false; property bool awake: true; property bool asked: false; property bool secure: true; signal refused(); function wake(): void {} function submit(): void {} }
    Item {
        width: parent.width; height: width * 9 / 16
        Rectangle { anchors.fill: parent; radius: 16; color: "#0b0b0d" }
        Item {
            anchors.fill: parent; clip: true
            Face { auth: stub; preview: true; width: 1920; height: 1080; scale: parent.width / 1920; transformOrigin: Item.TopLeft }
        }
        Rectangle { anchors.fill: parent; radius: 4; color: "transparent"; border { width: 1; color: Theme.border } }
        MouseArea { anchors.fill: parent; hoverEnabled: true; onWheel: e => e.accepted = false }
        Chip { anchors { right: parent.right; bottom: parent.bottom; margins: 12 } icon: "lock"; text: "Lock now"; onClicked: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/aether-lock"]) }
    }
    Card {
        Head { text: "Layout" }
        Choice { width: parent.width; options: [["centre", "Centred"], ["left", "Left"], ["split", "Split"], ["card", "Glass card"]]; value: root.c.layout; onPicked: v => Look.put("", "layout", v) }
        Line { title: "Password"; note: root.c.login.style === "invisible" ? "Nothing appears. Type it and press Enter: a wave for every key, a red one if it was wrong." : "Picture, name and a field to type in"; Choice { options: [["invisible", "Invisible"], ["field", "Field"]]; value: root.c.login.style; onPicked: v => Look.put("login", "style", v) } }
        Line { visible: root.c.login.style === "field"; title: "Show the password field only when needed"; note: "It appears with the first key or a move of the mouse. That key already counts."; Flip { group: "login"; key: "hide" } }
        Line { title: "Animations"; Flip { key: "motion" } }
    }
    Card {
        Head { text: "Wallpaper" }
        Line {
            title: "Picture"
            note: root.c.wall.source.type === "desktop" ? "The one on your desktop" : ({ wallpaper: "One wallpaper", collection: "Another one from this collection each time", slideshow: "Another one from this slideshow each time", schedule: "Follows the time of day" })[root.c.wall.source.type]
            Row {
                spacing: 6
                Chip { text: "Same as desktop"; on: root.c.wall.source.type === "desktop"; onClicked: Look.put("wall", "source", { type: "desktop" }) }
                Chip { icon: "wallpaper"; on: root.c.wall.source.type !== "desktop"; text: on ? Engine.describe(root.c.wall.source) : "Choose…"; onClicked: Nav.ask(s => Look.put("wall", "source", { type: s.type, id: s.id }), true) }
            }
        }
        Line { title: "Play live wallpapers"; note: "Without sound, and only once the screen is locked. On battery they stand still."; Flip { group: "wall"; key: "live" } }
        Line { title: "Slow movement"; note: "The picture drifts closer and back. Off on battery."; Flip { group: "wall"; key: "drift" } }
        Flow {
            width: parent.width; spacing: 20
            Half { label: "Blur"; value: root.c.wall.blur; onMoved: v => Look.put("wall", "blur", v) }
            Half { label: "Darken"; to: 0.8; value: root.c.wall.dim; onMoved: v => Look.put("wall", "dim", v) }
        }
    }
    Card {
        Head { text: "Clock" }
        Line { title: "12-hour clock"; Flip { group: "clock"; key: "h12" } }
        Line { title: "Seconds"; Flip { group: "clock"; key: "seconds" } }
        Line { title: "Day of the week"; Flip { group: "clock"; key: "day" } }
        Line { title: "Date"; Flip { group: "clock"; key: "date" } }
        Line { title: "Alignment"; Choice { options: [["auto", "Automatic"], ["left", "Left"], ["middle", "Middle"], ["right", "Right"]]; value: root.c.clock.align; onPicked: v => Look.put("clock", "align", v) } }
        Choice { width: parent.width; options: root.fonts.map(f => [f, f]); value: root.c.clock.font; onPicked: v => Look.put("clock", "font", v) }
        Flow {
            width: parent.width; spacing: 20
            Half { label: "Size"; from: 60; to: 280; step: 2; value: root.c.clock.size; text: Math.round(value) + " px"; onMoved: v => Look.put("clock", "size", v) }
            Half { label: "Weight"; from: 100; to: 900; step: 100; value: root.c.clock.weight; text: Math.round(value); onMoved: v => Look.put("clock", "weight", v) }
            Half { label: "Spacing"; from: -14; to: 24; step: 1; value: root.c.clock.spacing; text: Math.round(value) + " px"; onMoved: v => Look.put("clock", "spacing", v) }
            Half { label: "Move sideways"; from: -1; to: 1; value: root.c.clock.x; onMoved: v => Look.put("clock", "x", v) }
            Half { label: "Move up or down"; from: -1; to: 1; value: root.c.clock.y; onMoved: v => Look.put("clock", "y", v) }
        }
    }
    Card {
        Head { text: "Colours and glass" }
        Line { title: "Text"; note: "Automatic picks whichever can be read on the picture"; Choice { options: [["auto", "Automatic"], ["white", "White"], ["black", "Black"]]; value: root.c.colour.ink; onPicked: v => Look.put("colour", "ink", v) } }
        Line { title: "Own accent colour"; note: "Otherwise it follows the wallpaper"; Toggle { on: root.c.colour.hue >= 0; onToggled: Look.put("colour", "hue", on ? -1 : 0.6) } }
        Half { visible: root.c.colour.hue >= 0; label: "Accent"; to: 0.99; value: Math.max(0, root.c.colour.hue); text: Math.round(value * 360) + "°"; onMoved: v => Look.put("colour", "hue", v) }
        Flow {
            width: parent.width; spacing: 20
            Glassy { label: "Glass opacity"; key: "opacity" }
            Glassy { label: "Tint from behind"; key: "tint" }
            Glassy { label: "Border"; key: "border" }
            Glassy { label: "Corners"; key: "radius" }
        }
    }
    Card {
        Head { text: "You" }
        Line {
            title: "Picture"; note: root.c.login.avatar || "Your initial"
            Row { spacing: 6; Chip { icon: "add_photo_alternate"; text: "Choose…"; onClicked: pickFace.open() } Chip { visible: root.c.login.avatar !== ""; icon: "close"; onClicked: Look.put("login", "avatar", "") } }
        }
        Line { title: "Name"; note: "Only what is shown; your account stays as it is"; Field { width: 200; text: root.c.login.name; hint: Look.ready.user ?? ""; onDone: t => Look.put("login", "name", t.trim()) } }
        FileDialog { id: pickFace; title: "Choose a picture"; nameFilters: ["Pictures (*.png *.jpg *.jpeg *.webp)"]; onAccepted: Look.put("login", "avatar", Library.local(selectedFile.toString())) }
    }
    Card {
        Head { text: "Notifications" }
        Choice { width: parent.width; options: [["off", "None"], ["count", "Only how many"], ["apps", "Which apps"], ["full", "Everything"]]; value: root.c.notes.show; onPicked: v => Look.put("notes", "show", v) }
        Hint { text: ({ off: "The lock screen shows no notifications.", count: "Only the number of unread notifications.", apps: "The app's name and icon, never the text.", full: "Anyone who sees your screen can read titles and text." })[root.c.notes.show]; color: root.c.notes.show === "full" ? Theme.red : Theme.textFaint }
        Label { visible: apps.count > 0 && root.c.notes.show !== "off"; text: "Apps that may show"; color: Theme.textMuted; font.pixelSize: 12 }
        Flow {
            width: parent.width; spacing: 6; visible: root.c.notes.show !== "off"
            Repeater {
                id: apps
                model: [...new Set([...(Look.notes.apps ?? []), ...root.c.notes.blocked])].sort()
                Chip { required property string modelData; text: modelData; on: !root.c.notes.blocked.includes(modelData); onClicked: Look.put("notes", "blocked", on ? [...root.c.notes.blocked, modelData] : root.c.notes.blocked.filter(a => a !== modelData)) }
            }
            Field { width: 170; icon: "block"; hint: "Hide another app"; onDone: t => { if (t.trim()) Look.put("notes", "blocked", [...root.c.notes.blocked.filter(a => a !== t.trim()), t.trim()]); } }
        }
    }
    Card {
        Head { text: "Information" }
        Line { title: "Battery"; Flip { group: "info"; key: "battery" } }
        Line { title: "Wi-Fi"; Flip { group: "info"; key: "wifi" } }
        Line { title: "Weather"; note: "From open-meteo.com, which is sent the coordinates of the place below"; Flip { group: "info"; key: "weather" } }
        Line { visible: root.c.info.weather; title: "Place"; note: find.note || (root.c.weather.lat !== null ? "" : "Type a town and press Enter"); Field { width: 200; icon: "location_on"; hint: "Town"; text: root.c.weather.place; onDone: t => find.go(t.trim()) } }
        Line { visible: root.c.info.weather; title: "Fahrenheit"; Flip { group: "weather"; key: "fahrenheit" } }
        Process {
            id: find
            property string note
            function go(t: string): void { note = ""; if (!t) { Look.put("weather", "lat", null); Look.put("weather", "place", ""); return; } command = ["curl", "-sfG", "--max-time", "10", "--data-urlencode", "name=" + t, "--data-urlencode", "count=1", "https://geocoding-api.open-meteo.com/v1/search"]; running = true; }
            stdout: StdioCollector { onStreamFinished: { let r = null; try { r = JSON.parse(text).results?.[0]; } catch (e) {} if (!r) { find.note = "Not found"; return; } find.note = ""; Look.put("weather", "lat", r.latitude); Look.put("weather", "lon", r.longitude); Look.put("weather", "place", `${r.name}, ${r.country ?? ""}`); } }
        }
    }
    Chip { icon: "restart_alt"; text: "Everything back to normal"; onClicked: { Look.reset(); Theme.release("lock"); } }
}
