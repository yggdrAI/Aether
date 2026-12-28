-- Aether Nexus: the Super key on its own opens it, as does a second shortcut that you can change in
-- its settings (Shortcuts), which write ~/.config/aether-nexus/open-key. If Nexus cannot start, the
-- launcher of the desktop shell opens instead. Without this file, aether.lua's own shortcuts are back.
local nexus = os.getenv("HOME") .. "/.local/bin/aether-nexus "
local shell = " || " .. os.getenv("HOME") .. "/.local/bin/aether-shell do "

hl.unbind("SUPER + Super_L")
hl.bind("SUPER + Super_L", hl.dsp.exec_cmd(nexus .. "toggle" .. shell .. "launcher"), { release = true, description = "Applications and search" })
hl.unbind("SUPER + period")
hl.bind("SUPER + period", hl.dsp.exec_cmd(nexus .. "open :" .. shell .. "emoji"), { description = "Emoji" })

local keys = "SUPER + Space"
local file = io.open((os.getenv("XDG_CONFIG_HOME") or (os.getenv("HOME") .. "/.config")) .. "/aether-nexus/open-key")
if file then
    local line = (file:read("l") or ""):match("^%s*(.-)%s*$")
    file:close()
    if line:match("^[%w_]+ %+ [%w_ %+]+$") then keys = line end
end
hl.bind(keys, hl.dsp.exec_cmd(nexus .. "toggle"), { description = "Aether Nexus" })
