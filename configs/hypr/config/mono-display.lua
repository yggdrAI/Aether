-- Display modes kept in the Control Center (~/.config/mono-shell/displays.lua). Without that file monitors.lua decides.
local read = loadfile(os.getenv("HOME") .. "/.config/mono-shell/displays.lua")
local ok, kept = pcall(read or function() return {} end)
for name, mode in pairs(ok and type(kept) == "table" and kept or {}) do
    if type(name) == "string" and type(mode) == "string" and mode:match("^%d+x%d+@[%d.]+$") then
        hl.monitor({ output = name, mode = mode, position = "auto", scale = "auto" })
    end
end
