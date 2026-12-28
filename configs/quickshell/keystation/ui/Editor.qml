import QtQuick
import QtQuick.Dialogs
import qs.components
import qs.core

// Creates a shortcut, or changes one
Sheet {
    id: root
    readonly property var job: Nav.edit
    readonly property string mode: job?.mode ?? ""
    readonly property var item: job?.item ?? null
    readonly property bool isApp: item?.src === "app"
    property var keys: []            // one press, or several for apps that know sequences
    property var looked: null        // what the backend says about them
    property bool replace: false
    property bool share: false
    property bool again: false       // next press is added to the sequence
    property string type: ""
    property var params: ({})
    property var told: null          // check of the action
    property var opts: ({})
    property string cat: ""
    property bool more: false
    property string trouble: ""
    property bool force: false
    readonly property var kind: Store.catalog.kinds.find(k => k.id === type) ?? null
    readonly property bool sequence: isApp && ["kitty", "code"].includes(item.app)
    readonly property bool contextual: isApp && ["code", "alacritty"].includes(item.app)
    readonly property bool action: mode === "new" || mode === "edit" && !isApp && (item?.state === "custom" && !!kind || more)
    readonly property bool moved: keys.length > 0 && !(mode === "edit" && item?.on && JSON.stringify(keys) === JSON.stringify(item.keys[0]))
    readonly property bool clash: moved && (looked?.clash?.length ?? 0) > 0
    readonly property bool good: {
        if (!job || mode === "copy" && !keys.length || mode === "new" && !keys.length) return false;
        if (moved && (!looked || looked.errors.length)) return false;
        if (clash && !replace && !share) return false;
        if (action && type && (told?.errors?.length ?? 0) && !force) return false;
        return mode !== "new" || type !== "";
    }
    open: !!job; wide: 820; high: 720
    function close(): void { cap.stop(); Nav.edit = null; }
    onDismissed: close()
    onJobChanged: {
        looked = null; replace = false; share = false; again = false; told = null; more = false; trouble = ""; force = false;
        if (!job) return;
        keys = job.keys ?? (mode === "edit" && item.keys.length ? [...item.keys[0]] : []);
        type = job.type ?? (item?.state === "custom" ? item.do?.type ?? "" : ""); params = job.params ?? (item?.state === "custom" ? item.do?.params ?? {} : {});
        opts = item?.opts ?? {}; cat = mode === "new" ? "" : item?.cat ?? "";
        nameField.input.text = mode === "new" ? "" : item?.name ?? ""; descField.input.text = item?.src === "app" ? "" : item?.desc ?? "";
        flick.contentY = 0;
        if (keys.length && mode === "new") check(); else if (mode !== "edit" || true) Qt.callLater(() => { if (mode !== "new" || !keys.length) cap.start(); });
        inspect();
    }
    function press(combo: string): void { keys = again && keys.length ? [keys[0], combo] : [combo]; again = false; replace = false; share = false; trouble = ""; check(); }
    function check(): void { looked = null; const k = keys[0]; if (k) Api.call("look", { keys: k, id: mode === "edit" ? item.id : null }, r => { if (k === keys[0]) looked = r; }); }
    function set(key: string, value: var): void { params = Object.assign({}, params, { [key]: value }); force = false; wait.restart(); }
    function choose(t: string): void { type = type === t && mode === "new" ? "" : t; params = {}; opts = Object.assign({}, opts, { repeating: false }); inspect(); }
    function inspect(): void { if (!type || type === "copy") { told = null; return; } const t = type; Api.call("inspect", { type, params }, r => { if (t === type) told = r; }); }
    Timer { id: wait; interval: 160; onTriggered: root.inspect() }
    function save(): void {
        const hit = replace ? looked.clash.map(c => c.id) : [], name = nameField.current.trim(), desc = descField.current.trim();
        const fail = (e, info) => { trouble = e; if (info?.canForce) force = true; if (info?.clash) check(); };
        if (mode === "new") return Store.change("create", { keys: keys[0], do: { type, params }, name, desc, cat: cat || null, opts, replace: hit, force }, r => { close(); Nav.open(r.id); }, fail);
        if (mode === "copy") return Store.change("duplicate", { id: item.id, keys: keys[0], replace: hit }, r => { close(); Nav.open(r.id); }, fail);
        const q = { id: item.id };
        if (moved) { q.keys = isApp ? keys : keys[0]; q.replace = hit; q.share = share; }
        if (!isApp) {
            if (name !== item.name) q.name = name;
            if (desc !== item.desc) q.desc = desc;
            if (cat && cat !== item.cat) q.cat = cat;
            const clean = o => Object.keys(o).filter(k => o[k]).sort().join();
            if (clean(opts) !== clean(item.opts)) q.opts = opts;
            if (action && type && type !== "copy" && JSON.stringify([type, params]) !== JSON.stringify([item.do?.type, item.do?.params])) q.do = { type, params };
        }
        if (Object.keys(q).length === 1) return close();
        Store.change("change", q, r => { close(); }, fail);
    }
    Label { height: 28; text: root.mode === "new" ? "New shortcut" : root.mode === "copy" ? "More keys for: " + (root.item?.name ?? "") : root.item?.name ?? ""; width: parent.width - 40; textFormat: Text.PlainText; font { family: "Inter Display"; pixelSize: 18; weight: Font.DemiBold } }
    Chip { anchors.right: parent.right; icon: "close"; onClicked: root.close() }
    Flickable {
        id: flick
        anchors { fill: parent; topMargin: 42; bottomMargin: 46 } contentHeight: col.implicitHeight; clip: true; boundsBehavior: Flickable.StopAtBounds
        Column {
            id: col
            width: parent.width - 10; spacing: 14
            Capture { id: cap; width: parent.width; shown: root.keys.length ? [root.keys.map((k, i) => i === 0 && root.looked?.ok ? root.looked.caps : root.item && JSON.stringify(root.keys) === JSON.stringify(root.item.keys[0]) ? root.item.caps[0][i] : k.split("+").filter(x => x).map(x => x.length === 1 ? x.toUpperCase() : x[0].toUpperCase() + x.slice(1)))] : []; onGot: c => root.press(c) }
            Flow { width: parent.width; spacing: 6
                Chip { icon: "keyboard"; text: cap.listening ? "Listening" : "Press other keys"; on: cap.listening; onClicked: { if (cap.listening) cap.stop(); else cap.start(); } }
                Chip { visible: root.sequence && root.keys.length === 1; icon: "add"; text: "Then a second press"; on: root.again; onClicked: { root.again = true; cap.start(); } }
                Label { visible: cap.listening; height: 28; text: cap.blocked ? "Desktop shortcuts are paused while this listens" : "Waiting for Hyprland to pause its shortcuts"; color: Theme.textFaint; font.pixelSize: 11 } }
            Repeater { model: root.moved ? root.looked?.errors ?? [] : []; Rectangle { id: er; required property string modelData; width: col.width; height: 38; radius: 10; color: Qt.alpha(Theme.red, 0.13); border { width: 1; color: Qt.alpha(Theme.red, 0.5) } Icon { x: 12; height: 38; name: "block"; size: 17; color: Theme.red } Label { x: 38; width: parent.width - 48; height: 38; text: er.modelData; textFormat: Text.PlainText } } }
            Rectangle {
                visible: root.clash && !(root.looked?.errors.length); width: parent.width; height: cl.implicitHeight + 24; radius: 12; color: Qt.alpha(Theme.red, 0.1); border { width: 1; color: Qt.alpha(Theme.red, 0.5) }
                Column { id: cl; x: 14; y: 12; width: parent.width - 28; spacing: 8
                    Label { text: (root.looked?.say ?? "") + " is already in use"; font.weight: Font.DemiBold }
                    Repeater { model: root.looked?.clash ?? []; Label { required property var modelData; width: cl.width; textFormat: Text.PlainText; color: Theme.textMuted; font.pixelSize: 12; text: `${modelData.name}  ·  ${modelData.appName}` + (modelData.file ? `  ·  ${modelData.file.split("/").pop()}, line ${modelData.line}` : modelData.state === "custom" ? "  ·  your own shortcut" : "") } }
                    Flow { width: parent.width; spacing: 6
                        Chip { icon: root.replace ? "check" : ""; on: root.replace; text: (root.looked?.clash.length ?? 0) > 1 ? "Turn those off and use the keys here" : "Turn that off and use the keys here"; onClicked: { root.replace = !root.replace; root.share = false; } }
                        Chip { visible: root.contextual; icon: root.share ? "check" : ""; on: root.share; text: "Keep both"; onClicked: { root.share = !root.share; root.replace = false; } }
                        Chip { text: "Press other keys"; onClicked: cap.start() } }
                    Note { visible: root.contextual; text: "Many of these only apply in one part of the app, so both can work side by side." } }
            }
            Repeater { model: root.moved ? root.looked?.warnings ?? [] : []; Row { id: wa; required property string modelData; spacing: 8; Icon { name: "info"; size: 17; color: Theme.textMuted } Note { width: col.width - 30; text: wa.modelData } } }
            Label { visible: root.moved && !!root.looked && !root.clash && !root.looked.errors.length; text: (root.looked?.say ?? "") + " is free"; color: Theme.textMuted; font.pixelSize: 12 }

            Rectangle { visible: root.mode !== "copy" && !root.isApp; width: parent.width; height: 1; color: Theme.border }
            Row { visible: root.mode === "edit" && !root.isApp && !root.action; spacing: 6; Chip { icon: "swap_horiz"; text: "Let it do something else"; onClicked: root.more = true } Label { height: 28; width: col.width - 200; text: root.item?.code ?? ""; font { family: "monospace"; pixelSize: 11 } color: Theme.textFaint } }
            Column {
                visible: root.action; width: parent.width; spacing: 10
                Head { text: "What it does" }
                Repeater {
                    model: [...new Set(Store.catalog.kinds.map(k => k.group))]
                    Item { id: grp; required property string modelData; width: col.width; height: fl.height
                        Label { width: 120; height: 28; text: grp.modelData; color: Theme.textFaint; font.pixelSize: 12 }
                        Flow { id: fl; x: 124; width: parent.width - x; spacing: 6; Repeater { model: Store.catalog.kinds.filter(k => k.group === grp.modelData); Chip { required property var modelData; icon: modelData.icon; text: modelData.label; on: root.type === modelData.id; onClicked: root.choose(modelData.id) } } } }
                }
            }
            Card {
                visible: root.action && !!root.kind; spacing: 12
                Repeater {
                    model: root.action && root.kind ? root.kind.params : []
                    Column {
                        id: par
                        required property var modelData
                        readonly property var value: root.params[modelData.key] ?? modelData.default
                        width: parent.width; spacing: 6
                        Loader {
                            width: parent.width
                            sourceComponent: ({ pick: pick, "switch": flip, number: num, text: txt, file: fil, app: apk })[par.modelData.type]
                            Component { id: pick; Column { spacing: 6; Label { text: par.modelData.label; color: Theme.textMuted; font.pixelSize: 12 } Choice { width: parent.width; options: par.modelData.options; value: par.value; onPicked: v => root.set(par.modelData.key, v) } } }
                            Component { id: flip; Line { title: par.modelData.label; Toggle { on: !!par.value; onToggled: root.set(par.modelData.key, !on) } } }
                            Component { id: num; Line { title: par.modelData.label; Field { width: 90; text: par.value; onDone: t => root.set(par.modelData.key, parseInt(t) || par.modelData.default) } } }
                            Component { id: txt; Column { spacing: 6; Label { text: par.modelData.label; color: Theme.textMuted; font.pixelSize: 12 } Field { width: parent.width; hint: par.modelData.hint; input.font.family: "monospace"; Component.onCompleted: input.text = par.value; onCurrentChanged: if (current !== par.value) root.set(par.modelData.key, current) } } }
                            Component { id: fil; Column { spacing: 6; Label { text: par.modelData.label; color: Theme.textMuted; font.pixelSize: 12 } Row { spacing: 6; Field { width: col.width - 140; text: par.value; hint: "/home/…"; onDone: t => root.set(par.modelData.key, t) } Chip { implicitHeight: 32; icon: "folder_open"; text: "Browse"; onClicked: file.open() } } FileDialog { id: file; title: "Choose a script"; onAccepted: root.set(par.modelData.key, decodeURIComponent(selectedFile.toString().replace("file://", ""))) } } }
                            Component { id: apk; Picker { value: par.value; onPicked: id => root.set(par.modelData.key, id) } }
                        }
                    }
                }
                Rectangle {
                    visible: !!root.told && (root.told.exec === true || root.told.errors.length > 0); width: parent.width; height: pv.implicitHeight + 20; radius: 10; color: Qt.alpha(Theme.inverse, 0.32); border { width: 1; color: Theme.border }
                    Column { id: pv; x: 12; y: 10; width: parent.width - 24; spacing: 5
                        Label { text: "Preview"; color: Theme.textFaint; font.pixelSize: 11 }
                        Note { visible: text !== ""; text: root.told?.final ?? ""; font.family: "monospace"; color: Theme.text; wrapMode: Text.WrapAnywhere }
                        Note { visible: text !== ""; text: [root.told?.path ? "Starts " + root.told.path : "", root.told?.place ? "opens " + root.told.place : ""].filter(x => x).join(", ") }
                        Repeater { model: root.told?.errors ?? []; Row { id: e1; required property string modelData; spacing: 6; Icon { name: "error"; size: 16; color: Theme.red } Note { width: pv.width - 24; text: e1.modelData; color: Theme.red } } }
                        Repeater { model: root.told?.warnings ?? []; Row { id: e2; required property string modelData; spacing: 6; Icon { name: "warning"; size: 16 } Note { width: pv.width - 24; text: e2.modelData; color: Theme.text } } }
                        Row { spacing: 6; topPadding: 4
                            Chip { visible: root.told?.exec === true && !root.told.errors.length; icon: "play_arrow"; text: "Try it now"; onClicked: Api.act("test", { type: root.type, params: root.params }, r => Nav.say(r)) }
                            Chip { visible: (root.told?.errors.length ?? 0) > 0 && root.told?.exec === true; icon: root.force ? "check" : ""; on: root.force; text: "Save it anyway"; onClicked: root.force = !root.force } } }
                }
            }
            Column {
                visible: root.mode !== "copy" && !root.isApp; width: parent.width; spacing: 10
                Row { spacing: 10; Column { spacing: 5; Label { text: "Name"; color: Theme.textMuted; font.pixelSize: 12 } Field { id: nameField; width: 300; hint: root.told?.name || "Name" } } Column { spacing: 5; Label { text: "Description"; color: Theme.textMuted; font.pixelSize: 12 } Field { id: descField; width: col.width - 310; hint: "Optional" } } }
                Label { text: "Category"; color: Theme.textMuted; font.pixelSize: 12 }
                Flow { width: parent.width; spacing: 6; Repeater { model: Store.cats; Chip { required property string modelData; text: modelData; on: (root.cat || root.told?.cat || "") === modelData; onClicked: root.cat = modelData } } }
                Label { text: "When it works"; color: Theme.textMuted; font.pixelSize: 12 }
                Flow { width: parent.width; spacing: 6; Repeater { model: [["repeating", "Repeat while held"], ["locked", "Also on the lock screen"], ["release", "Only when released"], ["long_press", "Only after a long press"], ["non_consuming", "The app gets the keys too"]]; Chip { required property var modelData; text: modelData[1]; icon: on ? "check" : ""; on: !!root.opts[modelData[0]]; onClicked: root.opts = Object.assign({}, root.opts, { [modelData[0]]: !on }) } } }
            }
            Note { visible: root.isApp; text: root.item?.how ?? "" }
        }
        Scroll { view: flick }
    }
    Label { anchors { bottom: parent.bottom; left: parent.left } width: parent.width - 220; height: 32; text: root.trouble; color: Theme.red; textFormat: Text.PlainText }
    Row { anchors { bottom: parent.bottom; right: parent.right } spacing: 6; Chip { implicitHeight: 32; text: "Cancel"; onClicked: root.close() } Chip { implicitHeight: 32; on: true; enabled: root.good && !Nav.busy; icon: "check"; text: Nav.busy ? "Checking with Hyprland" : root.mode === "new" ? "Create" : "Save"; onClicked: root.save() } }
}
