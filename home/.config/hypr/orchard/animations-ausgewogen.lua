-- Leistungsstufe „ausgewogen“ (Standard): leichter Blur, keine Schatten.
hl.config({
    decoration = {
        blur   = { enabled = true, size = 6, passes = 2 },
        shadow = { enabled = false },
    },
    animations = { enabled = true },
})

hl.curve("apple", { type = "bezier", points = { {0.32, 0.72}, {0, 1} } })

hl.animation({ leaf = "windowsIn",  enabled = true, speed = 4, bezier = "apple", style = "popin 85%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 4, bezier = "apple", style = "popin 85%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "apple" })
hl.animation({ leaf = "border",     enabled = true, speed = 4, bezier = "apple" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 4, bezier = "apple", style = "slide" })
