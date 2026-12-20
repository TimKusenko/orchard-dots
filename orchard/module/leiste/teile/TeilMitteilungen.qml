import qs.dienste

Baustein {
    readonly property int n: Mitteilungen.verlauf.length
    symbol: Mitteilungen.ruhe ? "notifications_off" : "notifications"
    symbolVoll: n > 0
    text: n > 0 ? (n > 99 ? "99+" : n) : ""
    onGedrueckt: leiste.geh("schnellzugriff", "mitteilungen")
    onRechts: Einstellungen.setze("mitteilungen.ruhe", !Mitteilungen.ruhe)
}
