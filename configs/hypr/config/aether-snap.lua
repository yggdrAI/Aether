-- Snap layouts, window buttons and arrangements.
-- Windows float, as on Windows. A snapped window is a floating window placed exactly on its zone,
-- so it can be brought to the front or covered like any other, and snapping one never moves the
-- rest. Snapped windows that touch share their dividers. Tiling (dwindle) only happens on request:
-- AetherSnap.tile, Super+Alt+T. How new windows open is in aether-float.lua.
-- The shell (~/.config/quickshell/aether/snap) draws the menus and calls the AetherSnap functions.

local STATE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/aether-snap-2.lua" -- survives config reloads
local HOVER = 320       -- ms on the maximise button before the layout menu opens
local MIN = 0.12        -- smallest share of the screen a divider can leave
local UNDO = 12         -- arrangements remembered per workspace

AetherSnap = {}
local Z = {}      -- address -> { z = zone as shares of the work area, px = pixels it was given, area, back }
local L = {}      -- workspace id -> zones of the layout last chosen there
local floats = {} -- address -> { x, y, w, h } of a window before it was snapped, maximised or tiled
local undo = {}   -- workspace id -> older arrangements
local grip        -- divider being dragged

local function addr(w) local a = tostring(w.address); return a:sub(1, 2) == "0x" and a or "0x" .. a end
local function sel(a) return "address:" .. a end
local function win(a) return a and a ~= "" and hl.get_window(a:find("^address:") and a or sel(a)) or nil end
local function run(d) hl.dispatch(d) end
local function tell(...) run(hl.dsp.event("aether-snap " .. table.concat({ ... }, " "))) end
local function near(a, b) return math.abs(a - b) < 0.004 end
local function same(p, q) return near(p[1], q[1]) and near(p[2], q[2]) and near(p[3], q[3]) and near(p[4], q[4]) end
local function copy(z) return { z[1], z[2], z[3], z[4] } end
local function key(ws) return ws.id or ws.name end -- named and special workspaces have no number
local function round(v) return math.floor(v + 0.5) end
local function full(z) return z[3] > 0.99 and z[4] > 0.99 end
local function rect(w) return { w.at.x, w.at.y, w.size.x, w.size.y } end

local function dragging()
    local p = hl.plugin.aetherbars
    if p then return p.drag() end
