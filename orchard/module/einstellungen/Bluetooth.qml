import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.dienste
import qs.bausteine

// Einstellungen → Bluetooth: ein/aus, gekoppelte Geräte, neue Geräte suchen und koppeln, Akkustand, vergessen.
// Gesucht wird nur, solange die Seite offen ist (Netz.btSuchende).
ColumnLayout {
    id: wurzel

    property string fehler: ""
    readonly property var gekoppelt: Netz.btGeraete.filter(g => g.paired)
    readonly property var neu: Netz.btGeraete.filter(g => !g.paired)
    spacing: 4
    Component.onCompleted: Netz.btSuchende++
    Component.onDestruction: Netz.btSuchende--

    Zeile {
        symbol: Netz.btAn ? "bluetooth" : "bluetooth_disabled"
        an: Netz.btAn
        titel: "Bluetooth"
        zeile: !Netz.btDa ? Sprache.t("Dieses Gerät hat kein Bluetooth.", "This device has no Bluetooth.") : !Netz.btAn ? Sprache.t("Aus", "Off") : Sprache.t("Sichtbar als „", "Visible as “") + (Netz.bt?.name ?? "") + Sprache.t("“, solange diese Seite offen ist", "” while this page is open")
        Schalter {
            visible: Netz.btDa
            an: Netz.btAn
            name: "Bluetooth"
            onUmgeschaltet: neu => Netz.schalteBt(neu)
        }
    }
    Schrift {
        visible: wurzel.fehler !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 44
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: wurzel.fehler
    }
    Ueberschrift {
        visible: wurzel.gekoppelt.length > 0
        text: Sprache.t("Meine Geräte", "My devices")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.gekoppelt
        }
        delegate: geraetZeile
    }
    Ueberschrift {
        visible: Netz.btAn
        text: Sprache.t("Geräte in der Nähe", "Devices nearby")
    }
    Schrift {
        visible: Netz.btAn && wurzel.neu.length === 0
        Layout.leftMargin: 44
        leise: true
        text: Sprache.t("Suche Geräte … Das Gerät muss bereit zum Koppeln sein.", "Looking for devices … The device must be ready to pair.")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.neu.slice(0, 20)
        }
        delegate: geraetZeile
    }
    Zeile {
        visible: Netz.btDa
        symbol: "terminal"
        titel: Sprache.t("Geräte mit PIN", "Devices with a PIN")
        zeile: Sprache.t("Tastaturen und ältere Geräte koppeln im Terminal mit bluetoothctl.", "Keyboards and older devices pair in a terminal with bluetoothctl.")
        Knopf {
            text: Sprache.t("Öffnen", "Open")
            onGedrueckt: Quickshell.execDetached(["kitty", "-e", "bluetoothctl"])
        }
    }

    Component {
        id: geraetZeile
        Zeile {
            id: geraet
            required property var modelData
            readonly property var g: modelData
            readonly property bool beschaeftigt: g.pairing || g.state === BluetoothDeviceState.Connecting || g.state === BluetoothDeviceState.Disconnecting
            klickbar: !beschaeftigt
            symbol: Netz.btSymbol(g)
            an: g.connected
            titel: g.name
            zeile: g.pairing ? Sprache.t("Kopple …", "Pairing …") : beschaeftigt ? Sprache.t("Einen Moment …", "One moment …") : g.connected ? Sprache.t("Verbunden", "Connected") + (g.batteryAvailable ? " · " + Sprache.t("Akku ", "Battery ") + Math.round(g.battery * 100) + " %" : "") : g.paired ? Sprache.t("Nicht verbunden – klicken verbindet", "Not connected – click to connect") : Sprache.t("Klicken koppelt", "Click to pair")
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
                        wurzel.fehler = Sprache.t("Koppeln hat nicht geklappt. Geräte mit PIN: unten im Terminal.", "Pairing failed. Devices with a PIN: in the terminal below.");
                }
                function onPairedChanged() {
                    wurzel.fehler = "";
                    if (geraet.g.paired && !geraet.g.connected)
                        geraet.g.connect();
                }
            }
            Knopf {
                visible: geraet.g.connected
                text: Sprache.t("Trennen", "Disconnect")
                onGedrueckt: geraet.g.disconnect()
            }
            Bestaetigen {
                visible: geraet.g.paired
                text: Sprache.t("Entfernen", "Remove")
                frage: Sprache.t("Kopplung lösen?", "Unpair?")
                onBestaetigt: geraet.g.forget()
            }
        }
    }
}
