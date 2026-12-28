-- Aether look: monochrome borders, soft depth. Overrides decorations.lua.

hl.config({
    general = {
        gaps_in = 0,
        gaps_out = 0,
        border_size = 1,
        col = {
            active_border = "rgba(ffffff1c)", -- a faint edge of light; the shadow does the separating
            inactive_border = "rgba(ffffff0f)",
        },
    },
    group = {
        col = {
            border_active = "rgba(5b8cffdd)", border_inactive = "rgba(ffffff17)",
            border_locked_active = "rgba(ffffff66)", border_locked_inactive = "rgba(ffffff17)",
        },
        groupbar = {
            font_family = "Inter",
            text_color = "rgba(f4f4f5ff)",
            col = { active = "rgba(5b8cffdd)", inactive = "rgba(ffffff33)", locked_active = "rgba(ffffff99)", locked_inactive = "rgba(ffffff33)" },
        },
    },
    decoration = {
        rounding = 18, -- soft, continuous corners; zero gaps keep windows edge to edge
        rounding_power = 2.8,
        active_opacity = 1,
        inactive_opacity = 1,
        shadow = {
            enabled = true, range = 44, render_power = 3, offset = { 0, 10 }, -- wide and soft, deeper for the window in use
            color = "rgba(0000004d)", color_inactive = "rgba(0000002b)",
        },
        blur = {
            enabled = true, size = 6, passes = 3, -- one pass fewer than before
            vibrancy = 0.2, noise = 0.012, contrast = 1.0, brightness = 1.0,
            special = true, popups = true, new_optimizations = true,
        },
    },
    misc = {
        disable_hyprland_logo = true,
        background_color = "rgba(101223ff)",
        col = { splash = "rgba(ffffff33)" },
    },
})

-- Every window has the same soft corners, also snapped and maximised ones. Snapped windows touch: the faint edge
-- and the shadow of the one in use lie on its neighbour, so there is no drawn seam. aether-snap.lua sets the tags.
hl.window_rule({ name = "aether-flat", match = { tag = "aether-flat" }, border_color = "rgba(ffffff1a) rgba(ffffff0d)" })
hl.window_rule({ name = "aether-full", match = { tag = "aether-full" }, no_shadow = true, border_color = "rgba(00000000) rgba(00000000)" })

-- Animations and the strength of shadows are in aether-motion.lua, which is loaded after this file.

-- Colours from the shell's theme: borders, title bars and blur. The shell writes the file
-- (~/.config/quickshell/aether/services/Skin.qml) and calls load() when the theme changes.
AetherTheme = {}
function AetherTheme.load()
    local f = loadfile(os.getenv("HOME") .. "/.config/aether-shell/hyprland-theme.lua")
    local ok, t = pcall(f or function() end)
    if not ok or type(t) ~= "table" then return end
    hl.config({
        general = { col = { active_border = t.active, inactive_border = t.inactive } },
        group = {
            col = { border_active = t.active, border_inactive = t.inactive },
            groupbar = { text_color = t.ink, col = { active = t.mark or t.active, inactive = t.inactive } },
        },
        decoration = { blur = { enabled = t.blur > 0, size = math.max(1, t.blur) } },
    })
    -- The status bar's glass is thinner than the rest, so its blur starts at a lower opacity
    hl.layer_rule({ name = "aether-bar-clear", match = { namespace = "^aether-bar$" }, blur = t.bar_glass == true, ignore_alpha = 0.1 })
    if hl.plugin.aetherbars then
        hl.config({ plugin = { aetherbars = { col = { bar = t.bar, bar_inactive = t.bar_inactive, text = t.text, text_inactive = t.text_inactive, hover = t.hover, close = t.close } } } })
    end
end
AetherTheme.load()
