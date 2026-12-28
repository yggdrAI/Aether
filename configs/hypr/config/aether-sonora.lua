-- Aether Sonora: Super+N the studio, Super+Shift+N the mini player, and how their windows open.
local sonora = os.getenv("HOME") .. "/.local/bin/aether-sonora "
hl.bind("SUPER + N", hl.dsp.exec_cmd(sonora .. "toggle"))
hl.bind("SUPER + SHIFT + N", hl.dsp.exec_cmd(sonora .. "mini"))

hl.window_rule({
    match   = { class = "^(aether-sonora)$", title = "^(Aether Sonora)$" },
    float   = true,
    center  = true,
    opacity = "1.0 override",
})
hl.window_rule({
    match   = { class = "^(aether-sonora)$", title = "^(Sonora mini player)$" },
    float   = true,
    pin     = true, -- "Always on top" in its settings takes this back
    move    = "monitor_w-window_w-24 monitor_h-window_h-110",
    opacity = "1.0 override",
})
-- The mini player has buttons of its own
pcall(hl.window_rule, { match = { title = "^(Sonora mini player)$" }, ["aetherbars:no_bar"] = "1" })
