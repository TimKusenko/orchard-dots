import QtQuick
import qs.dienste

Baustein {
    mitGrund: false
    info: "Wetter"
    da: Wetter.da
    symbol: da ? Wetter.symbol(Wetter.daten.code, Wetter.daten.tag) : ""
    symbolVoll: true
    symbolFarbe: leiste.farbig ? leiste.akzent : leiste.text
    text: da ? Wetter.daten.grad + (Wetter.fahrenheit ? " °F" : " °C") : ""
    name: da ? Wetter.daten.ort + ", " + text + ", " + Wetter.wort(Wetter.daten.code) : ""
    offen: Flaechen.offen === "uebersicht" && Flaechen.seite === "wetter"
    onGedrueckt: leiste.geh("uebersicht", "wetter")
    Component.onCompleted: Wetter.gebraucht++
    Component.onDestruction: Wetter.gebraucht--
}
