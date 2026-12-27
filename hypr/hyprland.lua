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

-- Tastaturbelegung des Systems.
local belegung = lade(ordner .. "/hypr/belegung.lua")
if type(belegung) ~= "table" then belegung = { layout = "us", variante = "" } end

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
hl.env("KITTY_CONFIG_DIRECTORY", heim .. "/.config/orchard/kitty")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")
hl.env("PATH", heim .. "/.local/bin:" .. (os.getenv("PATH") or "/usr/local/bin:/usr/bin"))

hl.monitor({ output = "", mode = "preferred", position = "auto", scale = wert("skalierung", "auto") })
-- Auflösung je Bildschirm (Einstellungen → Bildschirm).
for name, modus in pairs(wert("modi", {})) do
    if type(name) == "string" and type(modus) == "string" then
        hl.monitor({ output = name, mode = modus, position = "auto", scale = wert("skalierung", "auto") })
    end
end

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
        shadow = { enabled = wert("schatten", false), range = wert("schatten_weite", 14), render_power = 3, color = wert("schatten_farbe", "rgba(00000055)") },
        blur = { enabled = wert("blur", true), size = wert("blur_groesse", 6), passes = 2, vibrancy = 0.18, popups = false },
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
    -- Hyprland startet Xwayland immer gleich mit, nicht erst bei Bedarf: wer keine X11-Programme braucht,
    -- schaltet es in den Einstellungen ab (System → Leistung) und spart den Prozess.
    xwayland = { enabled = wert("xwayland", true) },
    input = {
        kb_layout = wert("tastatur", belegung.layout),
        kb_variant = wert("tastatur_variante", belegung.variante),
        kb_options = wert("tastatur_optionen", ""),
        follow_mouse = 1,
        repeat_delay = wert("wiederholung_verzoegerung", 280),
        repeat_rate = wert("wiederholung_rate", 32),
        sensitivity = wert("maus_tempo", 0),
        accel_profile = wert("maus_profil", "adaptive"),
        natural_scroll = wert("maus_natuerlich", false),
        left_handed = wert("linkshaender", false),
        touchpad = { natural_scroll = wert("natuerlich_scrollen", true), tap_to_click = wert("tippen_klicken", true), disable_while_typing = wert("tipp_sperre", true), scroll_factor = wert("touchpad_scroll", 1) },
    },
})

-- Bewegung: tempo 2 = doppelt so schnell. Hyprland rechnet in Zehntelsekunden.
-- Der Stil (Einstellungen → Bewegung) wählt die Kurve: dezent ohne Nachfedern und kaum Wachsen,
-- verspielt mit deutlichem Überschwingen. Das Tempo des Stils steckt schon in „tempo“.
local tempo = math.max(0.25, wert("tempo", 1))
local stile = {
    dezent = { kurve = { { 0.22, 0.9 }, { 0.3, 1 } }, popin = "96%" },
    normal = { kurve = { { 0.2, 0.9 }, { 0.25, 1.04 } }, popin = "90%" },
    verspielt = { kurve = { { 0.3, 1.3 }, { 0.42, 1 } }, popin = "82%" },
}
local stil = stile[wert("stil", "normal")] or stile.normal
hl.curve("orchard", { type = "bezier", points = stil.kurve })
hl.curve("orchardRaus", { type = "bezier", points = { { 0.3, 0 }, { 0.8, 0.15 } } })
-- Jede Art einzeln (Einstellungen → Bewegung): Fenster wachsen, gleiten oder klappen auf;
-- Arbeitsflächen schieben seitlich, senkrecht oder blenden über.
local fensterAn = wert("anim_fenster", true)
local fensterArt = ({ wachsen = { "popin " .. stil.popin, "popin 92%" }, gleiten = { "slide", "slide" }, aufklappen = { "gnomed", "gnomed" } })[wert("anim_fenster_art", "wachsen")]
    or { "popin " .. stil.popin, "popin 92%" }
