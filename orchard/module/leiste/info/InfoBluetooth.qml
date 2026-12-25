import QtQuick
import Quickshell.Bluetooth
import qs.dienste
import qs.bausteine

Column {
    id: wurzel
    readonly property bool an: Netz.bt?.enabled ?? false
    readonly property var gekoppelt: an ? Bluetooth.devices.values.filter(g => g.paired || g.connected).sort((a, b) => b.connected - a.connected).slice(0, 4) : []
    readonly property var verbunden: gekoppelt.filter(g => g.connected)
    width: 280
    spacing: 12

    InfoKopf {
        width: parent.width
        symbol: wurzel.an ? "bluetooth" : "bluetooth_disabled"
        an: wurzel.an
        titel: "Bluetooth"
        zeile: !wurzel.an ? Sprache.t("Aus", "Off") : wurzel.verbunden.length > 0 ? wurzel.verbunden.map(g => Netz.btName(g)).join(", ") : Sprache.t("Nichts verbunden", "Nothing connected")
        Schalter {
            an: wurzel.an
            name: "Bluetooth"
            onUmgeschaltet: neu => Netz.bt.enabled = neu
        }
    }
    Karte {
        visible: wurzel.gekoppelt.length > 0
        width: parent.width
        height: liste.height + 8
        Column {
            id: liste
            x: 4
            y: 4
            width: parent.width - 8
            Repeater {
                model: wurzel.gekoppelt
                Item {
                    id: zeile
                    required property var modelData
                    width: liste.width
                    height: 36
                    Schrift {
                        anchors {
                            left: parent.left
                            leftMargin: 10
                            right: stand.left
                            rightMargin: 8
                            verticalCenter: parent.verticalCenter
                        }
                        text: Netz.btName(zeile.modelData)
                    }
                    Schrift {
                        id: stand
                        anchors.right: tat.left
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        leise: true
                        groesse: Optik.klein
                        text: zeile.modelData.batteryAvailable ? Math.round(zeile.modelData.battery * 100) + " %" : ""
                    }
                    Knopf {
                        id: tat
                        anchors.right: parent.right
                        anchors.rightMargin: 3
                        anchors.verticalCenter: parent.verticalCenter
                        height: 28
                        flach: !zeile.modelData.connected
                        aktiv: zeile.modelData.connected
                        symbol: zeile.modelData.connected ? "link" : "add_link"
                        symbolGroesse: 16
                        Accessible.name: zeile.modelData.connected ? Sprache.t("Trennen", "Disconnect") : Sprache.t("Verbinden", "Connect")
                        onGedrueckt: zeile.modelData.connected = !zeile.modelData.connected
                    }
                }
            }
        }
    }
}
