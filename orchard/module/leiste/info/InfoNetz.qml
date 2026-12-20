import QtQuick
import qs.dienste
import qs.bausteine

Column {
    id: wurzel
    width: 280
    spacing: 12

    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    InfoKopf {
        width: parent.width
        symbol: Netz.symbol
        an: Netz.verbunden
        titel: Netz.kabel ? Sprache.t("Kabel", "Wired") : Netz.netz?.name ?? Sprache.t("Nicht verbunden", "Not connected")
        zeile: Netz.kabel ? Sprache.t("Verbunden", "Connected") : Netz.netz ? Sprache.t("WLAN, Empfang ", "Wi-Fi, signal ") + Math.round(Netz.netz.signalStrength * 100) + " %" : !Netz.wlanDa ? Sprache.t("Kein WLAN-Gerät", "No Wi-Fi device") : Netz.wlanAn ? Sprache.t("WLAN ist an", "Wi-Fi is on") : Sprache.t("WLAN ist aus", "Wi-Fi is off")
        Schalter {
            visible: Netz.wlanDa
            an: Netz.wlanAn
            name: Sprache.t("WLAN", "Wi-Fi")
            onUmgeschaltet: neu => Netz.schalte(neu)
        }
    }
    Row {
        visible: Netz.verbunden
        spacing: 10
        InfoZahl {
            width: 135
            symbol: "arrow_downward"
            name: Sprache.t("Empfangen", "Download")
            wert: System.menge(System.runter) + "/s"
        }
        InfoZahl {
            width: 135
            symbol: "arrow_upward"
            name: Sprache.t("Senden", "Upload")
            wert: System.menge(System.rauf) + "/s"
        }
    }
}
