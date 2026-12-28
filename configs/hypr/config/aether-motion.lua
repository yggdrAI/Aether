-- Aether motion, Hyprland's half: windows, workspaces, layers and popups. The one place for animations;
-- animations.lua only holds the defaults that count if this file is missing.
-- What you choose is in ~/.config/aether-shell/motion.json (Wallpapers > Motion, or `aether-shell motion`). The shell
-- reads the same file for its panels and calls AetherMotion.load() when it changes.

AetherMotion = {}
local FILE = os.getenv("HOME") .. "/.config/aether-shell/motion.json"
local base = { on = true, reduced = false, speed = 1, intensity = 1, spring = 0.35, shadow = 1, windows = "scale", minimise = "dock", workspaces = "depth", eco = "battery" }
local c = {}
local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end

local function read()
    c = {}
    for k, v in pairs(base) do c[k] = v end
    local f = io.open(FILE)
    if not f then return end
    local s = f:read("a"); f:close()
    for k, v in pairs(base) do
        local raw
        if type(v) == "string" then raw = s:match('"' .. k .. '"%s*:%s*"([%a]*)"')
        elseif type(v) == "number" then raw = tonumber(s:match('"' .. k .. '"%s*:%s*(-?[%d.]+)'))
        else local b = s:match('"' .. k .. '"%s*:%s*(%a+)'); if b == "true" then raw = true elseif b == "false" then raw = false end end
        if raw ~= nil then c[k] = raw end
    end
    c.speed, c.intensity, c.spring, c.shadow = clamp(c.speed, 0.5, 2), clamp(c.intensity, 0, 1.5), clamp(c.spring, 0, 1), clamp(c.shadow, 0, 1.5)
end
local function battery()
    for _, n in ipairs({ "ACAD", "ADP0", "ADP1", "AC", "AC0" }) do
        local f = io.open("/sys/class/power_supply/" .. n .. "/online")
        if f then local v = f:read("l"); f:close(); return v == "0" end
    end
    return false
end

-- Leaves at once and gathers speed; arrives fast and settles softly
hl.curve("monoOut",  { type = "bezier", points = { { 0.23, 1 }, { 0.32, 1 } } })
hl.curve("monoIn",   { type = "bezier", points = { { 0.4, 0 },  { 0.8, 0.4 } } })
hl.curve("monoMove", { type = "bezier", points = { { 0.3, 0 },  { 0.1, 1 } } })

function AetherMotion.load()
    read()
    local fade = c.reduced -- only opacity, and shorter
    local quick = c.speed * (fade and 1.6 or 1)
    local function t(ms) return math.max(0.1, ms / 100 / quick) end -- Hyprland counts in tenths of a second
    -- A spring by how fast it is and how much it gives: 1 never passes its goal
    local function spring(name, pace, give)
        local w = pace * quick
        hl.curve(name, { type = "spring", mass = 1, stiffness = w * w, damping = 2 * (1 - give) * w })
    end
    spring("monoPop", 21, 0.22 * c.spring)   -- a window opens
    spring("monoGlide", 18, 0.16 * c.spring) -- a window goes to another place or size
    spring("monoSpace", 15.5, 0)             -- workspaces never swing past

    local function set(leaf, ms, curve, style, on) hl.animation({ leaf = leaf, enabled = on ~= false, speed = t(ms), bezier = curve, style = style }) end
    local function swing(leaf, ms, curve, style, on) hl.animation({ leaf = leaf, enabled = on ~= false, speed = t(ms), spring = curve, style = style }) end
    hl.config({ animations = { enabled = c.on } })

    set("global", 200, "monoOut")
    -- Windows. The size changes a little, the opacity does most of it.
    local win, k = c.windows, c.intensity
    local far = win == "scale" and not fade
    if win == "rise" and not fade then swing("windowsIn", 300, "monoPop", "slide bottom"); set("windowsOut", 190, "monoIn", "slide bottom")
    else
        swing("windowsIn", 300, "monoPop", string.format("popin %d%%", far and math.floor(100 - 9 * k + 0.5) or 100))
        set("windowsOut", 170, "monoIn", string.format("popin %d%%", far and math.floor(100 - 7 * k + 0.5) or 100))
    end
    if win == "none" then set("windowsIn", 1, "monoOut", nil, false); set("windowsOut", 1, "monoOut", nil, false) end
    swing("windowsMove", 340, "monoGlide", nil, win ~= "none" and not fade)
    set("fadeIn", 190, "monoOut", nil, win ~= "none")
    set("fadeOut", 150, "monoOut", nil, win ~= "none")
    set("fadeSwitch", 160, "monoOut")
    set("fadeShadow", 280, "monoOut")
    set("fadeDim", 280, "monoOut")
    set("border", 280, "monoOut")
    -- Workspaces
    local how = c.workspaces
    if fade and how ~= "none" then how = "fade" end
    local shift = math.floor(16 + 10 * k)
    if how == "fade" then set("workspaces", 220, "monoOut", "fade")
    else swing("workspaces", 380, "monoSpace", ({ depth = "slidefade " .. shift .. "%", slide = "slide", vertical = "slidevert" })[how], how ~= "none") end
    local pad = c.workspaces ~= "none"
    if fade then set("specialWorkspaceIn", 220, "monoOut", "fade", pad); set("specialWorkspaceOut", 180, "monoOut", "fade", pad)
    else
        swing("specialWorkspaceIn", 380, "monoSpace", "slidefadevert -" .. shift .. "%", pad)
        set("specialWorkspaceOut", 200, "monoIn", "slidefadevert -" .. shift .. "%", pad)
    end
    -- Panels and menus of other programs. Aether's own panels are drawn by the shell, with the same times.
    set("layersIn", 240, "monoOut", far and "popin 96%" or "fade")
    set("layersOut", 150, "monoIn", "fade")
    set("fadeLayersIn", 180, "monoOut")
    set("fadeLayersOut", 150, "monoOut")
    set("fadePopupsIn", 140, "monoOut")
    set("fadePopupsOut", 110, "monoOut")
    set("monitorAdded", 400, "monoOut")
    set("zoomFactor", 260, "monoOut")

    -- Depth: shadows as chosen, and lighter work where saving counts
    local eco = c.eco == "always" or (c.eco == "battery" and battery())
    local function black(a) return string.format("rgba(000000%02x)", math.floor(clamp(a * c.shadow, 0, 0.6) * 255 + 0.5)) end
    hl.config({ decoration = {
        shadow = { enabled = c.shadow > 0, range = eco and 30 or 44, color = black(0.3), color_inactive = black(0.17) },
        blur = { passes = c.eco == "always" and 2 or 3 }, -- the glass keeps its look on battery
    } })
