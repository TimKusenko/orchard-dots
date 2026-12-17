-- Orchard – Hyprland-Hauptdatei (Lua, Hyprland ≥ 0.57).
-- Bindet nur die Orchard-Teile ein. Eigene Zeilen gehören ganz nach unten.
-- Pfade mit ./ werden relativ zu dieser Datei aufgelöst.

require("./orchard/general.lua")
require("./orchard/keybinds.lua")
require("./orchard/autostart.lua")

-- Leistungsstufe (Blur, Schatten, Animationen). Der Link wird von `orchard-profile`
-- gesetzt und liegt nicht im Repo. Fehlt er (z. B. vor dem ersten Sync),
-- gilt die Stufe „ausgewogen“.
local ok = pcall(require, "./orchard-animations.lua")
if not ok then
    require("./orchard/animations-ausgewogen.lua")
end

-- ───────────────────────────────────────────────
-- Eigene Einstellungen
-- ───────────────────────────────────────────────
-- Alles ab hier gehört dir. Zeilen unterhalb überschreiben die Orchard-Vorgaben.
-- Beispiel:
-- hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
