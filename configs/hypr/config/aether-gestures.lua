-- Touchpad gestures. Three fingers do exactly two things:
--   down: minimise every window on show, on all displays; the desktop stays
--   up:   bring back the one window that was in use when that was done, and nothing else
-- Four fingers up and down: volume.
-- Hyprland cannot minimise, so windows wait in a hidden workspace named after
-- the one they came from ("special:min-3"). The window to bring back carries the tag
-- "aether-last", so a config reload does not forget it (only the exact arrangement of tiles).

local VOLUME = 420    -- finger travel for the whole volume range; smaller is faster
local FADE = 150      -- travel that fades windows out or in completely
local COMMIT = 0.35   -- share of FADE after which letting go finishes the swipe
local FLICK = 0.45    -- a quick flick (travel per millisecond) also finishes it
local LEAST = 24      -- but only after this much travel, so that a twitch does nothing
local PAUSE = 120     -- ms after a finished swipe in which a new one is ignored

AetherWindows = {}

local function addr(w) local a = tostring(w.address); return "address:" .. (a:sub(1, 2) == "0x" and a or "0x" .. a) end
local function home(w) local n = w.workspace and w.workspace.name or ""; return tonumber(n:match("min%-(%d+)$")) end
local function waiting(id)
    local out = {}
    for _, w in ipairs(hl.get_windows()) do if home(w) and (not id or home(w) == id) then out[#out + 1] = w end end
    return out
end
local function by_position(list)
    table.sort(list, function(a, b)
        local p, q = a.at, b.at
        if p.x ~= q.x then return p.x < q.x end
        return p.y < q.y
    end)
    return list
end
local used = {} -- address -> place in the order of use before "minimise all"; hiding windows changes that order
local function age(w) return used[addr(w)] or w.focus_history_id end
local function latest(list)
    local best
    for _, w in ipairs(list) do if not best or age(w) < age(best) then best = w end end
    return best
end

-- Opacity follows the fingers; Hyprland's fadeSwitch animation smooths it.
-- Blur is off meanwhile, or it would stay behind as a solid pane.
-- Minimised windows stay at opacity 0, so nothing flashes when they move.
local function prop(list, name, value)
    for _, a in ipairs(list) do
        if hl.get_window(a) then hl.dispatch(hl.dsp.window.set_prop({ prop = name, value = value, window = a })) end
    end
end
local function alpha(list, v)
    v = string.format("%.3f", v)
    prop(list, "opacity", v); prop(list, "opacity_inactive", v); prop(list, "opacity_fullscreen", v)
end
local function addresses(list) local out = {}; for i, w in ipairs(list) do out[i] = addr(w) end; return out end

-- "aether-last": the window a swipe up brings back. "aether-pin": was pinned. "aether-tiled": was tiled, and
-- floats at its old place until the windows it was tiled with are back too.
local function tagged(w, t)
    local list = w.tags or {}
    for _, x in ipairs(type(list) == "table" and list or { list }) do if x:gsub("%*$", "") == t then return true end end
    return false
end
local function tag(a, t, on)
    local w = hl.get_window(a)
    if w and tagged(w, t) ~= on then hl.dispatch(hl.dsp.window.tag({ tag = (on and "+" or "-") .. t, window = a })) end
end

-- Where windows go back to. Hyprland places a returning window by the pointer's
-- position, so the arrangement is recorded and rebuilt split by split.
local saved = {}
local function bar() -- height of the title bar, which is not part of the window's own size
    if not hl.plugin.aetherbars or hl.get_config("plugin:aetherbars:title") ~= true then return 0 end
    return tonumber((hl.get_config("plugin:aetherbars:height"))) or 0
end
local function record(list)
    for _, w in ipairs(list) do
        saved[addr(w)] = not w.floating and { x = w.at.x, y = w.at.y - bar(), r = w.at.x + w.size.x, b = w.at.y + w.size.y } or nil
    end
end
-- Turns rectangles into a tree of left/right and top/bottom splits
local function tree(items)
    if #items == 1 then return items[1] end
    for _, k in ipairs({ { "x", "r", "r" }, { "y", "b", "d" } }) do
        local lo, hi = k[1], k[2]
        table.sort(items, function(a, b) return a.box[lo] < b.box[lo] end)
        local edge = items[1].box[hi]
        for i = 1, #items - 1 do
            edge = math.max(edge, items[i].box[hi])
            if edge <= items[i + 1].box[lo] then
                local one, two, far = {}, {}, 0
                for j, it in ipairs(items) do
                    if j <= i then one[#one + 1] = it else two[#two + 1] = it end
                    far = math.max(far, it.box[hi])
                end
                local from = items[1].box[lo]
                local share = ((edge + items[i + 1].box[lo]) / 2 - from) / (far - from)
                local a, b = tree(one), tree(two)
                return a and b and { a = a, b = b, way = k[3], share = share } or nil
            end
        end
    end
end
local function first(t) while t.a do t = t.a end return t.id end

local function stow(a, id) hl.dispatch(hl.dsp.window.move({ workspace = "special:min-" .. id, follow = false, window = a })) end
local function put(a, id)
    hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = false, window = a }))
    tag(a, "aether-last", false) -- it is back, however that happened
    local w = hl.get_window(a)
    if w and tagged(w, "aether-pin") then
        tag(a, "aether-pin", false)
        if not w.pinned then hl.dispatch(hl.dsp.window.pin({ window = a })) end
    end
