import Quickshell
import qs.dienste

Baustein {
    da: Geraete.warnungen.length > 0
    symbol: "warning"
    symbolVoll: true
    symbolFarbe: Optik.warnung
    text: Geraete.warnungen.length
    mindest: wunsch
    onGedrueckt: Quickshell.execDetached(["orchard-app", "infrastruktur"])
}
