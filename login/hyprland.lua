-- Orchard-Login: kleinstes Hyprland, nur für die Anmeldung. Keine Tasten, keine Programme.
local ok, b = pcall(dofile, "/usr/share/orchard-login/belegung.lua")
if not ok or type(b) ~= "table" then b = { layout = "us", variante = "" } end

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = "auto" })
hl.config({
    input = { kb_layout = b.layout, kb_variant = b.variante, touchpad = { natural_scroll = true, tap_to_click = true } },
    misc = { force_default_wallpaper = 0, disable_hyprland_logo = true, disable_splash_rendering = true, disable_watchdog_warning = true, background_color = "rgba(17181cff)" },
    animations = { enabled = false },
    decoration = { blur = { enabled = false }, shadow = { enabled = false } },
    ecosystem = { no_update_news = true, no_donation_nag = true },
})
hl.on("hyprland.start", function()
    hl.exec_cmd("/usr/share/orchard-login/oberflaeche")
end)
