-- Auto-start config
-- if you dont use UWSM add your auto start programs here, otherwise use XDG autostart https://wiki.archlinux.org/title/XDG_Autostart

hl.on("hyprland.start", function ()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    -- The Aether shell starts as a service; this starts Noctalia only if that is disabled
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/aether-shell _login")
    hl.exec_cmd("xhost +SI:localuser:root")
end)
