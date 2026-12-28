-- Wallpaper manager: shortcuts and window rules. The engine is a service (aether-wall.service).
-- Super+W (Firefox) and Super+Shift+S (scratchpad) were already in use, so opening the
-- manager stays on Super+Shift+W, and Next and Slideshow have free keys nearby.
local wall = os.getenv("HOME") .. "/.local/bin/aether-wall "
local shortcuts = {
    { "SUPER + CONTROL + SHIFT + W", "next" },
    { "SUPER + ALT + W",             "prev" },
    { "SUPER + CONTROL + W",         "random" },
    { "SUPER + SHIFT + L",           "live" },
    { "SUPER + CONTROL + S",         "slideshow" },
}
for _, s in ipairs(shortcuts) do hl.bind(s[1], hl.dsp.exec_cmd(wall .. s[2])) end

hl.window_rule({
    match   = { class = "^(aether-wall)$" },
    float   = true,
    opacity = "1.0 override",
})
hl.window_rule({
    match  = { class = "^(aether-wall)$", title = "^(Wallpapers)$" },
    size   = { "min(1280, monitor_w*0.92)", "min(800, monitor_h*0.86)" },
    center = true,
})
