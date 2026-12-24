.pragma library

// WMO-Wettercode → Art des selbst gezeichneten Symbols (WetterSymbol.qml).
// klar, teils, wolke, nebel, niesel, regen, schnee, gewitter
function art(code) {
    if (code === 0)
        return "klar";
    if (code <= 2)
        return "teils";
    if (code === 3)
        return "wolke";
    if (code <= 48)
        return "nebel";
    if (code >= 95)
        return "gewitter";
    if (code >= 71 && code <= 77 || code === 85 || code === 86)
        return "schnee";
    if (code <= 57)
        return "niesel";
    return "regen";
}
