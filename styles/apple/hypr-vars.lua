-- Orchard: Apple-Look für Hyprland, eingesetzt von orchard-style.
-- Die Werte überschreiben Caelestias Standard (~/.config/hypr/variables.lua).
-- Eigene Änderungen bleiben: orchard-style ersetzt diese Datei dann nicht mehr.

local leistung = "normal" -- sparsam | normal | schoen

local vars = {
    -- Fenster: ruhige, stetige Ecken und wenig Abstand
    windowRounding      = 12,
    windowRoundingPower = 3,
    windowBorderSize    = 1,
    windowGapsIn        = 4,
    windowGapsOut       = 8,
    singleWindowGapsOut = 8,

    -- Deckende Fenster: kein Weichzeichnen hinter jedem Fenster (spart Grafikleistung)
    windowOpacity       = 1.0,

    -- Neutraler Schatten statt einem in der Akzentfarbe
    shadowColour        = "rgba(00000040)",
}

local stufen = {
    sparsam = {
        blurEnabled   = false,
        shadowEnabled = false,
    },
    normal = {
        blurEnabled       = true,
        blurSize          = 6,
        blurPasses        = 2,
        blurXray          = true,
        blurPopups        = false,
        shadowEnabled     = true,
        shadowRange       = 12,
        shadowRenderPower = 3,
    },
    schoen = {
        blurEnabled       = true,
        blurSize          = 8,
        blurPasses        = 3,
        blurXray          = false,
        blurPopups        = true,
        shadowEnabled     = true,
        shadowRange       = 24,
        shadowRenderPower = 3,
    },
}

for name, wert in pairs(stufen[leistung] or stufen.normal) do
    vars[name] = wert
end

return vars
