-- How new windows open: floating, at a sensible size, near the middle of the screen, never exactly
-- on top of another one. Nothing that is already open moves. Tiling is only ever done by hand
-- (aether-snap.lua). Settings: Wallpapers > Windows, saved in ~/.config/aether-shell/windows.json.

local HOME = os.getenv("HOME")
local FILE = HOME .. "/.config/aether-shell/windows.json"
local SIZES = (os.getenv("XDG_STATE_HOME") or HOME .. "/.local/state") .. "/aether-windows.lua" -- sizes you gave to apps
local EDGE = 12 -- px a new window keeps from the edges of the screen

-- These say themselves where they open (windowrules.lua); they are only kept inside the screen
local OWN = { "^org%.kde%.dolphin$" }
-- Games and overlays: untouched
local GAMES = "^(steam_app.*|gamescope|hyprland-share-picker|mpvpaper)$"
local TERMINALS = "^(kitty|ghostty|com\\.mitchellh\\.ghostty|[Kk]onsole|org\\.kde\\.konsole|Alacritty|foot|gnome-terminal|xfce[0-9]?-terminal)$"

AetherPlace = {}
local c = {}          -- settings
local sizes = {}      -- class -> { w, h }
local given = {}      -- address -> the size it opened with
local dialogs = {}    -- address -> address of the window it belongs to
local quiet = false