end
AetherMotion.load()
-- A frozen picture for choosing part of the screen must not fade: the fade would be in the picture
hl.layer_rule({ name = "aether-motion-still", match = { namespace = "^(selection|hyprpicker|slurp)$" }, no_anim = true })

-- ---- to the dock and back
-- Hyprland cannot shrink a window towards a place, so the shell draws a picture of it that does. The window itself
-- is handled here and never waits long for the picture: whatever the shell does, it is hidden or shown in time.
local WAIT = 110 -- ms for the picture to be ready; without it the window fades as before
local going, coming = {}, {}
local function sel(a) return "address:" .. a end
local function addr(w) local a = tostring(w.address); return a:sub(1, 2) == "0x" and a or "0x" .. a end
local function prop(a, p, v) if hl.get_window(sel(a)) then hl.dispatch(hl.dsp.window.set_prop({ prop = p, value = v, window = sel(a) })) end end
local function tell(...) hl.dispatch(hl.dsp.event("aether-ghost " .. table.concat({ ... }, " "))) end
local function able(w)
    return c.on and not c.reduced and c.minimise == "dock" and w and w.mapped and w.monitor and #hl.get_layers({ namespace = "aether-bar" }) > 0
end
local function box(w) return math.floor(w.at.x), math.floor(w.at.y), math.floor(w.size.x), math.floor(w.size.y), w.monitor.name end

-- Out: stow() hides the window. True if it will be called a moment later.
function AetherMotion.leave(w, stow)
    local a = addr(w)
    if going[a] then return true end
    AetherMotion.arrived(a)
    local here = w.workspace and w.monitor and w.monitor.active_workspace and w.workspace.id == w.monitor.active_workspace.id
    if not here or not able(w) then
        if c.on and c.minimise ~= "none" then return false end
        prop(a, "no_anim", "1"); stow(); prop(a, "no_anim", "unset")
        return true
    end
    local job = { stow = stow }
    going[a] = job
    tell("out", a, box(w))
    hl.timer(function() if going[a] == job then tell("drop", a); going[a] = nil; stow() end end, { timeout = WAIT, type = "oneshot" })
    return true
end
function AetherMotion.gone(a) -- the picture is up: the window can go
    local job = going[a]
    if not job then return end
    going[a] = nil
    prop(a, "no_anim", "1"); job.stow()
    hl.timer(function() if not coming[a] then prop(a, "no_anim", "unset") end end, { timeout = 60, type = "oneshot" })
end
function AetherMotion.settle(a) local job = going[a]; if job then going[a] = nil; tell("drop", a); job.stow() end end

-- Back: the window is there and has the keyboard at once, only unseen until its picture has landed on it.
-- bring() shows and focuses it. True if this took care of it.
local function shine(a, v) for _, p in ipairs({ "opacity", "opacity_inactive", "opacity_fullscreen" }) do prop(a, p, v) end end
function AetherMotion.back(w, bring)
    local a = addr(w)
    if coming[a] or not able(w) then return false end
    local job = {}
    coming[a] = job
    tell("in", a, box(w)) -- its picture is taken while it is still away
    prop(a, "no_anim", "1")
    shine(a, "0"); bring(); shine(a, "0")
    hl.timer(function() if coming[a] == job and not job.up then tell("drop", a); AetherMotion.arrived(a) end end, { timeout = WAIT, type = "oneshot" })
    hl.timer(function() if coming[a] == job then AetherMotion.arrived(a) end end, { timeout = 900, type = "oneshot" }) -- whatever happens
    return true
end
function AetherMotion.flying(a) if coming[a] then coming[a].up = true end end
function AetherMotion.arrived(a)
    if not coming[a] then return end
    coming[a] = nil
    shine(a, "1"); prop(a, "no_blur", "unset")
    hl.timer(function() if not coming[a] and not going[a] then prop(a, "no_anim", "unset") end end, { timeout = 60, type = "oneshot" })
end
-- After a reload in the middle of it nothing may stay unseen or stiff
for _, w in ipairs(hl.get_windows()) do prop(addr(w), "no_anim", "unset") end
