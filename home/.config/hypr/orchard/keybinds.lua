-- Orchard – Tastenkürzel (SUPER = Cmd-Position).
-- SUPER+Space bleibt für den Spotlight-Starter (Etappe 4) frei.

local mainMod  = "SUPER"
local terminal = "foot"

hl.bind(mainMod .. " + Q",      hl.dsp.window.close())
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + F",      hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
hl.bind(mainMod .. " + L",      hl.dsp.exec_cmd("hyprlock"))

-- Screenshots in die Zwischenablage (SUPER+SHIFT+Ziffer ist „Fenster verschieben“)
hl.bind(mainMod .. " + CTRL + SHIFT + 4", hl.dsp.exec_cmd('grim -g "$(slurp)" - | wl-copy'))
hl.bind(mainMod .. " + CTRL + SHIFT + 3", hl.dsp.exec_cmd("grim - | wl-copy"))

-- Arbeitsflächen wechseln / Fenster verschieben
for i = 1, 9 do
    hl.bind(mainMod .. " + " .. i,         hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. i, hl.dsp.window.move({ workspace = i }))
end

-- Fenster mit der Maus verschieben und skalieren
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
