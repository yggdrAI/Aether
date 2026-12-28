-- Keystation, the shortcut manager. hyprland.lua loads this file first and calls Keystation.start() last.
--   While the other files load, it notes every shortcut they set: its action, options, file and line.
--   Then it puts your changes on top, from ~/.config/keystation/changes.lua. The other files are never edited.
-- Without Keystation: remove the two lines in hyprland.lua, or choose the Default profile.
local K = { version = 1, problems = {}, gestures = {}, broken = {} }
local home = os.getenv("HOME")
local FILE = os.getenv("KEYSTATION_CHANGES") or home .. "/.config/keystation/changes.lua"
local seen, live, made = {}, {}, {}
local notes = setmetatable({}, { __mode = "k" }) -- action -> how it was written
local real, dsp = { bind = hl.bind, gesture = hl.gesture }, {}

local function get(h, key) local ok, v = pcall(function() return h[key] end); if ok then return v end end
local function caller() -- the config line that is running, not this file
    for level = 3, 14 do
        local i = debug.getinfo(level, "Sl")
        if not i then return end
        if i.currentline > 0 and i.source:sub(1, 1) == "@" and not i.source:find("config/keystation.lua", 1, true) then return i.source:sub(2), i.currentline end
    end
end
local function plain(v, depth)
    local t = type(v)
    if t == "string" or t == "number" or t == "boolean" then return v end
    if t ~= "table" or (depth or 0) > 4 then return "<" .. t .. ">" end
    local out = {}
    for k, x in pairs(v) do out[k] = plain(x, (depth or 0) + 1) end
    return out
end

