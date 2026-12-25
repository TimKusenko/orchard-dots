import Quickshell.Bluetooth
import qs.dienste

Baustein {
    readonly property bool an: Netz.bt?.enabled ?? false
    readonly property var verbunden: an ? Bluetooth.devices.values.filter(g => g.connected) : []

    da: Netz.bt !== null
    info: "Bluetooth"
    symbol: !an ? "bluetooth_disabled" : verbunden.length > 0 ? "bluetooth_connected" : "bluetooth"
    gefuellt: verbunden.length > 0
    textLaenge: 80
    text: !leiste.beschriftung ? "" : !an ? Sprache.t("Aus", "Off") : (verbunden.length > 0 ? Netz.btName(verbunden[0]) : "")
    onGedrueckt: leiste.geh("schnellzugriff", "bluetooth")
    onMittig: Netz.bt.enabled = !an
}
