-- Orchard – Hyprland-Einrichtung.
-- Eigene Anweisungen bitte in ~/.config/orchard/eigene.lua schreiben: Diese Datei hier
-- wird beim Aktualisieren ersetzt, eigene.lua nie.

local heim = os.getenv("HOME")
local ordner = os.getenv("XDG_CONFIG_HOME") or ""
if ordner == "" then ordner = heim .. "/.config" end
local orchard = ordner .. "/orchard"

local function lies(pfad)
    local f = io.open(pfad, "r")
    if not f then return nil end
    local text = f:read("*a")
    f:close()
    return text
end

-- Lädt eine Lua-Datei des Nutzers. Ein Fehler darin darf den Desktop nicht aufhalten.
local function lade(pfad)
    if not lies(pfad) then return nil end
    local ok, ergebnis = pcall(dofile, pfad)
    if ok then return ergebnis end
    hl.exec_cmd("printf '%s\\n' 'Fehler in " .. pfad:gsub("'", "") .. "' >> /tmp/orchard-hypr-$UID.log")
    return nil
end

-- Von der Shell geschriebene Werte (Einstellungen → Aussehen und Energie).
local werte = lade(orchard .. "/hypr-werte.lua")
if type(werte) ~= "table" then werte = {} end
local function wert(name, vorgabe)
    if type(werte[name]) == type(vorgabe) then return werte[name] end
    return vorgabe
end

-- Tastaturbelegung des Systems: localectl schreibt sie nach 00-keyboard.conf und vconsole.conf.
local function belegung()
    local x = lies("/etc/X11/xorg.conf.d/00-keyboard.conf") or ""
    local layout = x:match('Option%s+"XkbLayout"%s+"([^"]+)"')
    local variante = x:match('Option%s+"XkbVariant"%s+"([^"]+)"')
    local v = "\n" .. (lies("/etc/vconsole.conf") or "")
    layout = layout or v:match('\nXKBLAYOUT="?([%w,_-]+)')
    variante = variante or v:match('\nXKBVARIANT="?([%w,_-]+)')
    if not layout then
        local k = v:match('\nKEYMAP="?([%w_-]+)') or "us"
        local bekannt = { uk = "gb", sg = "ch", ["sg-latin1"] = "ch", ["de_CH-latin1"] = "ch", ["fr_CH"] = "ch", ["br-abnt2"] = "br" }
        layout = bekannt[k] or k:match("^(%a%a)[-_%d]") or (k:match("^%a%a$")) or "us"
        if k:find("nodeadkeys") then variante = "nodeadkeys" end
    end
    return layout, variante or ""
end
local layout, variante = belegung()

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("PATH", heim .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/local/bin:/usr/bin"))

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = wert("skalierung", "auto") })

hl.config({
    general = {
        gaps_in = wert("abstand_innen", 5),
        gaps_out = wert("abstand_aussen", 10),
        border_size = 1,
        col = { active_border = wert("rand_aktiv", "rgba(ffffff38)"), inactive_border = "rgba(ffffff14)" },
        resize_on_border = true,
        layout = "dwindle",
    },
    decoration = {
        rounding = wert("rundung", 12),
        rounding_power = 2.4,
        shadow = { enabled = wert("schatten", false), range = 14, render_power = 3, color = "rgba(00000055)" },
        blur = { enabled = wert("blur", true), size = 6, passes = 2, vibrancy = 0.18, popups = false },
    },
    animations = { enabled = wert("animationen", true) },
    dwindle = { preserve_split = true },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        background_color = "rgba(17181cff)",
        -- Stürzt die Sperre ab, bleibt der Bildschirm gesperrt und eine neue darf übernehmen.
        allow_session_lock_restore = true,
        key_press_enables_dpms = true,
        mouse_move_enables_dpms = true,
    },
    ecosystem = { no_update_news = true, no_donation_nag = true },
    input = {
        kb_layout = wert("tastatur", layout),
        kb_variant = wert("tastatur_variante", variante),
        follow_mouse = 1,
        repeat_delay = 280,
        repeat_rate = 32,
        touchpad = { natural_scroll = wert("natuerlich_scrollen", true), tap_to_click = true, disable_while_typing = true },
    },
})

