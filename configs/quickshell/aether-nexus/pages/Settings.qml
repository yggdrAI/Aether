import QtQuick
import qs.components
import qs.core
import qs.ui

Item {
    id: root
    implicitHeight: 640
    property var grabKey: null // a shortcut waiting for its new keys
    function grab(): void { catcher.forceActiveFocus(); }
    function capture(s: string, e: var): bool {
        if (!grabKey) return false; e.accepted = true; if (!s) return true; const k = grabKey; grabKey = null;
        if (s !== "Escape" || k === "close") N.set("keys." + k, s); return true;
    }
    Item { id: catcher; Keys.forwardTo: [N.hub] }
    readonly property var tabs: [["ai", "auto_awesome", "Assistant"], ["search", "search", "Search"], ["commands", "terminal", "Commands"], ["workflows", "bolt", "Workflows"], ["plugins", "extension", "Plugins"], ["look", "view_in_ar", "Look"], ["keys", "keyboard", "Shortcuts"], ["privacy", "shield", "Privacy"]]
    Column { x: 14; y: 14; width: 176; spacing: 2
        Row { height: 42; Btn { y: 4; flat: true; icon: "arrow_back"; onClicked: { N.view = "search"; N.focusField(); } } T { height: 40; leftPadding: 4; text: "Settings"; font { family: C.display; pixelSize: 17; weight: Font.Medium } } }
        Repeater { model: root.tabs; Rectangle { id: t; required property var modelData; readonly property bool on: N.page === modelData[0]; width: 176; height: 36; radius: 7; color: on ? C.ink_(0.12) : tm.containsMouse ? C.ink_(0.06) : "transparent"; Behavior on color { ColorAnimation { duration: C.quick } } Icon { x: 12; height: 36; name: t.modelData[1]; size: 18; fill: t.on ? 1 : 0; color: t.on ? C.ink : C.dim } T { x: 42; height: 36; text: t.modelData[2]; color: t.on ? C.ink : C.dim } MouseArea { id: tm; anchors.fill: parent; hoverEnabled: true; onClicked: { root.grabKey = null; root.grab(); N.page = t.modelData[0]; } } } } }
    Rectangle { x: 204; width: 1; height: parent.height; color: C.line }
    Scroll { id: sc; x: 205; width: parent.width - 205; height: parent.height; contentHeight: (ld.item?.implicitHeight ?? 0) + 64
        Loader { id: ld; x: 28; y: 24; width: parent.width - 56; sourceComponent: ({ ai: pAi, search: pSearch, commands: pCmd, workflows: pFlow, plugins: pPlug, look: pLook, keys: pKeys, privacy: pPriv })[N.page] ?? pAi; onLoaded: { sc.contentY = 0; ap.restart(); } NumberAnimation { id: ap; target: ld; property: "opacity"; from: 0; to: 1; duration: C.calm } } }
    T { anchors { horizontalCenter: sc.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 } visible: N.note !== ""; text: N.note; padding: 10; leftPadding: 15; rightPadding: 15; color: N.noteBad ? C.hot : C.ink; Rectangle { z: -1; anchors.fill: parent; radius: 7; color: "#f61d2026"; border { width: 1; color: C.ink_(0.15) } } }

    component Head: T { height: 30; font { family: C.display; pixelSize: 16; weight: Font.Medium } }
    component Say: T { width: parent.width; wrapMode: Text.Wrap; color: C.dim; lineHeight: 1.25 }
    component Line: Row { property string label; property real wide: 170; spacing: 0; T { width: parent.wide; height: 34; text: parent.label } }

    Component { id: pLook; Column { spacing: 14
        Head { text: "Motion" }
        Pick { path: "look.effects"; options: [["full", "Full"], ["still", "Still"], ["off", "Off"]] }
        Say { text: "Full moves while the window is open, and only then. Still keeps the preview from turning, which saves battery. Off also leaves out its entrance." }
        Head { text: "Preview" }
        Pick { path: "look.stage"; options: [["object", "Solid object"], ["hologram", "Hologram"]] }
        Head { text: "Icons in the list" }
        Pick { path: "look.icons"; options: [["silver", "Silver, colour when selected"], ["colour", "Always in colour"]] }
        Say { text: "Opacity, corners and shadow follow the Launcher part of the desktop theme: Wallpapers, Glass." } } }
    Component { id: pAi; Column { id: a; spacing: 14
        property var models: []; property bool asking: false; property string found: ""; property string result: ""; property string p: N.conf.ai?.provider ?? "anthropic"
        onPChanged: { models = []; result = ""; }
        function load(): void { asking = true; N.call("ai.models", { provider: p }, m => { a.asking = false; a.models = m; if (!m.length) N.say(a.p === "ollama" ? "Ollama has no models yet. Get one with: ollama pull" : "No models found", true); }, e => { a.asking = false; N.say(e, true); }); }
        Head { text: "Provider" }
        Pick { path: "ai.provider"; options: [["anthropic", "Anthropic"], ["openai", "OpenAI"], ["ollama", "Ollama, on this computer"]] }
        Row { visible: a.p !== "ollama"; spacing: 9; readonly property bool have: N.ai.keys?.[a.p] === true
            Field { id: key; width: 380; secret: true; hint: parent.have ? "A key is saved. Paste a new one to replace it" : "Paste your API key" }
            Btn { y: 1; strong: true; enabled: key.text.trim() !== ""; text: "Save"; onClicked: N.ask("key.set", { name: a.p, value: key.text }, () => { key.text = ""; N.say("Key saved", false); a.load(); }) } Btn { y: 1; visible: parent.have; text: "Remove"; onClicked: N.ask("key.del", { name: a.p }, () => N.say("Key removed", false)) } }
        Say { visible: a.p !== "ollama"; text: "The key is kept in " + (N.ai.store ?? "") + ". It is never shown again and never written to the settings." }
        Say { visible: a.p === "ollama"; text: "Questions stay on this computer. Ollama has to be installed and running." }
        Head { text: "Model" }
        Row { spacing: 9; Field { width: 380; code: true; path: "ai.models." + a.p; hint: "Load the list, or type a name"; onPathChanged: pull() } Btn { y: 1; text: a.asking ? "Loading" : "Load list"; enabled: !a.asking; onClicked: a.load() } }
        Rectangle { visible: a.models.length > 0; width: parent.width; height: Math.min(210, a.models.length * 34 + 10); radius: 8; color: C.ink_(0.04); Scroll { anchors { fill: parent; margins: 5 } contentHeight: ml.height; Column { id: ml; width: parent.width; Repeater { model: a.models; Rectangle { id: mo; required property var modelData; readonly property bool on: N.conf.ai.models[a.p] === modelData.id; width: ml.width; height: 34; radius: 9; color: on ? C.ink_(0.14) : mm.containsMouse ? C.ink_(0.07) : "transparent"; T { x: 11; width: 330; height: 34; text: mo.modelData.id; font { family: C.aether; pixelSize: 14 } } T { x: 350; width: parent.width - 390; height: 34; text: mo.modelData.name; color: C.faint } Icon { visible: mo.on; anchors { right: parent.right; rightMargin: 11 } height: 34; name: "check"; size: 17 } MouseArea { id: mm; anchors.fill: parent; hoverEnabled: true; onClicked: N.set("ai.models." + a.p, mo.modelData.id) } } } } } }
        Row { visible: a.p === "anthropic"; T { width: 170; height: 32; text: "Thoroughness" } Pick { path: "ai.effort"; options: [["low", "Low"], ["medium", "Medium"], ["high", "High"], ["xhigh", "Higher"], ["max", "Highest"]] } }
        Row { T { width: 170; height: 34; text: "Address" } Field { width: 380; code: true; path: "ai.urls." + a.p; onPathChanged: pull() } }
        Say { visible: a.p === "openai"; text: "Other services that speak the same language work too, with their address here." }
        Row { spacing: 12; Btn { enabled: N.ai.ready === true && a.result !== "…"; text: "Test the connection"; onClicked: { a.result = "…"; N.call("ai.test", {}, r => a.result = r, e => a.result = e); } } T { height: 32; width: 420; text: a.result; color: C.dim } }
        Say { visible: a.p === "anthropic"; text: "If a safety check declines a question, Anthropic may let another Claude model answer it; the answer then says so. With Claude Opus 5.6, Anthropic keeps requests for 30 days." }
        Flip { path: "ai.suggest"; title: "Suggest what to attach"; note: "Marks a fitting attachment; it is added only when you click it" }
    } }

    Component { id: pSearch; Column { id: s; spacing: 14
        Head { text: "What is searched" }
        Grid { columns: 2; columnSpacing: 40; width: parent.width; Repeater { model: [["apps", "Applications"], ["windows", "Windows and workspaces"], ["files", "Files and folders"], ["recent", "Recent files"], ["settings", "Settings"], ["commands", "Commands and workflows"], ["processes", "Processes"], ["clipboard", "Clipboard history"], ["bookmarks", "Browser bookmarks"], ["music", "Music library"], ["plugins", "Plugins"]]; Item { required property var modelData; width: (s.width - 40) / 2; height: 36; Flip { path: "search.sources." + modelData[0]; title: modelData[1] } } } }
        Head { text: "Folders" }
        Column { spacing: 7; Repeater { model: N.conf.search?.folders ?? []; Row { required property string modelData; spacing: 9; Rectangle { width: 380; height: 34; radius: 7; color: C.ink_(0.055); T { x: 11; height: 34; width: 350; text: modelData } } Btn { y: 1; icon: "close"; onClicked: N.set("search.folders", N.conf.search.folders.filter(f => f !== modelData)) } } } }
        Row { spacing: 9; Field { id: nf; width: 380; hint: "Another folder, for example ~/Games" } Btn { y: 1; text: "Add"; enabled: nf.text.trim() !== ""; onClicked: { N.set("search.folders", N.conf.search.folders.concat([nf.text.trim()])); nf.text = ""; } } }
        Say { text: "Hidden files are left out. Folders with these names too:" }
        Field { width: parent.width; code: true; text: (N.conf.search?.skip ?? []).join(", "); onDone: t => { const l = t.split(",").map(x => x.trim()).filter(x => x); if (l.join() !== N.conf.search.skip.join()) N.set("search.skip", l); } }
    } }

    Component { id: pCmd; Column { id: c; spacing: 14
        property var own: []; property var old: null
        function load(): void { N.ask("flows", {}, r => c.own = r.own); } Component.onCompleted: load()
        Head { text: "Your commands" }
        Say { text: "Type > and the name to use one. {input} stands for what you type behind it." }
        Column { width: parent.width; spacing: 6; Repeater { model: c.own; Rectangle { id: o; required property var modelData; width: c.width; height: 42; radius: 8; color: C.ink_(0.05); T { x: 13; width: 130; height: 42; text: modelData.name; font.weight: Font.Medium } T { x: 150; width: parent.width - 260; height: 42; text: modelData.command; color: C.dim; font { family: C.aether; pixelSize: 14 } } Row { anchors { right: parent.right; rightMargin: 6 } y: 5; Btn { flat: true; icon: "edit"; onClicked: { c.old = o.modelData; on.text = o.modelData.name; oc.text = o.modelData.command; oa.text = o.modelData.about; ot.on = o.modelData.terminal; } } Btn { flat: true; icon: "delete"; onClicked: N.ask("own.del", { name: o.modelData.name }, c.load) } } } } }
        Grid { columns: 2; spacing: 9; Field { id: on; width: 150; hint: "Name" } Field { id: oc; width: c.width - 159; code: true; hint: "Shell command" } T { height: 34; text: "Description"; width: 150; color: C.dim } Field { id: oa; width: c.width - 159; hint: "Optional" } }
        Row { spacing: 24; Item { width: 230; height: 34; Flip { id: ot; title: "Always in a terminal"; onFlipped: v => on = v } } Btn { y: 1; strong: true; enabled: on.text.trim() && oc.text.trim(); text: c.old ? "Save changes" : "Add command"; onClicked: N.ask("own.save", { own: { name: on.text, command: oc.text, about: oa.text, terminal: ot.on }, old: c.old?.name ?? "" }, () => { c.old = null; on.text = oc.text = oa.text = ""; ot.on = false; c.load(); }) } Btn { y: 1; visible: !!c.old; text: "Cancel"; onClicked: { c.old = null; on.text = oc.text = oa.text = ""; } } }
        Head { text: "Aliases" }
        Say { text: "A short word for a command. Begin with $ for a shell command, for example gs for $git status." }
        Flow { width: parent.width; spacing: 7; Repeater { model: Object.entries(N.conf.aliases ?? {}); Rectangle { required property var modelData; width: at.implicitWidth + 44; height: 32; radius: 7; color: C.ink_(0.06); T { id: at; x: 12; height: 32; text: modelData[0] + "  →  " + modelData[1] } Icon { anchors { right: parent.right; rightMargin: 9 } height: 32; name: "close"; size: 15; color: C.dim; MouseArea { anchors { fill: parent; margins: -5 } onClicked: N.ask("alias", { name: modelData[0], to: "" }) } } } } }
        Row { spacing: 9; Field { id: an; width: 150; hint: "Word" } Field { id: ax; width: 300; code: true; hint: "Stands for" } Btn { y: 1; text: "Add"; enabled: an.text.trim() && ax.text.trim(); onClicked: N.ask("alias", { name: an.text, to: ax.text }, () => { an.text = ax.text = ""; }) } }
        Head { text: "Built-in commands" }
        Row { T { width: 170; height: 32; text: "Translate with" } Pick { path: "translate.via"; options: [["mymemory", "MyMemory"], ["ai", "Your AI provider"]] } }
        Row { T { width: 170; height: 34; text: "Translate into" } Field { width: 130; path: "translate.to"; hint: "en" } }
        Row { T { width: 170; height: 32; text: "Temperature" } Pick { path: "weather.unit"; options: [["celsius", "Celsius"], ["fahrenheit", "Fahrenheit"]] } }
        Row { T { width: 170; height: 34; text: "Weather for" } T { height: 34; text: N.conf.weather?.name || "No city yet. Type > weather and a city."; color: C.dim } }
        Row { T { width: 170; height: 34; text: "Editor" } Field { width: 240; path: "dev.editor" } } Row { T { width: 170; height: 34; text: "Terminal" } Field { width: 240; path: "dev.terminal" } }
    } }

    Component { id: pFlow; Column { id: f; spacing: 13
        property var all: []; property var kinds: []; property var scripts: []; property var ed: null // the one being edited
        readonly property var names: ({ open: "Open", app: "Start application", terminal: "Terminal in", workspace: "Go to workspace", profile: "Power profile", command: "Nexus command", shell: "Shell command", url: "Web address", wait: "Wait seconds", notify: "Notify" })
        readonly property var tips: ({ open: "File or folder", app: "Name, for example Brave", terminal: "Folder", workspace: "3, or name:gaming", profile: "silent, saver, balanced or performance", command: "volume 30", shell: "git pull", url: "https://", wait: "2", notify: "Text" })
        function load(): void { N.ask("flows", {}, r => { f.all = r.flows; f.kinds = r.kinds; f.scripts = r.scripts; }); } Component.onCompleted: load()
        function edit(x: var): void { ed = JSON.parse(JSON.stringify(x)); steps.clear(); for (const s of ed.steps) steps.append({ do_: s.do, what: s.what, with_: s.with ?? "" }); }
        function keep(): void { const l = []; for (let i = 0; i < steps.count; i++) { const s = steps.get(i); l.push({ do: s.do_, what: s.what, with: s.with_ }); } N.ask("flow.save", { flow: { id: ed.id ?? "", name: fn.text, icon: ed.icon ?? "", phrases: fp.text.split(",").map(x => x.trim()).filter(x => x), steps: l } }, () => { f.ed = null; f.load(); N.say("Saved", false); }); }
        ListModel { id: steps }
        Head { text: f.ed ? (f.ed.id ? "Change workflow" : "New workflow") : "Workflows" }
        Column { visible: !f.ed; width: parent.width; spacing: 7
            Repeater { model: f.ed ? [] : f.all; Rectangle { id: w; required property var modelData; width: f.width; height: 58; radius: 8; color: C.ink_(0.05); Icon { x: 15; height: 58; name: w.modelData.icon || "bolt"; size: 21; color: C.dim } T { x: 52; y: 9; width: parent.width - 190; text: w.modelData.name; font { pixelSize: 14; weight: Font.Medium } } T { x: 52; y: 30; width: parent.width - 190; text: w.modelData.steps.map(s => (f.names[s.do] ?? s.do) + " " + s.what).join(", "); color: C.faint; font.pixelSize: 12 } Row { anchors { right: parent.right; rightMargin: 10; verticalCenter: parent.verticalCenter } Btn { flat: true; icon: "play_arrow"; onClicked: N.ask("flow.run", { name: w.modelData.id, input: "" }, N.take) } Btn { flat: true; icon: "edit"; onClicked: f.edit(w.modelData) } Btn { flat: true; icon: "delete"; onClicked: N.ask("flow.del", { id: w.modelData.id }, f.load) } } } }
            Btn { text: "New workflow"; icon: "add"; onClicked: f.edit({ name: "", phrases: [], steps: [{ do: "open", what: "", with: "" }] }) }
            Item { width: 1; height: 8 } Head { text: "Workflow settings" }
            Row { T { width: 170; height: 34; text: "Project folder" } Field { width: 300; path: "dev.project" } } Row { T { width: 170; height: 32; text: "Gaming power profile" } Pick { path: "gaming.profile"; options: [["balanced", "Balanced"], ["performance", "Performance"]] } } Row { T { width: 170; height: 34; text: "Gaming workspace" } Field { width: 300; path: "gaming.workspace" } }
            Item { width: 1; height: 8 } Head { text: "Scripts" } Say { text: "Executable files in ~/.config/aether-nexus/scripts can be searched and run. A line with \"aether-nexus:\" near the top gives one its title." } Repeater { model: f.scripts; T { required property var modelData; height: 26; text: modelData.title + "   " + modelData.path; color: C.dim } } }
        Column { visible: !!f.ed; width: parent.width; spacing: 11
            Row { T { width: 100; height: 34; text: "Name" } Field { id: fn; width: 340; text: f.ed?.name ?? "" } } Row { T { width: 100; height: 34; text: "Phrases" } Field { id: fp; width: f.width - 100; text: (f.ed?.phrases ?? []).join(", "); hint: "Sentences that find it, separated by commas" } }
            Repeater { model: steps; Row { id: st; required property string do_; required property string what; required property string with_; required property int index; spacing: 7
                T { width: 22; height: 34; text: st.index + 1; color: C.faint } Drop { width: 160; value: st.do_; options: f.kinds.map(k => [k, f.names[k]]); onPicked: v => steps.setProperty(st.index, "do_", v) }
                Field { width: st.do_ === "open" ? 200 : 330; text: st.what; hint: f.tips[st.do_] ?? ""; code: st.do_ === "shell"; onEdited: t => steps.setProperty(st.index, "what", t) } Field { visible: st.do_ === "open"; width: 123; text: st.with_; hint: "With program"; onEdited: t => steps.setProperty(st.index, "with_", t) }
                Btn { y: 1; flat: true; icon: "arrow_upward"; enabled: st.index > 0; onClicked: steps.move(st.index, st.index - 1, 1) } Btn { y: 1; flat: true; icon: "close"; onClicked: steps.remove(st.index) } } }
            Row { spacing: 9; Btn { icon: "add"; text: "Add step"; onClicked: steps.append({ do_: "open", what: "", with_: "" }) } Btn { strong: true; text: "Save"; onClicked: f.keep() } Btn { text: "Cancel"; onClicked: f.ed = null } }
            Say { text: "{dev.project}, {gaming.workspace} and {input} are filled in when it runs. A workflow with shell commands is shown to you before it runs." } }
    } }

    Component { id: pPlug; Column { id: g; spacing: 13
        property var all: []; function load(): void { N.ask("plugins", {}, r => g.all = r); } Component.onCompleted: load()
        Connections { target: N; function onPlugins() { g.load(); } }
        Head { text: "Plugins" }
        Say { text: "Each runs in a sandbox and can do only what is listed. If its files change, it is turned off until you look at it again. New ones go into ~/.config/aether-nexus/plugins." }
        Repeater { model: g.all; Rectangle { id: p; required property var modelData; width: g.width; height: pc.height + 26; radius: 9; color: C.ink_(0.05)
            Icon { x: 16; y: 13; height: 24; name: p.modelData.icon; size: 21; color: p.modelData.on ? C.ink : C.dim }
            Column { id: pc; x: 52; y: 13; width: parent.width - 170; spacing: 5; T { text: p.modelData.name; font { pixelSize: 14; weight: Font.Medium } } Say { text: p.modelData.about } T { width: parent.width; text: p.modelData.bad ? "Cannot be used: " + p.modelData.bad : p.modelData.changed ? "Its files changed since you turned it on" : p.modelData.commands.map(c => ">" + c.name).join("   "); color: p.modelData.bad || p.modelData.changed ? C.warm : C.faint } T { width: parent.width; wrapMode: Text.Wrap; text: "May: " + p.modelData.rights.join(", "); color: C.faint }
                Repeater { model: p.modelData.on ? p.modelData.secrets : []; Row { id: ps; required property var modelData; spacing: 8; Field { id: pk; width: 260; secret: true; hint: ps.modelData.have ? ps.modelData.name + " is saved" : ps.modelData.name + " (optional)" } Btn { y: 1; text: "Save"; enabled: pk.text !== ""; onClicked: N.ask("key.set", { name: "plugin-" + p.modelData.id + "-" + ps.modelData.name, value: pk.text }, g.load) } Btn { y: 1; visible: ps.modelData.have; text: "Remove"; onClicked: N.ask("key.del", { name: "plugin-" + p.modelData.id + "-" + ps.modelData.name }, g.load) } } } }
            Btn { anchors { right: parent.right; rightMargin: 13 } y: 13; strong: !p.modelData.on; enabled: !p.modelData.bad; text: p.modelData.on ? "Turn off" : "Turn on"; onClicked: { if (p.modelData.on) N.ask("plugin.off", { id: p.modelData.id }, g.load); else N.ask("plugin.on", { id: p.modelData.id }, N.take); } } } }
    } }

    Component { id: pKeys; Column { id: k; spacing: 9
        Head { text: "Shortcuts" }
        Row { T { width: 250; height: 34; text: "Second shortcut" } Field { width: 200; path: "keys.open" } }
        Say { text: "The Super key on its own always opens and closes Nexus. This one does the same. A combination that is already in use is refused." }
        Item { width: 1; height: 6 }
        Repeater { model: [["close", "Close"], ["run", "Run the selected result"], ["next", "Next category"], ["previous", "Previous category"], ["up", "Selection up"], ["down", "Selection down"], ["clear", "Clear the text"], ["ai", "Assistant"], ["details", "Details and actions"], ["favourite", "Add to or remove from favourites"], ["settings", "Settings"]]
            Row { id: r; required property var modelData; T { width: 250; height: 36; text: r.modelData[1] } Rectangle { readonly property bool wait: root.grabKey === r.modelData[0]; width: 200; height: 34; radius: 7; color: wait ? C.ink_(0.18) : km.containsMouse ? C.ink_(0.11) : C.ink_(0.055); border { width: 1; color: wait ? C.ink_(0.5) : C.ink_(0.07) } T { x: 12; height: 34; text: parent.wait ? "Press the new keys" : N.pretty(N.conf.keys?.[r.modelData[0]]) } MouseArea { id: km; anchors.fill: parent; hoverEnabled: true; onClicked: { root.grabKey = r.modelData[0]; root.grab(); } } } } }
    } }

    Component { id: pPriv; Column { spacing: 13
        Head { text: "Kept on this computer" }
        Flip { path: "search.history"; title: "Remember searches, used results and commands"; note: "Makes results you use often come first" } Flip { path: "ai.save"; title: "Keep conversations" }
        Flow { width: parent.width; spacing: 9; Repeater { model: [["searches", "Clear searches"], ["used", "Clear used results"], ["commands", "Clear earlier commands"], ["chats", "Delete conversations"]]; Btn { required property var modelData; text: modelData[1]; onClicked: N.ask("forget", { what: modelData[0] }, N.take) } } }
        Head { text: "What leaves this computer" }
        Say { text: "Searching sends nothing. The assistant sends your question and what you attached to the provider you chose; known kinds of keys, passwords and tokens are taken out first, and environment variables are never read. Weather sends the city or its position to open-meteo.com, translation sends the text to mymemory.translated.net or your AI provider, and only when you press Enter or have saved a city." }
        Head { text: "Commands" }
        Say { text: "Every shell command is shown before it runs, whoever wrote it. Dangerous ones need a typed word, and those that would destroy the system are refused. The check reads the command itself; it cannot see into programs and scripts that it starts." }
    } }
}
