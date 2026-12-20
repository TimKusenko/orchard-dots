import Quickshell
import qs.dienste

// Jemand könnte diesen Bildschirm sehen: steht immer da, solange der Fernzugriff läuft.
Baustein {
    da: Geraete.fern !== null
    warnt: (Geraete.fern?.verbunden ?? 0) > 0
    symbol: "screen_share"
    symbolVoll: true
    symbolFarbe: warnt ? vorn : Optik.warnung
    text: warnt ? Sprache.t("Verbunden", "Connected") : Sprache.t("Fernzugriff", "Remote")
    name: warnt ? Sprache.t("Jemand sieht diesen Bildschirm", "Someone is viewing this screen") : Sprache.t("Fernzugriff ist an", "Remote access is on")
    onGedrueckt: Quickshell.execDetached(["orchard-app", "infrastruktur", "fernzugriff"])
}
