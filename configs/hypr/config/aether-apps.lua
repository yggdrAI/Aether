-- Application manager: Super+I, and how its window opens.
hl.bind("SUPER + I", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/aether-apps toggle"))

hl.window_rule({
    match   = { class = "^(aether-apps)$" },
    float   = true,
    opacity = "1.0 override",
})
hl.window_rule({ -- not the file dialogs it opens
    match  = { class = "^(aether-apps)$", title = "^(Applications)$" },
    size   = { "min(1320, monitor_w*0.92)", "min(840, monitor_h*0.88)" },
    center = true,
})