end
local function place(id, list)
    local items, busy, all = {}, false, true
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == id and not w.floating then busy = true end
    end
    for _, w in ipairs(list) do
        if not w.floating then
            if saved[addr(w)] then items[#items + 1] = { id = addr(w), box = saved[addr(w)] } else all = false end
        end
    end
    local plan = all and not busy and #items > 0 and tree(items)
    local warps = hl.get_config("cursor.no_warps")
    hl.config({ cursor = { no_warps = true } }) -- the pointer stays put meanwhile
    if plan then
        put(first(plan), id)
        local function split(t)
            if not t.a then return end
            local left, right = first(t.a), first(t.b)
            hl.dispatch(hl.dsp.focus({ window = left }))
            hl.dispatch(hl.dsp.layout("preselect " .. t.way))
            put(right, id)
            hl.dispatch(hl.dsp.focus({ window = left }))
            hl.dispatch(hl.dsp.layout(string.format("splitratio %.4f exact", t.share * 2)))
            split(t.a); split(t.b)
        end
        split(plan)
    end
    local rest = {}
    for _, w in ipairs(list) do if home(w) then rest[#rest + 1] = w end end -- floating, or no plan
    table.sort(rest, function(p, q) return age(p) > age(q) end)
    for _, w in ipairs(rest) do put(addr(w), id) end
    for _, w in ipairs(rest) do -- floating windows lie on each other in the order they were used
        if w.floating then hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = addr(w) })) end
    end
    for _, w in ipairs(list) do used[addr(w)] = nil end
    hl.config({ cursor = { no_warps = warps == true } })
end

function AetherWindows.minimise()
    local ws = hl.get_active_workspace()
    if not ws or (ws.id or 0) < 1 then return end
    local list = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.workspace and w.workspace.id == ws.id and not w.pinned then list[#list + 1] = w end
    end
    record(list)
    for _, w in ipairs(list) do used[addr(w)] = w.focus_history_id end
    for _, w in ipairs(by_position(list)) do
        hl.dispatch(hl.dsp.window.move({ workspace = "special:min-" .. ws.id, follow = false, window = addr(w) }))
    end
    alpha(addresses(list), 0) -- also any window that opened during the fade
end

-- Brings back every window minimised from workspace id; focuses target
function AetherWindows.restore(id, target)
    local list = waiting(id)
    if #list == 0 then return false end
    target = target or addr(latest(list))
    place(id, by_position(list))
    local back = addresses(list)
    alpha(back, 1); prop(back, "no_blur", "unset")
    hl.dispatch(hl.dsp.focus({ window = target }))
    return true
end

-- One window at a time: the minimise button, the dock's previews and Super+M
local before = {} -- address -> the arrangement it was minimised from
local function rects(id)
    local out = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.workspace and w.workspace.id == id and not w.floating then
            out[addr(w)] = { x = w.at.x, y = w.at.y - bar(), r = w.at.x + w.size.x, b = w.at.y + w.size.y }
        end
    end
    return out
end
local function selector(a) return a:find("^address:") and a or "address:" .. a end

function AetherWindows.hide(target)
    local w = hl.get_window(selector(target))
    if not w or not w.workspace or not w.workspace.id or w.workspace.special or w.pinned then return end
    local a, id = addr(w), w.workspace.id
    if (w.fullscreen or 0) > 0 then hl.dispatch(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = a })) end
    if not w.floating then before[a] = rects(id) elseif not tagged(w, "aether-tiled") then before[a] = nil end
    if not (AetherMotion and AetherMotion.leave(hl.get_window(a), function() stow(a, id) end)) then stow(a, id) end -- aether-motion.lua: to the dock
