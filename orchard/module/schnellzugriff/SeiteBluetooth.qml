import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.dienste
import qs.bausteine

// Geräte koppeln, verbinden, vergessen; mit Akkustand.
ColumnLayout {
    id: wurzel

    property string fehler: ""
    signal zurueck
    spacing: 6
    Component.onCompleted: Netz.btSuchende++
    Component.onDestruction: Netz.btSuchende--

    Kopf {
        titel: "Bluetooth"
        schalterDa: Netz.btDa
        an: Netz.btAn
        onUmgeschaltet: neu => Netz.schalteBt(neu)
        onZurueck: wurzel.zurueck()
    }
    Hinweis {
        visible: Netz.btGeraete.length === 0
        symbol: Netz.btAn ? "bluetooth_searching" : "bluetooth_disabled"
        text: !Netz.btDa ? Sprache.t("Dieses Gerät hat kein Bluetooth.", "This device has no Bluetooth.") : Netz.btAn ? Sprache.t("Suche Geräte …", "Looking for devices …") : Sprache.t("Bluetooth ist aus.", "Bluetooth is off.")
    }
    Schrift {
        visible: wurzel.fehler !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 12
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: wurzel.fehler
    }
    Repeater {
        model: ScriptModel {
            values: Netz.btGeraete
        }
        Eintrag {
            id: geraet
            required property var modelData
            readonly property var g: modelData
            readonly property bool beschaeftigt: g.pairing || g.state === BluetoothDeviceState.Connecting || g.state === BluetoothDeviceState.Disconnecting
            symbol: Netz.btSymbol(g)
            text: g.name
            an: g.connected
            ruht: beschaeftigt
            zeile: g.pairing ? Sprache.t("Kopple …", "Pairing …") : beschaeftigt ? Sprache.t("Einen Moment …", "One moment …") : g.connected ? Sprache.t("Verbunden", "Connected") : g.paired ? Sprache.t("Gekoppelt", "Paired") : Sprache.t("Neu – antippen koppelt", "New – tap to pair")
            onGewaehlt: {
                if (g.connected)
                    g.disconnect();
                else if (g.paired)
                    g.connect();
                else {
                    wurzel.fehler = "";
                    g.trusted = true;
                    g.pair();
                }
            }
            Connections {
                target: geraet.g
                function onPairingChanged() {
                    if (!geraet.g.pairing && !geraet.g.paired)
                        wurzel.fehler = Sprache.t("Koppeln hat nicht geklappt. Geräte mit PIN gehen im Terminal: bluetoothctl", "Pairing failed. Devices with a PIN work in the terminal: bluetoothctl");
                }
                function onPairedChanged() {
                    wurzel.fehler = "";
                    if (geraet.g.paired && !geraet.g.connected)
                        geraet.g.connect();
                }
            }
            Ring {
                visible: geraet.g.connected && geraet.g.batteryAvailable
                width: 32
                height: 32
                dicke: 3
                wert: geraet.g.battery
                farbe: geraet.g.battery <= 0.15 ? Optik.warnung : Optik.akzent
                Schrift {
                    anchors.centerIn: parent
                    text: Math.round(geraet.g.battery * 100)
                    groesse: 10
                    font.weight: Font.DemiBold
                }
            }
            Knopf {
                visible: geraet.g.paired
                height: 32
                width: 32
                radius: 16
                flach: true
                symbol: "delete"
                symbolGroesse: 17
                Accessible.name: Sprache.t("Vergessen", "Forget")
                onGedrueckt: geraet.g.forget()
            }
        }
    }
}
