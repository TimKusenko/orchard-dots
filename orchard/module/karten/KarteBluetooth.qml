import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Verbundene Geräte mit Akkustand.
Item {
    id: wurzel

    implicitHeight: spalte.implicitHeight + 28
    Column {
        id: spalte
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 8
        Kartenkopf {
            width: parent.width
            symbol: Netz.btAn ? "bluetooth" : "bluetooth_disabled"
            text: "Bluetooth"
            zeile: !Netz.btDa ? Sprache.t("Nicht vorhanden", "Not available") : !Netz.btAn ? Sprache.t("Aus", "Off") : Netz.btVerbunden.length > 0 ? Netz.btVerbunden.length + Sprache.t(" verbunden", " connected") : Sprache.t("An", "On")
            an: Netz.btAn
            schalterDa: Netz.btDa
            onUmgeschaltet: neu => Netz.schalteBt(neu)
            onGewaehlt: Flaechen.oeffne("schnellzugriff", "bluetooth")
        }
        Schrift {
            visible: Netz.btVerbunden.length === 0
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: !Netz.btDa ? Sprache.t("Dieses Gerät hat kein Bluetooth. Ein USB-Stick rüstet es nach.", "This device has no Bluetooth. A USB adapter can add it.") : !Netz.btAn ? Sprache.t("Einschalten, um Kopfhörer oder Maus zu verbinden.", "Turn it on to connect headphones or a mouse.") : Sprache.t("Gerade ist kein Gerät verbunden.", "No device is connected right now.")
        }
        Repeater {
            model: ScriptModel {
                values: Netz.btVerbunden.slice(0, 3)
            }
            Item {
                id: geraet
                required property var modelData
                readonly property bool knapp: modelData.battery <= 0.15
                width: spalte.width
                height: 32
                Symbol {
                    id: bild
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    name: Netz.btSymbol(geraet.modelData)
                    groesse: 20
                }
                Schrift {
                    anchors {
                        left: bild.right
                        right: ring.left
                        leftMargin: 19
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    text: geraet.modelData.name
                }
                Ring {
                    id: ring
                    visible: geraet.modelData.batteryAvailable
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    dicke: 3
                    wert: geraet.modelData.battery
                    farbe: geraet.knapp ? Optik.warnung : Optik.akzent
                    Schrift {
                        anchors.centerIn: parent
                        text: Math.round(geraet.modelData.battery * 100)
                        groesse: 10
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
    }
}