end

-- A tiled window that comes back alone would fill the screen. It floats where it was instead, until
-- the others are back as well; then all of them are tiled exactly as before.
local function retile(a, id)
    local w, old, now, loose, alone = hl.get_window(a), before[a], {}, {}, true
    before[a] = nil
    local ws = hl.get_workspace(tostring(id))
    if not w or (w.floating and not tagged(w, "aether-tiled")) or not old or not ws or ws.tiled_layout ~= "dwindle" then return end
    for _, x in ipairs(hl.get_windows()) do
        if x.mapped and x.workspace and x.workspace.id == id then
            local b = addr(x)
            if b == a or not x.floating then now[b] = true; if b ~= a then alone = false end
            elseif tagged(x, "aether-tiled") then now[b] = true; loose[#loose + 1] = b end
        end
    end
    local all, more = true, false
    for b in pairs(old) do if not now[b] and hl.get_window(b) then all = false end; if b ~= a then more = true end end
    for b in pairs(now) do if not old[b] then more = false; alone = false end end
    if not all and w.floating then before[a] = old -- floats at its old place already
    elseif not all and alone and old[a] then
        local o = old[a]
        hl.dispatch(hl.dsp.window.float({ action = "enable", window = a }))
        hl.dispatch(hl.dsp.window.resize({ x = o.r - o.x, y = o.b - o.y - bar(), window = a }))
        hl.dispatch(hl.dsp.window.move({ x = o.x, y = o.y + bar(), window = a }))
        tag(a, "aether-tiled", true)
        before[a] = old -- kept, should it be minimised again as it is
    elseif all then
        if w.floating then loose[#loose + 1] = a end
        for _, b in ipairs(loose) do tag(b, "aether-tiled", false); before[b] = nil; hl.dispatch(hl.dsp.window.float({ action = "disable", window = b })) end
        local here = {}
        for b in pairs(old) do if hl.get_window(b) then here[b] = old[b] end end
        if more then AetherWindows.arrange(id, here) end
    end
end

-- Rebuilds a dwindle workspace so that every tiled window is where "boxes" says
function AetherWindows.arrange(id, boxes)
    local list, known = {}, {}
    for a, b in pairs(boxes) do known[selector(a)] = b.x and b or { x = b[1], y = b[2] - bar(), r = b[1] + b[3], b = b[2] + b[4] } end
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.workspace and w.workspace.id == id and not w.floating then
            if not known[addr(w)] then return end -- something new is here: leave it to dwindle
            list[#list + 1] = w
        end
    end
    if #list < 2 then return end
    for a, b in pairs(known) do saved[a] = b end
    for _, w in ipairs(list) do hl.dispatch(hl.dsp.window.move({ workspace = "special:min-" .. id, follow = false, window = addr(w) })) end
    place(id, list)
end

-- The current tiling as shares of the screen, for saving it as a layout
function AetherWindows.zones(id)
    local items = {}
    for a, b in pairs(rects(id)) do items[#items + 1] = { id = a, box = b } end
    local plan, out = #items > 0 and tree(items), {}
    local function walk(t, x, y, w, h)
        if not t.a then out[#out + 1] = { x, y, w, h }; return end
        if t.way == "r" then walk(t.a, x, y, w * t.share, h); walk(t.b, x + w * t.share, y, w * (1 - t.share), h)
        else walk(t.a, x, y, w, h * t.share); walk(t.b, x, y + h * t.share, w, h * (1 - t.share)) end
    end
    if plan then walk(plan, 0, 0, 1, 1) end
    return out
end

-- Moves one window here from wherever it is, minimised or on another workspace
function AetherWindows.bring(target, id)
    local a = selector(target)
    put(a, id); alpha({ a }, 1); prop({ a }, "no_blur", "unset")
end

-- Used by the dock, its previews and the window switcher, so a minimised window comes back
function AetherWindows.focus(target)
    AetherWindows.settle()
    target = selector(target)
    if AetherMotion then AetherMotion.settle((target:gsub("^address:", ""))) end
    local w = hl.get_window(target)
    local id = w and home(w)
    local function bring()
        if id then AetherWindows.bring(target, id); retile(target, id) end
        hl.dispatch(hl.dsp.focus({ window = target }))
    end
    if not (id and AetherMotion and AetherMotion.back(w, bring)) then bring() end
end

-- What is left to do once a fade has played; run early if another swipe begins
local after
function AetherWindows.settle() local f = after; after = nil; if f then f() end end
local function later(ms, f)
    after = f
    hl.timer(function() if after == f then AetherWindows.settle() end end, { timeout = ms, type = "oneshot" })
end

local STUCK = 2000 -- ms without a movement or an end: the swipe was lost, so put the windows back
local quiet = 0 -- time of the last finished swipe
local function swipe(sign, begin)
    local g, travel, side, speed, stamp, beat
    local function watch()
        local mine = {}
        beat = mine
        hl.timer(function()
            if beat ~= mine or not g then return end
            local lost = g; g = nil
            lost.finish(false)
        end, { timeout = STUCK, type = "oneshot" })
    end
    return {
        start = function(e)
            if g then local lost = g; g = nil; lost.finish(false) end
            AetherWindows.settle()
            travel, side, speed, stamp = 0, 0, 0, e.time_ms or 0
            if stamp >= quiet and stamp - quiet < PAUSE then return end
            g = begin()
            if g then watch() end
        end,
        update = function(e)
            local d = sign * e.delta.y
            local dt = math.max(1, e.time_ms - stamp)
            travel, side, stamp = travel + d, side + math.abs(e.delta.x), e.time_ms
            speed = speed * 0.7 + d / dt * 0.3
            if g then g.follow(math.max(0, math.min(1, travel / FADE))); watch() end
        end,
        finish = function(e)
            if not g then return end
            local far = travel / FADE > COMMIT and speed > -FLICK
            local done = not e.cancelled and travel > side and (far or (speed > FLICK and travel > LEAST))
            local now = g; g = nil
            if done then quiet = e.time_ms or stamp end
            now.finish(done)
        end,
    }
end

-- Everything that can be seen, on all displays. An open scratchpad is put away as it is.
local function shown()
    local ids, pads, list = {}, {}, {}
    for _, m in ipairs(hl.get_monitors()) do
        local ws, pad = m.active_workspace, m.active_special_workspace
        if ws and (ws.id or 0) > 0 then ids[ws.id] = true end
        if pad and pad.name and not pad.name:match("^special:min%-") then pads[#pads + 1] = pad.name end
    end
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.workspace and ids[w.workspace.id or 0] then list[#list + 1] = w end
    end
    return list, pads
end

local function hide_all(target)
    local list, pads = shown()
    local boxes = {}
    record(list)
    for _, w in ipairs(list) do
        local a, id = addr(w), w.workspace.id
        used[a] = w.focus_history_id
        boxes[id] = boxes[id] or rects(id)
        if not w.floating then before[a] = boxes[id] elseif not tagged(w, "aether-tiled") then before[a] = nil end
    end
    for _, w in ipairs(hl.get_windows()) do if addr(w) ~= target then tag(addr(w), "aether-last", false) end end
    tag(target, "aether-last", true)
    for _, w in ipairs(list) do
        local a, id = addr(w), w.workspace.id
        if w.pinned then tag(a, "aether-pin", true); hl.dispatch(hl.dsp.window.pin({ window = a })) end
        local now = hl.get_window(a)
        if now and not home(now) then stow(a, id) end -- the others of a group went along with the first
    end
    for _, n in ipairs(pads) do hl.dispatch(hl.dsp.workspace.toggle_special((n:gsub("^special:", "")))) end
    alpha(addresses(list), 0) -- also any window that opened during the fade
end

AetherWindows.down = swipe(1, function()
    local list, pads = shown()
    if #list == 0 and #pads == 0 then return end -- the desktop is there already; the window to bring back stays the same
    local active = hl.get_active_window()
    local target = active and not home(active) and addr(active) or #list > 0 and addr(latest(list)) or nil
    list = addresses(list)
    prop(list, "no_blur", "1")
    return {
        follow = function(p) alpha(list, 1 - p) end,
        finish = function(done)
            alpha(list, done and 0 or 1)
            later(done and 130 or 220, function()
                if done then hide_all(target); return end
                prop(list, "no_blur", "unset")
            end)
        end,
    }
end)

AetherWindows.up = swipe(-1, function()
    local w
    for _, x in ipairs(hl.get_windows()) do if tagged(x, "aether-last") then w = x end end
    if not w then return end
    local a, id, seen = addr(w), home(w), false
    local nothing = function() end
    if not id then -- it was on the scratchpad, which opens again with it
        return { follow = nothing, finish = function(done) if done then tag(a, "aether-last", false); hl.dispatch(hl.dsp.focus({ window = a })) end end }
    end
    for _, m in ipairs(hl.get_monitors()) do if m.active_workspace and m.active_workspace.id == id then seen = true end end
    -- On a workspace that is not on show there is nothing to fade; going there is part of the focus
    if not seen then return { follow = nothing, finish = function(done) if done then AetherWindows.focus(a) end end } end
    prop({ a }, "no_blur", "1"); alpha({ a }, 0)
    local old = before[a]
    hl.dispatch(hl.dsp.window.move({ workspace = tostring(id), follow = false, window = a })) -- the tags stay until it is certain
    retile(a, id)
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top", window = a }))
    return {
        follow = function(p) alpha({ a }, p) end,
        finish = function(done)
            alpha({ a }, done and 1 or 0)
            if done then put(a, id); hl.dispatch(hl.dsp.focus({ window = a })) end
            later(done and 220 or 130, function()
                if done then prop({ a }, "no_blur", "unset"); return end
                local now = hl.get_window(a)
                if not now or home(now) then return end
                before[a] = old
                stow(a, id)
            end)
        end,
    }
end)

-- Volume: every finger movement goes straight to the shell as an event, with no
-- program started. When the shell is off, wpctl does it in 2% steps.
local direct, pending, sent = true, 0, 0
local function flush(now)
    local n = pending > 0 and math.floor(pending / 0.02) or math.ceil(pending / 0.02)
    if n == 0 then return end
    pending, sent = pending - n * 0.02, now
    local set = "wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ " .. math.abs(n) * 2 .. "%" .. (n > 0 and "+" or "-")
    if n > 0 then set = "wpctl set-mute @DEFAULT_AUDIO_SINK@ 0; " .. set end
    hl.exec_cmd("flock \"$XDG_RUNTIME_DIR/aether-volume.lock\" sh -c '" .. set .. "'")
end
AetherWindows.volume = {
    start = function()
        pending, sent = 0, 0
        direct = #hl.get_layers({ namespace = "aether-bar" }) > 0
        if direct then hl.dispatch(hl.dsp.event("aether-volume start")) end
    end,
    update = function(e)
        local d = -e.delta.y / VOLUME
        if direct then hl.dispatch(hl.dsp.event(string.format("aether-volume %.5f", d))); return end
        pending = pending + d
        if e.time_ms - sent >= 40 then flush(e.time_ms) end
    end,
    finish = function(e) if not direct then flush(e.time_ms) end end,
}

-- A reload during a swipe forgets it: no window that is on show may stay faded
do
    local list = {}
    for _, w in ipairs(hl.get_windows()) do if w.mapped and not home(w) then list[#list + 1] = addr(w) end end
    alpha(list, 1); prop(list, "no_blur", "unset")
end

hl.gesture({ fingers = 4, direction = "vertical", action = AetherWindows.volume })
hl.gesture({ fingers = 3, direction = "down",     action = AetherWindows.down })
hl.gesture({ fingers = 3, direction = "up",       action = AetherWindows.up })
