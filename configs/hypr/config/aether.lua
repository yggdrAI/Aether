-- Custom shell (~/.config/quickshell/aether): frosted glass and shortcuts.
-- Each shortcut goes through aether-shell, which uses Noctalia if the shell is off.

local shell = os.getenv("HOME") .. "/.local/bin/aether-shell "

hl.config({ misc = { allow_session_lock_restore = true } }) -- lets a crashed lock screen be restarted

-- One rule for every panel. Glass is at least 0.42 opaque and shadows at most 0.33, so this
-- blurs behind the glass itself but never behind its shadow or the clear parts around it.
hl.layer_rule({
    name = "aether-glass",
    match = { namespace = "^aether-.*$" },
    blur = true,
    blur_popups = true,
    ignore_alpha = 0.36,
    no_anim = true, -- the shell animates its own panels
})
-- The bar is fully transparent: no blur behind it either
hl.layer_rule({ name = "aether-bar-clear", match = { namespace = "^aether-bar$" }, blur = false })
hl.layer_rule({ name = "aether-wallpaper", match = { namespace = "^aether-wallpaper$" }, blur = false })

-- Super+Shift+Escape: switch between this shell and Noctalia
hl.bind("SUPER + SHIFT + Escape", hl.dsp.exec_cmd(shell .. "toggle"))

local hold   = { locked = true, repeating = true }
local locked = { locked = true }
local actions = {
    { "SUPER + Super_L",   "launcher", { release = true } }, -- Super on its own, when it is let go
    { "SUPER + period",    "emoji" },
    { "SUPER + Tab",       "switcher" },
    { "SUPER + X",         "control" },
    { "SUPER + A",         "center" },
    { "SUPER + V",         "clipboard" },
    { "SUPER + L",         "lock" },
    { "SUPER + ALT + C",   "session" },
    { "SUPER + SHIFT + W", "wallpaper" },
    { "Print",             "shot-region" },
    { "SUPER + Print",     "shot-full" },
    { "XF86AudioRaiseVolume",  "volume-up",   hold },
    { "XF86AudioLowerVolume",  "volume-down", hold },
    { "XF86AudioMute",         "volume-mute", locked },
    { "XF86AudioMicMute",      "mic-mute",    locked },
    { "XF86AudioPlay",         "play",        locked },
    { "XF86AudioPause",        "play",        locked },
    { "XF86AudioNext",         "next",        locked },
    { "XF86AudioPrev",         "previous",    locked },
    { "XF86MonBrightnessUp",   "brightness-up",   hold },
    { "XF86MonBrightnessDown", "brightness-down", hold },
}
hl.unbind("SUPER + Space") -- was the launcher; also the Noctalia one in binds.lua
for _, a in ipairs(actions) do
    hl.unbind(a[1]) -- replaces the Noctalia version in binds.lua
    hl.bind(a[1], hl.dsp.exec_cmd(shell .. "do " .. a[2]), a[3])
end

-- System monitor: also starts when the system language has no UTF-8 set
hl.unbind("CONTROL + SHIFT + Escape")
hl.bind("CONTROL + SHIFT + Escape", hl.dsp.exec_cmd("uwsm app -- kitty -e btop --force-utf"))

-- Super+1..9 goes to a workspace, Super+Shift+1..9 sends the window there.
-- Physical key codes, so it works on every keyboard layout.
for n = 1, 9 do
    local key = "code:" .. (9 + n)
    hl.unbind("SUPER + " .. key)
    hl.unbind("SUPER + SHIFT + " .. key)
    hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = n }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = n, follow = false }))
end

-- Super+/: shortcut cheat sheet
hl.bind("SUPER + slash", hl.dsp.exec_cmd(shell .. "do keys"))
