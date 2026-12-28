-- Aether Omen: Super+O, Super+Shift+O for the overlay, and how its window opens.
hl.bind("SUPER + O", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/aether-omen toggle"))

-- The readings over everything, also over a full screen game: on and off
hl.bind("SUPER + SHIFT + O", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/lib/aether-omen/aether-omen overlay"))

hl.window_rule({
    match   = { class = "^(aether-omen)$" },
    float   = true,
    opacity = "1.0 override",
    center  = true,
})
