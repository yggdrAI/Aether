-- Aether Keys, the shortcut manager: Super+K, Super+Shift+/ for the quick view, and how its windows open.
local app = os.getenv("HOME") .. "/.local/bin/aether-keys "
hl.bind("SUPER + K", hl.dsp.exec_cmd(app .. "toggle"))
hl.bind("SUPER + SHIFT + slash", hl.dsp.exec_cmd(app .. "quick"))

hl.window_rule({ match = { class = "^(aether-keys)$" }, float = true, opacity = "1.0 override" })
hl.window_rule({ -- not the file dialogs it opens
    match  = { class = "^(aether-keys)$", title = "^(Aether Keys)$" },
    size   = { "min(1320, monitor_w*0.92)", "min(860, monitor_h*0.9)" },
    center = true,
})
hl.window_rule({
    match  = { class = "^(aether-keys)$", title = "^(Aether Keys quick view)$" },
    size   = { 620, "min(560, monitor_h*0.8)" },
    center = true,
})
if hl.plugin.aetherbars then hl.window_rule({ match = { class = "^(aether-keys)$", title = "^(Aether Keys quick view)$" }, ["aetherbars:no_bar"] = "1" }) end -- no window buttons on the quick view
