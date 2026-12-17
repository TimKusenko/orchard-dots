-- Leistungsstufe „sparsam“: kein Blur, keine Schatten, kurze Animationen (halb so schnell wie „ausgewogen“, Faktor 0,5).
hl.config({
    decoration = {
        blur   = { enabled = false },
        shadow = { enabled = false },
    },
    animations = { enabled = true },
})

hl.curve("apple", { type = "bezier", points = { {0.32, 0.72}, {0, 1} } })

hl.animation({ leaf = "windowsIn",  enabled = true, speed = 2, bezier = "apple", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 2, bezier = "apple", style = "popin 90%" })
hl.animation({ leaf = "fade",       enabled = true, speed = 2, bezier = "apple" })
hl.animation({ leaf = "border",     enabled = true, speed = 2, bezier = "apple" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 2, bezier = "apple", style = "slide" })