-- ---- noting what the other files do (only while they load)
local function wrap(from, name, path)
    local call = from[name]
    dsp[#dsp + 1] = { from, name, call }
    from[name] = function(...)
        local d = call(...)
        if d ~= nil then local a = { ... }; pcall(function() notes[d] = { path, plain(a) } end) end
        return d
    end
end
for k, v in pairs(hl.dsp) do
    if type(v) == "table" then for n, f in pairs(v) do if type(f) == "function" then wrap(v, n, k .. "." .. n) end end end
end
for k, v in pairs(hl.dsp) do if type(v) == "function" then wrap(hl.dsp, k, k) end end

-- Whatever goes wrong while noting, the shortcut itself is already set and stays.
hl.bind = function(keys, action, opts)
    local h = real.bind(keys, action, opts)
    pcall(function()
        local file, line = caller()
        if get(h, "modmask") == nil then K.broken[#K.broken + 1] = { keys = keys, file = file, line = line } return end
        local at = type(action) == "function" and debug.getinfo(action, "S")
        seen[#seen + 1] = { h = h, keys = keys, action = action, opts = opts, file = file, line = line,
            what = notes[action] or { "function", { at and at.source:sub(1, 1) == "@" and at.source:sub(2) .. ":" .. at.linedefined or "" } } }
    end)
    return h
end
hl.gesture = function(spec, ...)
    pcall(function()
        local file, line = caller()
        K.gestures[#K.gestures + 1] = { fingers = spec.fingers, direction = spec.direction, action = plain(spec.action), file = file, line = line }
    end)
    return real.gesture(spec, ...)
end

-- ---- JSON, for the application
local function json(v)
    local t = type(v)
    if t == "table" then
        local out = {}
        if #v > 0 or next(v) == nil then for i = 1, #v do out[i] = json(v[i]) end return "[" .. table.concat(out, ",") .. "]" end
        for k, x in pairs(v) do out[#out + 1] = json(tostring(k)) .. ":" .. json(x) end
        return "{" .. table.concat(out, ",") .. "}"
    elseif t == "string" then
        return '"' .. v:gsub('[%c"\\]', function(c) return string.format("\\u%04x", c:byte()) end) .. '"'
    elseif t == "number" then return v == math.floor(v) and string.format("%d", v) or string.format("%.14g", v)
    elseif t == "boolean" then return tostring(v) end
    return "null"
end
local function sorted(v)
    if type(v) ~= "table" then return tostring(v) end
    local keys, out = {}, {}
    for k in pairs(v) do keys[#keys + 1] = tostring(k) end
    table.sort(keys)
    for i, k in ipairs(keys) do local x = v[k]; if x == nil then x = v[tonumber(k)] end; out[i] = k .. "=" .. sorted(x) end
    return "{" .. table.concat(out, ",") .. "}"
end
-- What a shortcut does, to recognise it after its file was edited. Code is known by its file only.
local function mark(r)
    if r.what[1] == "function" then return "function:" .. (r.what[2][1] or ""):match("([^/]*)$"):gsub(":%d+$", "") end
    return r.what[1] .. ":" .. sorted(r.what[2])
end

-- ---- actions you can give a shortcut
local function need(f) return function(...) if f(...) == nil then hl.notification.create({ text = "Keystation: that part of the desktop is not running", timeout = 4000 }) end end end
local function mono(t, name, ...)
    local a = { ... }
    return need(function() local o = _G[t]; if not o or not o[name] then return nil end; o[name](table.unpack(a)); return true end)
end
local kinds = {
    exec       = function(a) return hl.dsp.exec_cmd(a.cmd, a.rules) end,
    dsp        = function(a) -- one of Hyprland's own actions, by name
        local f = hl.dsp
        for part in a.name:gmatch("[^.]+") do f = type(f) == "table" and f[part] or nil end
        if type(f) ~= "function" then error("Hyprland has no action called " .. a.name, 0) end
        if a.arg ~= nil then return f(a.arg) end
        return f()
    end,
    snap       = function(a) return mono("MonoSnap", "step", a.dir) end,
    snapmenu   = function() return mono("MonoSnap", "menu") end,
    snapundo   = function() return mono("MonoSnap", "undo") end,
    tile       = function() return mono("MonoSnap", "tile") end,
    free       = function() return mono("MonoSnap", "auto") end,
    immersive  = function() return mono("MonoImmersive", "toggle") end,
    minimise   = function() return need(function() if not MonoWindows then return nil end; local w = hl.get_active_window(); if w then MonoWindows.hide("address:" .. tostring(w.address):gsub("^address:", "")) end; return true end) end,
    desktop    = function() return need(function() -- press once to clear the desktop, again to bring the windows back
        if not MonoWindows then return nil end
        local ws = hl.get_active_workspace()
        if ws and (ws.id or 0) > 0 then
            for _, w in ipairs(hl.get_windows()) do if w.workspace and w.workspace.id == ws.id and not w.pinned then MonoWindows.minimise(); return true end end
            MonoWindows.restore(ws.id)
        end
        return true end) end,
    zoom       = function(a) return function() local z = hl.get_config("cursor:zoom_factor") + a.by; hl.config({ cursor = { zoom_factor = math.max(1, math.min(3, z)) } }) end end,
}
local function action(a)
    local make = kinds[a.kind]
    if not make then error("unknown action " .. tostring(a.kind), 0) end
    return make(a)
end

-- ---- your changes
local function find(c)
    local spare
    for _, r in ipairs(live) do
        if not r.used and r.base == c.base and r.mark == c.mark then
            if r.id == c.id then return r end
            spare = spare or r
        end
    end
    return spare
end
local function put(keys, act, opts, submap)
    local h
    if submap and submap ~= "" then hl.define_submap(submap, function() h = real.bind(keys, act, opts) end) else h = real.bind(keys, act, opts) end
    if get(h, "modmask") == nil then error("Hyprland does not know this key: " .. keys, 0) end
    return h
end

function K.apply()
    for _, m in ipairs(made) do pcall(function() m.h:remove() end) end
    made, K.problems, K.profile, K.stamp = {}, {}, nil, nil
    for _, r in ipairs(live) do
        if r.off then pcall(function() r.h:set_enabled(true) end) end
        r.off, r.used, r.change = nil, nil, nil
    end
    local f = io.open(FILE)
    if not f then return end
    f:close()
    local chunk, e = loadfile(FILE, "t", {})
    local ok, data = false, e
    if chunk then ok, data = pcall(chunk) end
    if not ok or type(data) ~= "table" then K.problems[1] = { text = "changes.lua cannot be read: " .. tostring(data) } return end
    K.profile, K.stamp = data.profile, data.stamp
    for _, c in ipairs(data.set or {}) do
        local r = find(c)
        if not r then K.problems[#K.problems + 1] = { id = c.id, text = "The original shortcut is no longer in your configuration, so this change is waiting" }
        else
            local good, h = true, nil
            if not c.off then
                good, h = pcall(function() return put(c.keys or r.keys, c.act and action(c.act) or r.action, c.opts or r.opts, r.submap) end)
            end
            if good then -- the original only goes quiet once its replacement exists
                r.h:set_enabled(false); r.off, r.used, r.change = true, true, c.id
                if h then made[#made + 1] = { h = h, id = c.id } end
            else K.problems[#K.problems + 1] = { id = c.id, text = (tostring(h):gsub("^.-:%d+: ", "")) } end
        end
    end
    for _, c in ipairs(data.add or {}) do
        local good, h = pcall(function() return put(c.keys, action(c.act), c.opts, c.submap) end)
        if good then made[#made + 1] = { h = h, id = c.id }
        else K.problems[#K.problems + 1] = { id = c.id, text = (tostring(h):gsub("^.-:%d+: ", "")) } end
    end
end

function K.dump(path)
    local function bind(h) return { mods = get(h, "modmask"), key = get(h, "key"), code = get(h, "keycode"), submap = get(h, "submap"), on = get(h, "enabled") } end
    local out = { version = K.version, profile = K.profile, stamp = K.stamp, problems = K.problems, gestures = K.gestures, replaced = K.replaced, broken = K.broken, binds = {}, made = {} }
    for i, r in ipairs(live) do
        local b = bind(r.h)
        b.id, b.base, b.mark, b.keys, b.what, b.file, b.line, b.opts, b.off = r.id, r.base, r.mark, r.keys, r.what, r.file, r.line, plain(r.opts or {}), r.off
        if #b.what[2] == 0 then b.what = { b.what[1] } end
        out.binds[i] = b
    end
    for i, m in ipairs(made) do local b = bind(m.h); b.id = m.id; out.made[i] = b end
    local f = assert(io.open(path, "w"))
    f:write(json(out)); f:close()
end

function K.start()
    for _, d in ipairs(dsp) do d[1][d[2]] = d[3] end
    hl.bind, hl.gesture = real.bind, real.gesture
    K.replaced = {}
    local count = {}
    for _, r in ipairs(seen) do
        local mods = get(r.h, "modmask")
        if mods == nil then K.replaced[#K.replaced + 1] = { keys = r.keys, file = r.file, line = r.line } -- unbound again by a later file
        else
            local code = get(r.h, "keycode") or 0
            r.submap = get(r.h, "submap") or ""
            r.base = mods .. ":" .. (code > 0 and "code:" .. code or tostring(get(r.h, "key")):lower()) .. (r.submap ~= "" and "@" .. r.submap or "")
            count[r.base] = (count[r.base] or 0) + 1
            r.id = r.base .. "#" .. count[r.base]
            r.mark = mark(r)
            live[#live + 1] = r
        end
    end
    seen = {}
    local ok, e = pcall(K.apply)
    if not ok then K.problems[#K.problems + 1] = { text = tostring(e) } end
    if os.getenv("KEYSTATION_DUMP") then K.dump(os.getenv("KEYSTATION_DUMP")) end
end

Keystation = K