-- Bewegung: tempo 2 = doppelt so schnell. Hyprland rechnet in Zehntelsekunden.
local tempo = math.max(0.25, wert("tempo", 1))
hl.curve("orchard", { type = "bezier", points = { { 0.2, 0.9 }, { 0.25, 1.04 } } })
hl.curve("orchardRaus", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
hl.animation({ leaf = "windows", enabled = true, speed = 3.6 / tempo, bezier = "orchard", style = "popin 90%" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 1.8 / tempo, bezier = "orchardRaus", style = "popin 92%" })
hl.animation({ leaf = "fade", enabled = true, speed = 2 / tempo, bezier = "orchard" })
hl.animation({ leaf = "border", enabled = true, speed = 3 / tempo, bezier = "orchard" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 3.8 / tempo, bezier = "orchard", style = "slide" })
-- Die Flächen der Shell bewegen sich selbst.
hl.animation({ leaf = "layers", enabled = false })

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

hl.layer_rule({ match = { namespace = "^orchard-.*" }, no_anim = true })
if wert("flaechen_blur", true) then
    hl.layer_rule({ match = { namespace = "^orchard-(leiste|dock|schnellzugriff|suche|bilder|ausschalten|anzeige|mitteilungen)$" }, blur = true, ignore_alpha = 0.3 })
end

hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
hl.window_rule({ match = { title = "^(Picture.in.[Pp]icture|Bild.im.Bild)$" }, float = true, pin = true })
hl.window_rule({ match = { class = "^org.quickshell$" }, float = true, center = true })

-- Tasten: Vorgaben aus tasten.json (eine Zeile je Taste), geändert in ~/.config/orchard/tasten.lua.
local geaendert = lade(orchard .. "/tasten.lua")
if type(geaendert) ~= "table" then geaendert = {} end
local fenster = {
    schliessen = hl.dsp.window.close(),
    vollbild = hl.dsp.window.fullscreen(),
    schweben = hl.dsp.window.float({ action = "toggle" }),
    teilung = hl.dsp.layout("togglesplit"),
}
local gefunden = false
for zeile in (lies(ordner .. "/quickshell/orchard/tasten.json") or ""):gmatch("[^\n]+") do
    local function feld(n) return zeile:match('"' .. n .. '":%s*"([^"]*)"') end
    local id, art, ziel = feld("id"), feld("art"), feld("ziel")
    if id and art and ziel then
        gefunden = true
        local taste = geaendert[id]
        if taste == nil then taste = feld("taste") end
        local tat
        if art == "fenster" then
            tat = fenster[ziel]
        elseif art == "flaeche" then
            tat = hl.dsp.exec_cmd("qs -c orchard ipc call flaeche umschalten " .. ziel)
        else
            tat = hl.dsp.exec_cmd(ziel)
        end
        -- Eine ungültige eigene Taste soll nur diese eine Taste kosten. false oder "" = ohne Taste.
        if taste and taste ~= "" and tat then pcall(hl.bind, taste, tat) end
    end
end
if not gefunden then hl.bind("SUPER + Return", hl.dsp.exec_cmd("orchard-oeffne terminal || kitty")) end
-- Notausgang, nicht änderbar: geht auch, wenn die Shell nicht läuft.
hl.bind("CTRL + ALT + T", hl.dsp.exec_cmd("orchard-oeffne terminal || kitty || foot"))

for name, richtung in pairs({ left = "left", right = "right", up = "up", down = "down" }) do
    hl.bind("SUPER + " .. name, hl.dsp.focus({ direction = richtung }))
    hl.bind("SUPER + SHIFT + " .. name, hl.dsp.window.move({ direction = richtung }))
end
for i = 1, 10 do
    hl.bind("SUPER + " .. i % 10, hl.dsp.focus({ workspace = i }))
    hl.bind("SUPER + SHIFT + " .. i % 10, hl.dsp.window.move({ workspace = i }))
end
hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up", hl.dsp.focus({ workspace = "e-1" }))
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

local immer = { locked = true, repeating = true }
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), immer)
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), immer)
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%+"), immer)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl -e4 -n2 set 5%-"), immer)
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })
hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })

hl.on("hyprland.start", function()
    hl.exec_cmd("orchard-start")
end)

lade(orchard .. "/eigene.lua")