local function addr(w) local a = tostring(w.address); return a:sub(1, 2) == "0x" and a or "0x" .. a end
local function sel(a) return "address:" .. a end
local function run(d) hl.dispatch(d) end
local function clamp(v, lo, hi) return math.max(lo, math.min(math.max(lo, hi), v)) end
local function list(s) -- "firefox, org.gnome.Maps" -> a set of classes
    local out = {}
    for part in tostring(s or ""):gmatch("[^,]+") do local n = part:match("^%s*(.-)%s*$"); if n ~= "" then out[#out + 1] = n end end
    return out
end
local function has(names, class) for _, n in ipairs(names) do if n:lower() == (class or ""):lower() then return true end end return false end

-- ---- settings: one flat JSON object
local base = { open = "float", place = "centre", width = 60, height = 70, step = 34, remember = true, click = true, tile = "", max = "" }
local rules = {}
local function rule(name, spec) spec.name = name; rules[name] = hl.window_rule(spec); return rules[name] end
function AetherPlace.load()
    c = {}
    for k, v in pairs(base) do c[k] = v end
    local f = io.open(FILE)
    if f then
        local s = f:read("a"); f:close()
        for k, v in pairs(base) do
            local raw
            if type(v) == "string" then raw = s:match('"' .. k .. '"%s*:%s*"([^"]*)"')
            elseif type(v) == "number" then raw = tonumber(s:match('"' .. k .. '"%s*:%s*(-?[%d.]+)'))
            else local b = s:match('"' .. k .. '"%s*:%s*(%a+)'); if b == "true" then raw = true elseif b == "false" then raw = false end end
            if raw ~= nil then c[k] = raw end
        end
    end
    c.width, c.height, c.step = clamp(c.width, 25, 95), clamp(c.height, 25, 95), clamp(c.step, 0, 80)
    c.tiles, c.maxes = list(c.tile), list(c.max)
    rule("aether-float", { match = { class = "negative:" .. GAMES }, float = true }):set_enabled(c.open ~= "tile")
    local names = {}
    for i, n in ipairs(c.tiles) do names[i] = n:gsub("[%.%+%*%?%(%)%[%]%{%}%^%$|\\]", "\\%0") end
    rule("aether-float-not", { match = { class = "(?i)^(" .. (#names > 0 and table.concat(names, "|") or "aether-nothing") .. ")$" }, float = false })
    -- Terminals have no size of their own, and would first draw themselves at the size of the screen
    local t = sizes.kitty or {}
    rule("aether-float-terminal", { match = { class = TERMINALS }, size = { t[1] or string.format("monitor_w*%.2f", c.width / 100), t[2] or string.format("monitor_h*%.2f", c.height / 100) } })
    -- Click to focus, as on Windows; 1 is Hyprland's own way, where the pointer passing over is enough
    hl.config({ input = { follow_mouse = c.click and 2 or 1, float_switch_override_focus = c.click and 0 or 1 }, misc = { enable_swallow = false } })
end

-- ---- sizes you gave to an app are used the next time
local saving
local function save()
    if saving then return end
    saving = true
    hl.timer(function()
        saving = false
        local out = {}
        for k, v in pairs(sizes) do out[#out + 1] = string.format("[%q]={%d,%d}", k, v[1], v[2]) end
        table.sort(out)
        local f = io.open(SIZES .. ".new", "w")
        if f then f:write("return {", table.concat(out, ","), "}\n"); f:close(); os.rename(SIZES .. ".new", SIZES) end
    end, { timeout = 500, type = "oneshot" })
end
function AetherPlace.forget() sizes = {}; save(); AetherPlace.load() end

-- ---- placing

function AetherPlace.dialog(a) return dialogs[a:gsub("^address:", "")] ~= nil end

local function matches(names, class) for _, p in ipairs(names) do if (class or ""):find(p) then return true end end return false end
local function neighbours(w) -- the other windows on show here, the last used one first
    local out = {}
    for _, o in ipairs(hl.get_windows()) do
        if o.mapped and addr(o) ~= addr(w) and o.workspace and o.workspace.name == w.workspace.name and not o.pinned then out[#out + 1] = o end
    end
    table.sort(out, function(p, q) return p.focus_history_id < q.focus_history_id end)
    return out
end
local function covers(x, y, ww, h, o) -- share of window o that this rectangle hides
    local ix = math.min(x + ww, o.at.x + o.size.x) - math.max(x, o.at.x)
    local iy = math.min(y + h, o.at.y + o.size.y) - math.max(y, o.at.y)
    return ix > 0 and iy > 0 and ix * iy / math.max(1, o.size.x * o.size.y) or 0
end

local function spot(ww, h, a, others)
    local lx, ly, hx, hy = a[1] + EDGE, a[2] + EDGE, a[1] + a[3] - ww - EDGE, a[2] + a[4] - h - EDGE
    local cx, cy = a[1] + (a[3] - ww) / 2, a[2] + (a[4] - h) / 2
    if c.place == "pointer" then
        local p = hl.get_cursor_pos()
        if p then cx, cy = p.x - ww / 2, p.y - math.min(40, h / 2) end
    end
    cx, cy = clamp(cx, lx, hx), clamp(cy, ly, hy)
    if c.place == "exact" then return cx, cy end
    local last = others[1]
    if last and ((last.fullscreen or 0) > 0 or last.size.x > a[3] * 0.9 and last.size.y > a[4] * 0.9) then last = nil end
    local best, bx, by
    local function try(x, y, cost)
        x, y = clamp(x, lx, hx), clamp(y, ly, hy)
        local bad = cost + (math.abs(x - cx) + math.abs(y - cy)) * 0.1
        for _, o in ipairs(others) do
            local dl, dt, dr = math.abs(x - o.at.x), math.abs(y - o.at.y), math.abs(x + ww - o.at.x - o.size.x)
            if dt < 20 and (dl < 20 or dr < 20) then bad = bad + 1000 end -- the same corner: one would hide the other's buttons
        end
        if last then local hid = covers(x, y, ww, h, last); if hid > 0.985 then bad = bad + 400 end end
        if not best or bad < best then best, bx, by = bad, x, y end
    end
    try(cx, cy, 0)
    if c.step > 0 then
        for k = 1, 9 do
            try(cx + k * c.step, cy + k * c.step, k); try(cx - k * c.step, cy - k * c.step, k + 2)
            try(cx + k * c.step, cy - k * c.step, k + 4); try(cx - k * c.step, cy + k * c.step, k + 5)
        end
        if last then -- beside the last one, if there is room
            local mid = last.at.y + (last.size.y - h) / 2
            try(last.at.x + last.size.x + 10, mid, 20); try(last.at.x - ww - 10, mid, 20)
        end
        try(lx, cy, 30); try(hx, cy, 30)
    end
    return bx, by
end

-- The size and place for a window that just opened; nil leaves it as it is
local function plan(w)
    local class = w.initial_class ~= "" and w.initial_class or w.class
    local a, others, a_ = AetherSnap.area(w.workspace.monitor), neighbours(w), addr(w)
    local ww, h = w.size.x, w.size.y
    local most_w, most_h = a[3] - 2 * EDGE, a[4] - 2 * EDGE
    -- A smaller window of a program that already has one here: a dialog, which goes over its owner
    for _, o in ipairs(others) do
        if o.pid == w.pid and w.pid > 0 and not dialogs[addr(o)] and ww * h < o.size.x * o.size.y * 0.7 then dialogs[a_] = addr(o); break end
    end
    if dialogs[a_] then
        local o = hl.get_window(sel(dialogs[a_]))
        ww, h = math.min(ww, most_w), math.min(h, most_h)
        return { clamp(o.at.x + (o.size.x - ww) / 2, a[1] + EDGE, a[1] + a[3] - ww - EDGE), clamp(o.at.y + (o.size.y - h) / 2, a[2] + EDGE, a[2] + a[4] - h - EDGE), ww, h }
    end
    local mine = c.remember and sizes[class]
    if mine then ww, h = mine[1], mine[2]
    elseif ww >= a[3] * 0.92 and h >= a[4] * 0.92 then ww, h = a[3] * c.width / 100, a[4] * c.height / 100 end -- asked for nothing, or for everything
    ww, h = math.floor(math.min(ww, most_w)), math.floor(math.min(h, most_h))
    if matches(OWN, class) then
        return { clamp(w.at.x, a[1] + EDGE, a[1] + a[3] - ww - EDGE), clamp(w.at.y, a[2] + EDGE, a[2] + a[4] - h - EDGE), ww, h }
    end
    local x, y = spot(ww, h, a, others)
    return { x, y, ww, h }
end

local function put(a, box, k) -- k: scale around the middle
    k = k or 1
    AetherSnap.shape(a, { box[1] + box[3] * (1 - k) / 2, box[2] + box[4] * (1 - k) / 2, box[3] * k, box[4] * k })
end

hl.on("window.open", function(w)
    if not w or not w.mapped or not w.floating or w.pinned or not w.workspace or not w.workspace.monitor then return end
    if (w.fullscreen or 0) > 0 or w.class == "" and w.title == "" then return end
    if w.workspace.name:find("^special:min%-") or w.workspace.name == "gaming" then return end
    local ok, box = pcall(plan, w)
    if not ok then print("aether-float: " .. tostring(box)) return end
    local a = addr(w)
    for i = 1, 4 do box[i] = math.floor(box[i] + 0.5) end
    if math.abs(box[1] - w.at.x) + math.abs(box[2] - w.at.y) + math.abs(box[3] - w.size.x) + math.abs(box[4] - w.size.y) > 3 then
        -- Without this it would be seen flying from where Hyprland first put it
        local function prop(v) run(hl.dsp.window.set_prop({ prop = "no_anim", value = v, window = sel(a) })) end
        prop("1"); put(a, box, 0.94); prop("unset"); put(a, box)
    end
    given[a] = { w.size.x, w.size.y }
    if not dialogs[a] and has(c.maxes, w.initial_class) then AetherSnap.maximize(a, true) end
end)

function AetherPlace.closing(w) -- called by aether-snap.lua
    local a, class = addr(w), w.initial_class
    local was = given[a]
    if was and class ~= "" and c.remember and not dialogs[a] and w.floating and (w.fullscreen or 0) == 0 then
        local free = AetherSnap.free(a)
        local ww, h = free and free[3] or w.size.x, free and free[4] or w.size.y
        if math.abs(ww - was[1]) > 8 or math.abs(h - was[2]) > 8 then
            sizes[class] = { math.floor(ww), math.floor(h) }; save()
            if class == "kitty" then hl.timer(AetherPlace.load, { timeout = 20, type = "oneshot" }) end
        end
    end
    given[a], dialogs[a] = nil, nil
    for k, o in pairs(dialogs) do if o == a then dialogs[k] = nil end end
end

-- The window you use is in front, its dialogs in front of it
hl.on("window.active", function(w)
    if quiet or not w or not w.mapped or not w.floating or (w.fullscreen or 0) > 0 then return end
    quiet = true
    pcall(function()
        run(hl.dsp.window.alter_zorder({ mode = "top", window = sel(addr(w)) }))
        for d, o in pairs(dialogs) do if o == addr(w) and hl.get_window(sel(d)) then run(hl.dsp.window.alter_zorder({ mode = "top", window = sel(d) })) end end
    end)
    quiet = false
end)

local ok, old = pcall(loadfile(SIZES) or function() end)
if ok and type(old) == "table" then for k, v in pairs(old) do if type(v) == "table" and tonumber(v[1]) and tonumber(v[2]) then sizes[k] = v end end end
AetherPlace.load()
hl.timer(function() -- after a reload: what is open now is the starting point
    for _, w in ipairs(hl.get_windows()) do
        if w.mapped and w.floating and not given[addr(w)] then local f = AetherSnap.free(addr(w)); given[addr(w)] = f and { f[3], f[4] } or { w.size.x, w.size.y } end
    end
end, { timeout = 30, type = "oneshot" })