local flaechenArt = ({ schieben = "slide", senkrecht = "slidevert", blenden = "fade" })[wert("anim_flaechen_art", "schieben")] or "slide"
hl.animation({ leaf = "windows", enabled = fensterAn, speed = 3.6 / tempo, bezier = "orchard", style = fensterArt[1] })
hl.animation({ leaf = "windowsOut", enabled = fensterAn, speed = 1.8 / tempo, bezier = "orchardRaus", style = fensterArt[2] })
hl.animation({ leaf = "fade", enabled = fensterAn, speed = 2 / tempo, bezier = "orchard" })
hl.animation({ leaf = "border", enabled = true, speed = 3 / tempo, bezier = "orchard" })
hl.animation({ leaf = "workspaces", enabled = wert("anim_flaechen", true), speed = 3.8 / tempo, bezier = "orchard", style = flaechenArt })
-- Die Flächen der Shell bewegen sich selbst.
hl.animation({ leaf = "layers", enabled = false })

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })

hl.layer_rule({ match = { namespace = "^orchard-.*" }, no_anim = true })
if wert("flaechen_blur", true) then
    hl.layer_rule({ match = { namespace = "^orchard-(leiste|dock|schnellzugriff|suche|bilder|ausschalten|anzeige|mitteilungen|uebersicht|programme|widgets|randlinks|randrechts|assistent|eingabe)$" }, blur = true, ignore_alpha = 0.05 })
end

hl.window_rule({ match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({ match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false }, no_focus = true })
hl.window_rule({ match = { title = "^(Picture.in.[Pp]icture|Bild.im.Bild)$" }, float = true, pin = true })
hl.window_rule({ match = { class = "^org.quickshell$" }, float = true, center = true })
hl.window_rule({ match = { class = "^orchard-(rechner|uhr|laden-terminal|aufnahme)$" }, float = true, center = true })

-- Fensterknöpfe für fremde Programme (Einstellungen → Fenster): Schließen, Ausblenden, Vollbild als drei runde
-- Knöpfe oben, wie in Orchards eigenen Programmen. Das Zusatzmodul hyprbars baut „orchard-fenster einrichten“;
-- fehlt es oder passt es nach einem Update nicht, gibt es hl.plugin.hyprbars nicht, und alles läuft ohne.
local knoepfe = wert("knoepfe_fremd", true)
local leisten = hl.plugin and hl.plugin.hyprbars
if leisten then
    local links = wert("knoepfe_seite", "links") ~= "rechts"
    pcall(hl.config, { plugin = { hyprbars = {
        enabled = knoepfe,
        bar_height = 28,
        bar_color = wert("knoepfe_leiste", "rgba(17181cf0)"),
        ["col.text"] = wert("knoepfe_text", "rgba(f6f6f8cc)"),
        bar_text_font = wert("knoepfe_schrift", "Inter"),
        bar_text_size = 10,
        bar_text_weight = 600,
        bar_text_align = "center",
        bar_buttons_alignment = links and "left" or "right",
        bar_padding = 12,
        bar_button_padding = 8,
        bar_precedence_over_border = true,
        bar_part_of_window = true,
        icon_on_hover = true,
        inactive_button_color = "rgba(80808059)",
        on_double_click = "orchard-fenster maximieren",
    } } })
    -- Von der Kante her: Schließen außen, dann Ausblenden, dann Vollbild.
    for _, k in ipairs({
        { "rgb(ff5f57)", "×", "orchard-fenster schliessen" },
        { "rgb(febc2e)", "–", "orchard-fenster ausblenden" },
        { "rgb(28c840)", "+", "orchard-fenster vollbild" },
    }) do
        pcall(leisten.add_button, { bg_color = k[1], fg_color = "rgba(4d0000cc)", size = 12, icon = k[2], action = k[3] })
    end
    -- Orchards eigene Fenster zeichnen ihre Knöpfe selbst.
    pcall(hl.window_rule, { match = { class = "^(orchard-.*|org.quickshell)$" }, ["hyprbars:no_bar"] = "1" })
end

-- Tasten: Vorgaben aus tasten.json (eine Zeile je Taste), geändert in ~/.config/orchard/tasten.lua.
local geaendert = lade(orchard .. "/tasten.lua")
if type(geaendert) ~= "table" then geaendert = {} end
local fenster = {
    schliessen = hl.dsp.window.close(),
    vollbild = hl.dsp.window.fullscreen(),
    schweben = hl.dsp.window.float({ action = "toggle" }),
    teilung = hl.dsp.layout("togglesplit"),
    ausblenden = hl.dsp.window.move({ workspace = "special:minimiert", follow = false }),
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
    -- Lädt die Fensterknöpfe im Hintergrund; danach liest Hyprland diese Datei von selbst noch einmal.
    if knoepfe then hl.exec_cmd("orchard-fenster laden") end
end)

lade(orchard .. "/eigene.lua")
