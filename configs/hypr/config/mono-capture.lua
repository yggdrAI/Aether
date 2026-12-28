-- Obsidian Capture: its shortcuts, and what it needs to show clicks, the pointer and keys in a recording.
-- Print and Super+Print stay in mono.lua; they reach Capture through mono-shell.
local capture = os.getenv("HOME") .. "/.local/bin/capture "
for _, b in ipairs({
    { "SUPER + SHIFT + Print", "shot window", "Screenshot of the active window" },
    { "CTRL + Print",          "toggle",      "Start or stop recording the screen" },
    { "SUPER + CTRL + Print",  "open",        "Open Obsidian Capture" },
    { "SUPER + ALT + Print",   "replay save", "Save the instant replay" },
}) do hl.bind(b[1], hl.dsp.exec_cmd(capture .. b[2]), { description = b[3] }) end

-- The eye: a small plugin that tells Capture where open menus and panels are; Hyprland itself does not say.
-- Only loaded if it was built for exactly this Hyprland. Without it Capture still knows windows, dialogs and panels, but only the menus that stand out in the picture.
do
    local eye = os.getenv("HOME") .. "/.local/lib/obsidian-capture/obsidian-see.so"
    local f = io.open(eye .. ".version"); local built = f and f:read("l"); if f then f:close() end
    if built and built == (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""):match("^(%x+)_") then hl.plugin.load(eye) end
end

hl.window_rule({ match = { class = "^(obsidian-capture)$" }, float = true, opacity = "1.0 override", center = true })
hl.window_rule({ match = { class = "^(obsidian-capture-pin)$" }, float = true, pin = true, opacity = "1.0 override", no_blur = true })
-- These draw their own movement. No blur: the picture under the selection must stay exactly as it is.
hl.layer_rule({ name = "obsidian-capture", match = { namespace = "^obsidian-capture.*$" }, no_anim = true, blur = false })

-- Only on while a recording asks for it. Nothing is stored: each event goes to the drawing program and is gone.
Capture = { bound = {} }
local function tell(s) hl.dispatch(hl.dsp.event("obsidian-capture " .. s)) end
function Capture.off()
    for _, b in ipairs(Capture.bound) do pcall(function() b:unbind() end) end
    if Capture.keys then pcall(function() Capture.keys:remove() end) end
    if Capture.clock then pcall(function() Capture.clock:set_enabled(false) end) end
    Capture.bound, Capture.keys, Capture.clock = {}, nil, nil
end
function Capture.on(mouse, clicks, keys)
    Capture.off()
    if clicks then for n, name in pairs({ [272] = "left", [273] = "right", [274] = "middle" }) do
        Capture.bound[#Capture.bound + 1] = hl.bind("mouse:" .. n, function()
            local p = hl.get_cursor_pos(); if p then tell(("click %s %d %d"):format(name, p.x, p.y)) end
        end, { non_consuming = true, ignore_mods = true })
    end end
    if mouse then
        local lx, ly
        Capture.clock = hl.timer(function()
            local p = hl.get_cursor_pos(); if p and (p.x ~= lx or p.y ~= ly) then lx, ly = p.x, p.y; tell(("at %d %d"):format(p.x, p.y)) end
        end, { timeout = 16, type = "repeat" })
    end
    if keys then Capture.keys = hl.on("input.keyboard.key", function(...) Capture.key(...) end) end
end
-- Key number and whether it went down. Nothing while a password may be typed: windows that ask for one cannot be
-- recognised reliably on Wayland, so this knows only the usual programs and titles, and the toolbar hides keys at once.
local secret = { "polkit", "pinentry", "keepass", "bitwarden", "1password", "kwallet", "seahorse", "askpass", "gcr%-prompter" }
function Capture.key(code, _, down)
    local w = hl.get_active_window()
    if w then
        local c, t = (w.class or ""):lower(), (w.title or ""):lower()
        for _, s in ipairs(secret) do if c:find(s) then return end end
        if t:find("password") or t:find("passwort") or t:find("sign in") or t:find("log in") or t:find("login") then return end
    end
    tell(("key %d %d"):format(code, down))
end
