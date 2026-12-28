-- Window switcher (Alt+Tab) and window overview (Super+Tab), Hyprland's half.
-- It sends the windows with their places, most recently used first, and notices when the held key is let go.
-- The shell draws: ~/.config/quickshell/aether/tasks
AetherTasks = {}

local HELD = { [64] = true, [108] = true, [133] = true, [134] = true } -- left and right Alt, left and right Super

local function tell(...) hl.dispatch(hl.dsp.event("aether-tasks " .. table.concat({ ... }, " "))) end
local function shell() return #hl.get_layers({ namespace = "aether-bar" }) > 0 end
local function bare(w) return (tostring(w.address):gsub("^0x", "")) end
local function sel(a) return "address:0x" .. a:gsub("^address:", ""):gsub("^0x", "") end

function AetherTasks.refresh() -- one event for each window: a single one for all of them could get too long
    local list = {}
    for _, w in ipairs(hl.get_windows()) do if w.mapped and w.workspace then list[#list + 1] = w end end
    table.sort(list, function(p, q) return p.focus_history_id < q.focus_history_id end)
    tell("list")
    for i, w in ipairs(list) do
        tell("win", bare(w), w.at.x, w.at.y, w.size.x, w.size.y, i, w.fullscreen or 0, w.monitor and w.monitor.name or "-")
    end
    tell("end")
    return #list
end

-- ---- Alt+Tab: hold Alt, tap Tab, let go
local keys -- listens to the keyboard only while a choice is being made
function AetherTasks.done() if keys then keys:remove(); keys = nil end end
function AetherTasks.step(by)
    if not shell() then hl.dispatch(hl.dsp.window.cycle_next({ next = by > 0 })); return end
    if keys then tell("step", by); return end
    if AetherTasks.refresh() == 0 then return end
    keys = hl.on("input.keyboard.key", function(code, _, state)
        if state == 0 and HELD[code] then AetherTasks.done(); tell("release") end
    end)
    tell("switch", by)
end

-- ---- Super+Tab
function AetherTasks.overview()
    if not shell() then hl.exec_cmd("noctalia msg window-switcher"); return end
    AetherTasks.done(); AetherTasks.refresh(); tell("overview")
end

-- A panel that gives the keyboard back makes Hyprland return to the window before it, so going somewhere
-- waits until the panel has let go.
local function holding()
    for _, l in ipairs(hl.get_layers()) do
        if (l.namespace == "aether-switcher" or l.namespace == "aether-overview") and l.mapped and l.keyboard_interactivity == 1 then return true end
    end
end
local going
function AetherTasks.go(what, after)
    local mine, tries = {}, 0
    going = mine
    local function try()
        if going ~= mine then return end
        tries = tries + 1
        if holding() and tries < 40 then hl.timer(try, { timeout = 8, type = "oneshot" }); return end
        going = nil
        if type(what) == "number" then hl.dispatch(hl.dsp.focus({ workspace = what })) else AetherWindows.focus(sel(what)) end
        if after then after() end
    end
    try()
end

-- ---- what a preview can do to its window
function AetherTasks.send(a, id) -- to another workspace; a minimised one stays minimised there
    local w = hl.get_window(sel(a))
    if not w or not w.workspace then return end
    local to = w.workspace.name:match("^special:min%-") and "special:min-" .. id or tostring(id)
    if w.workspace.name ~= to then hl.dispatch(hl.dsp.window.move({ workspace = to, follow = false, window = sel(a) })) end
    AetherTasks.refresh()
end
function AetherTasks.maximize(a)
    local w = hl.get_window(sel(a))
    if not w then return end
    AetherTasks.go(a, function() AetherSnap.maximize("0x" .. a:gsub("^0x", "")) end) -- a minimised one comes back first
end

hl.layer_rule({ name = "aether-overview", match = { namespace = "^aether-overview$" }, blur = true, ignore_alpha = 0, no_anim = false, animation = "fade" })

hl.unbind("ALT + Tab")
hl.bind("ALT + Tab", function() AetherTasks.step(1) end, { repeating = true })
hl.bind("ALT + SHIFT + Tab", function() AetherTasks.step(-1) end, { repeating = true })
hl.unbind("SUPER + Tab")
hl.bind("SUPER + Tab", function() AetherTasks.overview() end)
