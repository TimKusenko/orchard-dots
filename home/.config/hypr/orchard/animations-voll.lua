-- Leistungsstufe „voll“: kräftiger Blur, Schatten, weiche macOS-artige Kurven.
hl.config({
    decoration = {
        blur   = { enabled = true, size = 8, passes = 3 },
        shadow = {
            enabled      = true,
            range        = 24,
            render_power = 3,
            color        = 0x55000000,
        },
        inactive_opacity = 0.97,
    },
    animations = { enabled = true },
})

hl.curve("apple",       { type = "bezier", points = { {0.32, 0.72}, {0, 1} } })
hl.curve("appleSpring", { type = "bezier", points = { {0.34, 1.3}, {0.64, 1} } })

hl.animation({ leaf = "windowsIn",  enabled = true, speed = 6, bezier = "appleSpring", style = "popin 80%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "apple",       style = "popin 80%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 6, bezier = "apple" })
hl.animation({ leaf = "border",     enabled = true, speed = 6, bezier = "apple" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 6, bezier = "apple", style = "slide" })
