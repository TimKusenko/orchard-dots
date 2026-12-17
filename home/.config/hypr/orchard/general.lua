-- Orchard – Grundeinstellungen (unabhängig von der Leistungsstufe).
-- Blur, Schatten und Animationen stehen in animations-<stufe>.lua.

hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = "auto",
})

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

hl.config({
    general = {
        gaps_in  = 5,
        gaps_out = 10,
        border_size = 1,
        col = {
            active_border   = "rgba(ffffff55)",
            inactive_border = "rgba(ffffff10)",
        },
        resize_on_border = true,
        layout = "dwindle",
    },

    decoration = {
        rounding         = 14,
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
    },

    input = {
        kb_layout    = "de",
        follow_mouse = 1,
        sensitivity  = 0,
        touchpad = {
            natural_scroll = true,
        },
    },

    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        -- Stürzt hyprlock ab, darf es neu gestartet werden (siehe README „Notfall“).
        allow_session_lock_restore = true,
    },
})

hl.config({
    dwindle = {
        preserve_split = true,
    },
})
