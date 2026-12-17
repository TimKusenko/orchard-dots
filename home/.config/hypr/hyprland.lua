-- Orchard – Hyprland-Hauptdatei (Lua, Hyprland ≥ 0.57).
-- Bindet nur die Orchard-Teile ein. Diese Datei wird vom Sync überschrieben –
-- eigene Einstellungen gehören in ~/.config/hypr/eigene.lua (siehe unten).
-- Pfade mit ./ werden relativ zum Ordner dieser Datei aufgelöst.

require("./orchard/general.lua")
require("./orchard/keybinds.lua")
require("./orchard/autostart.lua")

-- Ordner dieser Datei, für die Existenzprüfung. Hyprland löst ./ über den Ordner des
-- Hauptconfig-Pfads auf (absolutePath(…, getMainConfigPath()), v0.57.2); derselbe
-- Pfad steht als Chunk-Name in debug.getinfo, Rückfall: ~/.config/hypr.
local function config_dir()
    local src = debug.getinfo(1, "S").source
    local dir = type(src) == "string" and src:match("^@(.*)/[^/]*$")
    return dir or ((os.getenv("HOME") or "") .. "/.config/hypr")
end

local function exists(name)
    local f = io.open(config_dir() .. "/" .. name, "r")
    if f then
        f:close()
        return true
    end
    return false
end

-- Leistungsstufe (Blur, Schatten, Animationen). Der Link wird von `orchard-profile`
-- gesetzt und liegt nicht im Repo. Fehlt er (z. B. vor dem ersten Sync), gilt
-- „ausgewogen“. Ist die Datei da, aber kaputt, zeigt Hyprland den Fehler an.
if exists("orchard-animations.lua") then
    require("./orchard-animations.lua")
else
    require("./orchard/animations-ausgewogen.lua")
end

-- ───────────────────────────────────────────────
-- Eigene Einstellungen: ~/.config/hypr/eigene.lua
-- ───────────────────────────────────────────────
-- Lege diese Datei selbst an (sie ist nie im Repo und wird nie synchronisiert).
-- Sie wird zuletzt geladen und überschreibt die Orchard-Vorgaben. Fehlt sie,
-- passiert nichts; ein Fehler darin wird von Hyprland angezeigt.
-- Beispiel für eigene.lua:
--   hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
if exists("eigene.lua") then
    require("./eigene.lua")
end
