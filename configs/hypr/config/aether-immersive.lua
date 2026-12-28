-- Immersive mode (Super+F11): a window covers the whole display and the status bar floats above it.
-- Hyprland keeps two fullscreen modes per window: how it is shown and what the app is told.
-- Immersive shows it fullscreen but tells the app "maximised", so browsers keep their tabs and
-- address bar. When the app itself goes fullscreen (F11, a video) the bar steps aside until it
-- is done. The shell follows the "aether-immersive" event: services/Immersive.qml.

local STATE = (os.getenv("XDG_RUNTIME_DIR") or "/tmp") .. "/aether-immersive" -- survives reloads

AetherImmersive = {}
local on = {}     -- address -> { shown, told }: the modes to go back to
local last = ""   -- what the shell was told
local saved       -- what STATE holds

local function addr(w) local a = tostring(w.address); return a:sub(1, 2) == "0x" and a or "0x" .. a end
local function set(a, shown, told) hl.dispatch(hl.dsp.window.fullscreen_state({ internal = shown, client = told, window = "address:" .. a })) end

local function update()
    local out = {}
    for a, back in pairs(on) do
        local w = hl.get_window("address:" .. a)
        if not w or (w.fullscreen or 0) ~= 2 then
            -- Ended some other way: Super+F, a layout, minimising. While the two modes differ Hyprland
            -- stops linking them and the app could no longer go fullscreen by itself, so match them again.
            on[a] = nil
            if w and (w.fullscreen_client or 0) ~= (w.fullscreen or 0) then set(a, w.fullscreen or 0, w.fullscreen or 0) end
        else
            local told = w.fullscreen_client or 0
            if told == 2 then back.native = true
            elseif back.native then back.native = nil; if told ~= 1 then set(a, 2, 1) end end
        end
    end
    for _, m in ipairs(hl.get_monitors()) do
        local top = m.active_workspace and m.active_workspace.fullscreen_window
        local st = top and on[addr(top)]
        if st and not st.native then out[#out + 1] = m.name .. "=" .. addr(top) end
    end
    local now = table.concat(out, " ")
    if now ~= last then
        last = now
        hl.dispatch(hl.dsp.event("aether-immersive " .. now))
    end
    local f = io.open(STATE, "w")
    if f then
        f:write(now, "\n")
        for a, b in pairs(on) do f:write(a, " ", b[1], " ", b[2], b.native and " native" or "", "\n") end
        f:close()
    end
end

local waiting, watch
local function soon() -- after Hyprland has finished the change it is reporting
    if waiting then return end
    waiting = true
    hl.timer(function() waiting = false; update(); watch() end, { timeout = 1, type = "oneshot" })
end
-- Hyprland reports nothing when only what the app was told changes, which is how an app's own
-- fullscreen shows up here. So look now and then, but only while a window is immersive.
local watching
function watch()
    if watching or not next(on) then return end
    watching = true
    hl.timer(function() watching = false; update(); watch() end, { timeout = 200, type = "oneshot" })
end

function AetherImmersive.toggle(target)
    local w = target and hl.get_window(target) or hl.get_active_window()
    if not w or not w.mapped then return end
    local a = addr(w)
    local back = on[a]
    if back and (w.fullscreen or 0) == 2 then
        on[a] = nil
        set(a, back[1], back[2])
    else
        on[a] = { w.fullscreen or 0, w.fullscreen_client or 0 }
        set(a, 2, 1)
    end
    soon()
end

for _, e in ipairs({ "window.fullscreen", "window.update_state", "window.close", "window.destroy", "window.move_to_workspace", "workspace.active", "workspace.move_to_monitor", "window.active" }) do
    hl.on(e, function() if next(on) or last ~= "" then soon() end end)
end

local f = io.open(STATE)
if f then
    f:read("l")
    for line in f:lines() do
        local a, shown, told, native = line:match("^(0x%x+) (%d) (%d)(.*)$")
        if a then on[a] = { tonumber(shown), tonumber(told), native = native ~= "" or nil } end
    end
    f:close()
    soon()
end

hl.bind("SUPER + F11", function() AetherImmersive.toggle() end)