end
local function on(id, test) -- windows of a workspace
    local out = {}
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.workspace and key(w.workspace) == id and (not test or test(w)) then out[#out + 1] = w end
    end
    return out
end
local function tiled(id) return on(id, function(w) return not w.floating end) end

-- ---- state on disk, so a config reload keeps every arrangement
local function dump(v)
    if type(v) == "table" then
        local out = {}
        for k, x in pairs(v) do out[#out + 1] = "[" .. (type(k) == "string" and string.format("%q", k) or k) .. "]=" .. dump(x) end
        return "{" .. table.concat(out, ",") .. "}"
    end
    return type(v) == "string" and string.format("%q", v) or tostring(v)
end
local saving
local function save()
    if saving then return end
    saving = true
    hl.timer(function()
        saving = false
        local f = io.open(STATE .. ".new", "w")
        if not f then return end
        f:write("return " .. dump({ Z = Z, L = L, floats = floats, undo = undo })); f:close()
        os.rename(STATE .. ".new", STATE)
    end, { timeout = 400, type = "oneshot" })
end

-- ---- geometry

-- The part of a monitor that windows may use: without the status bar
function AetherSnap.area(mon)
    local r, k = mon.reserved, mon.scale
    local w, h = mon.width / k, mon.height / k
    if (mon.transform or 0) % 2 == 1 then w, h = h, w end
    return { mon.position.x + r.left, mon.position.y + r.top, w - r.left - r.right, h - r.top - r.bottom }
end
local function pixels(z, a) -- neighbours touch; the faint edge of a window lies on the one beside it
    local x, y = round(a[1] + z[1] * a[3]), round(a[2] + z[2] * a[4])
    return { x, y, round(a[1] + (z[1] + z[3]) * a[3]) - x, round(a[2] + (z[2] + z[4]) * a[4]) - y }
end
local function shape(a, box)
    run(hl.dsp.window.resize({ x = round(box[3]), y = round(box[4]), window = sel(a) }))
    run(hl.dsp.window.move({ x = round(box[1]), y = round(box[2]), window = sel(a) }))
end
AetherSnap.shape = function(a, box) shape(a:gsub("^address:", ""), box) end
local function set_float(a, box)
    run(hl.dsp.window.float({ action = "enable", window = sel(a) }))
    if box then shape(a, box) end
end
local function unmax(w)
    if (w.fullscreen or 0) > 0 then run(hl.dsp.window.fullscreen_state({ internal = 0, client = 0, window = sel(addr(w)) })) end
end
local function inside(w, box) -- a window dragged to the edge was half outside when it was snapped
    local mon = w.workspace and w.workspace.monitor
    if not box or not mon then return box end
    local a, b = AetherSnap.area(mon), copy(box)
    b[1] = math.max(a[1] + 1, math.min(b[1], a[1] + a[3] - b[3] - 1)); b[2] = math.max(a[2] + 1, math.min(b[2], a[2] + a[4] - b[4] - 1))
    return b
end
local function normal(w) -- a sensible free size for a window that never had one
    local a = AetherSnap.area(w.workspace.monitor or hl.get_active_monitor())
    return { a[1] + a[3] * 0.2, a[2] + a[4] * 0.15, a[3] * 0.6, a[4] * 0.7 }
end

-- The snapped state of a window, or nil once it has been moved or resized some other way
local function held(w)
    local a = addr(w)
    local s = Z[a]
    if not s then return end
    if (w.fullscreen or 0) > 0 then return s end
    if w.floating then
        if grip and (grip.who == a or grip.with[a]) then return s end
        local ok = true
        for i, v in ipairs(rect(w)) do if math.abs(v - s.px[i]) > 4 then ok = false end end
        if ok then return s end
    end
    Z[a] = nil
    if w.floating then floats[a] = nil end
end
local function maxed() -- tells the shell which workspaces have a maximised window: the wallpaper rests there
    local out, seen = {}, {}
    for _, w in ipairs(hl.get_windows()) do
        local s = w.mapped and w.workspace and not w.workspace.special and Z[addr(w)]
        if s and full(s.z) and not seen[key(w.workspace)] then seen[key(w.workspace)] = true; out[#out + 1] = tostring(key(w.workspace)) end
    end
    table.sort(out)
    return table.concat(out, ",")
end
local function tags() -- aether-look.lua draws snapped and maximised windows flat
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped then
            local s, has = w.floating and Z[addr(w)], {}
            for _, t in ipairs(w.tags or {}) do has[t:gsub("%*$", "")] = true end
            for t, want in pairs({ ["aether-flat"] = s and not full(s.z) or false, ["aether-full"] = s and full(s.z) or false }) do
                if want ~= (has[t] or false) then run(hl.dsp.window.tag({ tag = (want and "+" or "-") .. t, window = sel(addr(w)) })) end
            end
        end
    end
end
local told
local function report() local now = maxed(); if now ~= told then told = now; tell("max", now == "" and "none" or now) end; tags(); save() end
function AetherSnap.report() told = nil; report() end

local function put_in(w, z)
    local a, area = addr(w), AetherSnap.area(w.workspace.monitor or hl.get_active_monitor())
    local s = held(w)
    unmax(w)
    if not s then floats[a] = w.floating and rect(w) or floats[a] or normal(w) end
    if not w.floating then run(hl.dsp.window.float({ action = "enable", window = sel(a) })) end
    local px = pixels(z, area)
    shape(a, px)
    w = win(a)
    -- some windows have a smallest size: what they really took is what counts from here on
    Z[a] = { z = copy(z), px = w and rect(w) or px, area = area }
end
local function release(w, box)
    local a = addr(w)
    unmax(w)
    set_float(a, box or inside(w, floats[a]) or normal(w))
    Z[a], floats[a] = nil, nil
end
local function group(id) -- snapped windows, not the maximised ones
    return on(id, function(w) local s = held(w); return s and not full(s.z) end)
end
function AetherSnap.free(target) -- the size a window has when it is not snapped; nil if it is not
    local w = win(target)
    return w and (held(w) or not w.floating) and floats[addr(w)] or nil
end
function AetherSnap.snapped(target) local w = win(target); local s = w and held(w); return s and copy(s.z) or nil end

-- The bar, a monitor or its scale changed: snapped windows keep their share of the screen
local function relayout()
    if grip then return end
    for _, w in ipairs(hl.get_windows()) do
        local s = Z[addr(w)]
        if s and w.mapped and w.floating and w.workspace and not w.workspace.special and w.workspace.monitor and (w.fullscreen or 0) == 0 then
            local now, moved = AetherSnap.area(w.workspace.monitor), false
            for i = 1, 4 do if math.abs(now[i] - s.area[i]) > 0.5 then moved = true end end
            if moved then local box = floats[addr(w)]; shape(addr(w), pixels(s.z, now)); s.area, s.px = now, rect(win(addr(w))); floats[addr(w)] = box end
        end
    end
    save()
end
local later
local function settle() -- after Hyprland is done with the change it reports
    if later then return end
    later = true
    hl.timer(function() later = false; relayout(); report() end, { timeout = 60, type = "oneshot" })
end

local function quietly(f) -- the pointer stays where it is
    local warps = hl.get_config("cursor.no_warps")
    hl.config({ cursor = { no_warps = true } })
    local ok, err = pcall(f)
    hl.config({ cursor = { no_warps = warps == true } })
    if not ok then error(err, 0) end
end
local function front(a) run(hl.dsp.focus({ window = sel(a) })); run(hl.dsp.window.alter_zorder({ mode = "top", window = sel(a) })) end

-- ---- remembering and restoring arrangements

local function remember(ws)
    local snap = { wins = {}, zones = L[key(ws)] }
    for _, w in ipairs(on(key(ws))) do
        local a, s = addr(w), held(w)
        snap.wins[a] = { box = rect(w), z = s and copy(s.z), free = floats[a] and copy(floats[a]), tiled = not w.floating or nil }
    end
    local list = undo[key(ws)] or {}
    list[#list + 1] = snap
    if #list > UNDO then table.remove(list, 1) end
    undo[key(ws)] = list
end

-- ---- dividers: resizing a snapped window resizes the ones it touches

local function lines(z) return { z[1], z[2], z[1] + z[3], z[2] + z[4] } end
local function follow(w) -- puts every edge on the lines that moved where the window under the pointer has them now
    local g, a = grip, grip.area
    local r, was = rect(w), lines(g.from)
    local now = { (r[1] - a[1]) / a[3], (r[2] - a[2]) / a[4], (r[1] + r[3] - a[1]) / a[3], (r[2] + r[4] - a[2]) / a[4] }
    local map = {}
    for e = 1, 4 do
        if math.abs(now[e] - was[e]) > 0.002 and was[e] > 0.004 and was[e] < 0.996 then
            local axis, lo, hi = (e - 1) % 2 + 1, 0, 1
            for _, z in pairs(g.zones) do
                local l = lines(z)
                for _, v in ipairs({ l[axis], l[axis + 2] }) do
                    if v < was[e] - 0.004 then lo = math.max(lo, v) elseif v > was[e] + 0.004 then hi = math.min(hi, v) end
                end
            end
            map[#map + 1] = { axis, was[e], math.max(math.min(lo + MIN, was[e]), math.min(math.max(hi - MIN, was[e]), now[e])) }
        end
    end
    local function moved(z)
        local l = lines(z)
        for _, m in ipairs(map) do
            for _, e in ipairs({ m[1], m[1] + 2 }) do if near(lines(z)[e], m[2]) then l[e] = m[3] end end
        end
        return { l[1], l[2], l[3] - l[1], l[4] - l[2] }
    end
    for k, z in pairs(g.zones) do
        local s, n = Z[k], moved(z)
        if s and not same(s.z, n) then
            s.z = n
            if k ~= g.who and win(k) then shape(k, pixels(n, a)); s.px = rect(win(k)) end
        end
    end
    if g.layout then for i, z in ipairs(g.layout) do L[g.ws][i] = moved(z) end end
end
local function still(a, on_) if win(a) then run(hl.dsp.window.set_prop({ prop = "no_anim", value = on_ and "1" or "unset", window = sel(a) })) end end
local function grab(w)
    local s, ws = held(w), w.workspace
    if not s or full(s.z) or not ws.monitor then return end
    local a = addr(w)
    grip = { who = a, ws = key(ws), from = copy(s.z), area = AetherSnap.area(ws.monitor), zones = {}, with = {} }
    for _, o in ipairs(group(key(ws))) do local k = addr(o); grip.zones[k] = copy(Z[k].z); if k ~= a then grip.with[k] = true; still(k, true) end end
    if L[key(ws)] then grip.layout = {}; for i, z in ipairs(L[key(ws)]) do grip.layout[i] = copy(z) end end
end
local function let_go(w)
    local g = grip
    if not g then return end
    if w and addr(w) == g.who then follow(w) end
    grip = nil
    for k in pairs(g.with) do still(k, false) end
    for k in pairs(g.zones) do -- the one that was dragged lines up again too
        local o = win(k)
        if o and Z[k] then local px = pixels(Z[k].z, g.area); shape(k, px); Z[k].px = rect(win(k)) end
    end
    save()
end
local pressed
local function watch() -- while a mouse button is down over a snapped arrangement
    local mode, who = dragging()
    if mode == "resize" then
        local w = win(who)
        if w and not grip then grab(w) end
        if w and grip and grip.who == addr(w) then follow(w) end
        pressed = 0
    else pressed = pressed + 1 end
    if pressed > (grip and 1 or 12) then pressed = nil; if grip then let_go(win(grip.who)) end return end
    hl.timer(watch, { timeout = 16, type = "oneshot" })
end
local function press() if not pressed and next(Z) then pressed = 0; watch() end end

-- ---- zones

local function neighbours(w) -- zones the other windows are snapped to
    local st = { zones = {} }
    for _, o in ipairs(group(key(w.workspace))) do
        if addr(o) ~= addr(w) then st.zones[#st.zones + 1] = copy(Z[addr(o)].z) end
    end
    return st
end
local function halves(name, st) -- vertical or horizontal pair, keeping the divider where it was
    local cut, axis = 0.5, (name == "left" or name == "right") and 1 or 2
    if #st.zones > 0 then
        local z = st.zones[1]
        local all = true
        for _, q in ipairs(st.zones) do
            local e = q[axis] > 0.004 and q[axis] or q[axis] + q[axis + 2]
            if not near(e, z[axis] > 0.004 and z[axis] or z[axis] + z[axis + 2]) then all = false end
        end
        local e = z[axis] > 0.004 and z[axis] or z[axis] + z[axis + 2]
        if all and e < 0.996 then cut = e end
    end
    return cut
end

local function zones_for(name, w)
    local st = neighbours(w)
    if name == "top" or name == "bottom" then
        local c = halves(name, st)
        return { { 0, 0, 1, c }, { 0, c, 1, 1 - c } }, name == "top" and 1 or 2
    end
    local c = halves("left", st)
    local side = (name == "left" or name == "tl" or name == "bl") and "l" or "r"
    -- windows already stacked on the other side stay stacked
    local other, x0 = {}, side == "l" and c or 0
    for _, z in ipairs(st.zones) do
        if near(z[1], x0) and near(z[1] + z[3], side == "l" and 1 or c) then other[#other + 1] = { z[1], z[2], z[3], z[4] } end
    end
    local tall = 0
    for _, z in ipairs(other) do tall = tall + z[4] end
    if not near(tall, 1) then other = { { x0, 0, side == "l" and 1 - c or c, 1 } } end
    local x, w = side == "l" and 0 or c, side == "l" and c or 1 - c
    local zones
    if name == "left" or name == "right" then zones = { { x, 0, w, 1 } }
    elseif name == "tl" or name == "tr" then zones = { { x, 0, w, 0.5 }, { x, 0.5, w, 0.5 } }
    else zones = { { x, 0.5, w, 0.5 }, { x, 0, w, 0.5 } } end
    for _, z in ipairs(other) do zones[#zones + 1] = z end
    return zones, 1
end

-- What part of the screen a snapped window has: left, tl, top, max ... or nil
local function where(w)
    if (w.fullscreen or 0) > 0 then return "max" end
    local s = held(w)
    local z = s and s.z
    if not z then return end
    if full(z) then return "max" end
    local l, t, r, b = z[1] < 0.01, z[2] < 0.01, z[1] + z[3] > 0.99, z[2] + z[4] > 0.99
    if t and b then return l and "left" or r and "right" or nil end
    if l and r then return t and "top" or b and "bottom" or nil end
    if not (t or b) or not (l or r) then return end
    return (t and "t" or "b") .. (l and "l" or "r")
end

-- Offers the other windows for the zones that are still empty
local function assist(ws)
    local zones = L[key(ws)]
    if not zones or not ws.monitor or not ws.id then return end
    local a, free, inside, used = AetherSnap.area(ws.monitor), {}, {}, {}
    for _, w in ipairs(group(key(ws))) do
        for i, z in ipairs(zones) do if same(Z[addr(w)].z, z) then used[i] = true; inside[#inside + 1] = addr(w):sub(3) end end
    end
    for i, z in ipairs(zones) do
        if not used[i] then free[#free + 1] = string.format("%d:%.0f,%.0f,%.0f,%.0f", i, a[1] + z[1] * a[3], a[2] + z[2] * a[4], z[3] * a[3], z[4] * a[4]) end
    end
    if #free > 0 then tell("assist", ws.id, ws.monitor.name, table.concat(free, ";"), table.concat(inside, ",")) else tell("assist-done") end
end
local function assist_soon(ws) hl.timer(function() assist(ws) end, { timeout = 30, type = "oneshot" }) end

-- ---- what the shell, buttons and shortcuts call

-- Puts a window (default: the focused one) into zone number i of a layout. No other window moves.
function AetherSnap.apply(target, zones, i, no_assist)
    local w = win(target) or hl.get_active_window()
    if not w or not w.workspace or w.pinned or not zones[i] then return end
    if w.workspace.special then
        AetherWindows.focus(sel(addr(w)))
        w = win(addr(w))
        if not w or w.workspace.special then return end
    end
    local ws, a = w.workspace, addr(w)
    quietly(function()
        remember(ws)
        L[key(ws)] = {}
        for k, z in ipairs(zones) do L[key(ws)][k] = copy(z) end
        put_in(w, zones[i])
        front(a)
    end)
    report()
    if not no_assist then assist_soon(ws) end
end

-- Puts every window of the workspace into a layout, the focused one first
function AetherSnap.arrange(zones)
    local ws = hl.get_active_workspace()
    if not ws or not ws.monitor then return end
    local list = on(key(ws), function(w) return not w.pinned and not (AetherPlace and AetherPlace.dialog(addr(w))) end)
    if #list == 0 then return end
    table.sort(list, function(p, q) return p.focus_history_id < q.focus_history_id end)
    quietly(function()
        remember(ws)
        L[key(ws)] = {}
        for k, z in ipairs(zones) do L[key(ws)][k] = copy(z) end
        local a, taken = AetherSnap.area(ws.monitor), {}
        for n, w in ipairs(list) do -- each to the nearest zone still free
            local best, score = nil, nil
            for i, z in ipairs(zones) do
                if not taken[i] then
                    local dx, dy = (w.at.x + w.size.x / 2 - a[1]) / a[3] - z[1] - z[3] / 2, (w.at.y + w.size.y / 2 - a[2]) / a[4] - z[2] - z[4] / 2
                    local d = dx * dx + dy * dy - z[3] * z[4] * (n == 1 and 0.6 or 0.05)
                    if not score or d < score then best, score = i, d end
                end
            end
            if best then taken[best] = true; put_in(w, zones[best]) end
        end
        front(addr(list[1]))
    end)
    report(); assist_soon(ws)
end

function AetherSnap.maximize(target, want)
    local w = win(target) or hl.get_active_window()
    if not w or not w.workspace or w.pinned then return end
    local a, s = addr(w), held(w)
    local is = (w.fullscreen or 0) == 1 or s ~= nil and full(s.z)
    if want == nil then want = not is end
    if want == is then front(a) return end
    quietly(function()
        if not w.floating then -- tiled by hand: Hyprland's own, so it falls back into its tile
            run(hl.dsp.focus({ window = sel(a) }))
            run(hl.dsp.window.fullscreen({ mode = "maximized", action = want and "set" or "unset", window = sel(a) }))
        elseif want then
            local back = s and copy(s.z)
            put_in(w, { 0, 0, 1, 1 }); Z[a].back = back; front(a)
        else
            unmax(w)
            if s and s.back then put_in(w, s.back) elseif s then release(w) end
            front(a)
        end
    end)
    report()
end

function AetherSnap.snap(target, name)
    local w = win(target) or hl.get_active_window()
    if not w or not w.workspace then return end
    if name == "max" then return AetherSnap.maximize(target, true) end
    local zones, i = zones_for(name, w)
    AetherSnap.apply(addr(w), zones, i)
end

-- Super+Alt+arrows, stepping between halves, quarters and maximised as on Windows
local STEPS = {
    none = { l = "left", r = "right", u = "max", d = "bottom" },
    left = { l = "left", r = "right", u = "tl", d = "bl" }, right = { l = "left", r = "right", u = "tr", d = "br" },
    top = { l = "tl", r = "tr", u = "max", d = "bottom" }, bottom = { l = "bl", r = "br", u = "top", d = "bottom" },
    tl = { l = "tl", r = "tr", u = "max", d = "left" }, tr = { l = "tl", r = "tr", u = "max", d = "right" },
    bl = { l = "bl", r = "br", u = "left", d = "bl" }, br = { l = "bl", r = "br", u = "right", d = "br" },
    max = { l = "left", r = "right", u = "max", d = "restore" },
}
function AetherSnap.step(d)
    local w = hl.get_active_window()
    if not w or not w.workspace then return end
    local to = (STEPS[where(w) or "none"] or STEPS.none)[d]
    if to == "restore" then AetherSnap.maximize(nil, false) else AetherSnap.snap(nil, to) end
end

-- Another window for an empty zone, from any workspace, minimised or not
function AetherSnap.fill(target, id, i)
    local w, ws = win(target), hl.get_workspace(tostring(id))
    local z = ws and L[key(ws)] and L[key(ws)][i]
    if not w or not z then return end
    quietly(function()
        if w.workspace.id ~= ws.id then unmax(w); AetherWindows.bring(addr(w), ws.id); w = win(addr(w)) end
        put_in(w, z); front(addr(w))
    end)
    report(); assist_soon(ws)
end

-- Every window of the workspace free again, at the size it had before it was snapped or tiled
function AetherSnap.auto()
    local ws = hl.get_active_workspace()
    if not ws then return end
    local focus = hl.get_active_window()
    quietly(function()
        remember(ws)
        for _, w in ipairs(on(key(ws))) do if held(w) or not w.floating then release(w) end end
        L[key(ws)] = nil
        if focus then front(addr(focus)) end
    end)
    tell("assist-done"); report()
end

-- Tiles the windows that are here now; a second time frees them. Windows opened later float.
function AetherSnap.tile(want)
    local ws = hl.get_active_workspace()
    if not ws then return end
    if want ~= true and #tiled(key(ws)) > 0 then return AetherSnap.auto() end
    local list = on(key(ws), function(w) return w.floating and not w.pinned and not (AetherPlace and AetherPlace.dialog(addr(w))) end)
    if #list == 0 then return end
    local focus = hl.get_active_window()
    table.sort(list, function(p, q) if p.at.x ~= q.at.x then return p.at.x < q.at.x end return p.at.y < q.at.y end)
    quietly(function()
        remember(ws)
        for _, w in ipairs(list) do
            local a = addr(w)
            unmax(w)
            if not held(w) then floats[a] = rect(w) end
            Z[a] = nil
            run(hl.dsp.window.float({ action = "disable", window = sel(a) }))
        end
        L[key(ws)] = nil
        if focus then run(hl.dsp.focus({ window = sel(addr(focus)) })) end
    end)
    report()
end

-- The arrangement before the last change on this workspace
function AetherSnap.undo()
    local ws = hl.get_active_workspace()
    local list = ws and undo[key(ws)]
    if not list or #list == 0 then return end
    local snap, tiles = table.remove(list), {}
    local focus = hl.get_active_window()
    quietly(function()
        for _, w in ipairs(on(key(ws))) do
            local a = addr(w)
            local old = snap.wins[a]
            if old then
                unmax(w)
                if old.tiled then
                    tiles[a] = old.box
                    if w.floating then run(hl.dsp.window.float({ action = "disable", window = sel(a) })) end
                    Z[a], floats[a] = nil, old.free
                elseif old.z then put_in(w, old.z); floats[a] = old.free or floats[a]
                else set_float(a, inside(w, old.box)); Z[a], floats[a] = nil, nil end
            end
        end
        L[key(ws)] = snap.zones
        if next(tiles) and ws.id then AetherWindows.arrange(ws.id, tiles) end
        if focus then front(addr(focus)) end
    end)
    report()
end

-- Sends the current arrangement to the shell, which keeps it as a custom layout
function AetherSnap.export()
    local ws = hl.get_active_workspace()
    if not ws then return end
    local zones = {}
    for _, w in ipairs(group(key(ws))) do
        local z, new = Z[addr(w)].z, true
        for _, o in ipairs(zones) do if same(o, z) then new = false end end
        if new then zones[#zones + 1] = z end
    end
    local room = 0
    for _, z in ipairs(zones) do room = room + z[3] * z[4] end
    if L[key(ws)] and (#zones == 0 or room < 0.98) then zones = L[key(ws)] end
    if #zones == 0 then zones = ws.id and AetherWindows.zones(ws.id) end
    local out = {}
    for i, z in ipairs(zones or {}) do out[i] = string.format("%.4f,%.4f,%.4f,%.4f", z[1], z[2], z[3], z[4]) end
    if #out > 0 then tell("save", table.concat(out, ";")) end
end

function AetherSnap.menu() -- keyboard: opens the selector for the focused window
    local w = hl.get_active_window()
    if w then tell("menu", addr(w), "keys") end
end

-- ---- title bar plugin (~/.local/share/aether-bars)

local PLUGIN = os.getenv("HOME") .. "/.local/share/aether-bars/aetherbars.so"
-- Built for exactly this Hyprland? The build writes the commit next to it.
local stamp = io.open(PLUGIN .. ".version")
local built = stamp and stamp:read("l")
if stamp then stamp:close() end
local running = (os.getenv("HYPRLAND_INSTANCE_SIGNATURE") or ""):match("^(%x+)_")
if built and built == running then hl.plugin.load(PLUGIN) end

if hl.plugin.aetherbars then
    AetherTheme.load() -- its colours can only be set once it is there
    local hover
    hl.on("aetherbars.button", function(w, name)
        if not w then return end
        hover = nil; tell("unhover")
        if name == "close" then run(hl.dsp.window.close({ window = sel(addr(w)) }))
        elseif name == "minimize" then AetherWindows.hide(addr(w))
        else AetherSnap.maximize(addr(w)) end
    end)
    hl.on("aetherbars.hover", function(w, on, x, y)
        local token = on and {} or nil
        hover = token
        if not on then tell("unhover"); return end
        local a = addr(w)
        hl.timer(function() if hover == token and win(a) then tell("menu", a, math.floor(x), math.floor(y)) end end, { timeout = HOVER, type = "oneshot" })
    end)
    hl.on("aetherbars.zone", function(w, zone) tell("zone", zone == "" and "none" or zone) end)
    local sized
    hl.on("aetherbars.grab", function(w, what)
        if what == "resize" then
            if w and w.floating and not sized then sized = { addr(w), rect(w) } end
            press(); return
        end
        local a = w and addr(w) -- pulled away: its own size again, under the pointer, while it is still held
        local s, c = a and Z[a], hl.get_cursor_pos()
        if not s or not c or not w.floating or not w.workspace or w.workspace.special or (w.fullscreen or 0) > 0 then return end
        local at, size, f = { w.at.x, w.at.y }, { w.size.x, w.size.y }, copy(floats[a] or normal(w))
        local x = c.x - f[3] * math.max(0, math.min(1, (c.x - at[1]) / size[1]))
        local y = c.y - math.min(f[4] - 10, math.max(0, c.y - at[2]))
        shape(a, s.px); remember(w.workspace) -- undo puts it back where it was
        release(w, { x, y, f[3], f[4] })
        report()
    end)
    hl.on("aetherbars.drop", function(w, zone)
        if zone == "resize" and sized and w and addr(w) == sized[1] and w.floating and not Z[sized[1]] then
            local old, now = sized[2], rect(w) -- not down to nothing. (The min_size property would do it, but unsetting that kills Hyprland 0.57.2)
            local least, small = { math.min(old[3], 200), math.min(old[4], 120) }, false
            for i = 1, 2 do
                if now[i + 2] < least[i] - 1 then
                    if math.abs(now[i] - old[i]) > 1 then now[i] = old[i] + old[i + 2] - least[i] end -- the other side stays
                    now[i + 2], small = least[i], true
                end
            end
            if small then shape(sized[1], now) end
        end
        sized = nil
        if zone == "resize" then let_go(w); return end
        tell("zone", "none")
        if not w or not w.workspace or w.workspace.special then return end
        local a, name = addr(w), zone:match("^(%S+)")
        local s, c = Z[a], hl.get_cursor_pos()
        if name then -- from one zone straight to another: it keeps its free size, and undo knows the old zone
            if s and floats[a] and w.floating and (w.fullscreen or 0) == 0 then shape(a, s.px) end
            AetherSnap.snap(a, name); return
        end
        if not s or not c or not w.floating or (w.fullscreen or 0) > 0 then return end
        if math.abs(w.at.x - s.px[1]) < 5 and math.abs(w.at.y - s.px[2]) < 5 then return end
        local f = floats[a] or normal(w) -- pulled free: its own size again, still under the pointer
        local x = c.x - f[3] * math.max(0, math.min(1, (c.x - w.at.x) / w.size.x))
        local y = c.y - math.min(f[4] - 10, math.max(0, c.y - w.at.y))
        quietly(function() release(w, { x, math.max(AetherSnap.area(w.workspace.monitor)[2] + 1, y), f[3], f[4] }) end)
        report()
    end)
    -- GNOME apps leave room for the buttons but do not show their own (~/.config/gtk-4.0/gtk.css),
    -- so these go in the gap, lined up with the taller header. Their dialogs have their own close button.
    hl.window_rule({
        match = { class = "^(org\\.gnome\\..*|org\\.freedesktop\\..*|org\\.pulseaudio\\..*|nautilus|gedit|gnome-[a-z-]+)$" },
        ["aetherbars:no_bar"] = "dialogs", ["aetherbars:top"] = "7", ["aetherbars:drag"] = "0", -- they have a title bar to drag
    })
    hl.window_rule({ match = { class = "^(xdg-desktop-portal-gtk|zenity|org\\.gnome\\.Zenity)$" }, ["aetherbars:no_bar"] = "1" })
    -- Toolbars and menus right at the top: dragging there moves the window, but two quick clicks belong to the app
    hl.window_rule({ match = { class = "^(org\\.kde\\..*|vlc|aether-.*|aether-keys)$" }, ["aetherbars:drag"] = "move" })
    -- Windows that draw themselves completely, or are not really windows
    hl.window_rule({ match = { class = "^(steam_app.*|gamescope|hyprland-share-picker|mpvpaper)$" }, ["aetherbars:no_bar"] = "1" })
    -- Browsers and Electron editors draw their own in the tab strip, but minimise and maximise do
    -- nothing there. "cover" paints over them in the strip's colour and puts these in their place.
    hl.window_rule({ match = { class = "^(brave-.*)$" }, ["aetherbars:no_bar"] = "cover", ["aetherbars:top"] = "4" })
    hl.window_rule({ match = { class = "^(code-oss)$" }, ["aetherbars:no_bar"] = "cover", ["aetherbars:top"] = "1" })
    hl.window_rule({ match = { title = "^([Pp]icture[-\\s]?[Ii]n[-\\s]?[Pp]icture)(.*)$" }, ["aetherbars:no_bar"] = "1" })
    hl.window_rule({ match = { class = "^$", title = "^$" }, ["aetherbars:no_bar"] = "1" })
end

-- ---- housekeeping

hl.on("window.minimize", function(w, on_) -- the app's own button, or a taskbar
    if w then if on_ then AetherWindows.hide(addr(w)) else AetherWindows.focus(sel(addr(w))) end end
end)
hl.on("window.close", function(w)
    if not w then return end
    local a, id = addr(w), w.workspace and key(w.workspace)
    if AetherPlace then pcall(AetherPlace.closing, w) end -- while its free size is still known
    Z[a], floats[a] = nil, nil
    if not id then return end
    hl.timer(function() if #group(id) == 0 then L[id] = nil end; report() end, { timeout = 50, type = "oneshot" })
end)
for _, e in ipairs({ "window.move_to_workspace", "workspace.move_to_monitor", "monitor.layout_changed", "monitor.removed", "layer.opened", "layer.closed" }) do
    hl.on(e, function() if next(Z) or told ~= "" then settle() end end)
end

local f = loadfile(STATE)
local ok, old = pcall(f or function() end)
if ok and type(old) == "table" then Z, L, floats, undo = old.Z or {}, old.L or {}, old.floats or {}, old.undo or {} end
hl.timer(function()
    for a in pairs(Z) do if not win(a) then Z[a] = nil end end
    for a in pairs(floats) do if not win(a) then floats[a] = nil end end
    AetherSnap.report()
    -- Set after Aether Keys has made its list: this is not a shortcut, it only notices a resize beginning
    for _, b in ipairs({ "mouse:272", "mouse:273" }) do hl.bind(b, press, { non_consuming = true, ignore_mods = true, transparent = true }) end
end, { timeout = 10, type = "oneshot" })

-- ---- shortcuts
hl.bind("SUPER + Z", AetherSnap.menu)
hl.bind("SUPER + M", function() local w = hl.get_active_window(); if w then AetherWindows.hide(addr(w)) end end)
hl.bind("SUPER + ALT + Left",  function() AetherSnap.step("l") end)
hl.bind("SUPER + ALT + Right", function() AetherSnap.step("r") end)
hl.bind("SUPER + ALT + Up",    function() AetherSnap.step("u") end)
hl.bind("SUPER + ALT + Down",  function() AetherSnap.step("d") end)
hl.bind("SUPER + ALT + Z",     AetherSnap.undo)
hl.bind("SUPER + ALT + D",     AetherSnap.auto)
hl.bind("SUPER + ALT + T",     function() AetherSnap.tile() end)
hl.unbind("SUPER + D") -- same key, same job; a maximised window can now go behind others
hl.bind("SUPER + D", function() AetherSnap.maximize() end)
