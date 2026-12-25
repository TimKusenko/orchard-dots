import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.dienste
import qs.bausteine

// Einstellungen → Bluetooth: ein/aus, meine Geräte und Geräte in der Nähe getrennt – mit lesbarem Namen,
// Gerätetyp und Akkustand. Verbinden, Trennen, Umbenennen, Entfernen. Gesucht wird nur, solange die
// Seite offen ist (Netz.btSuchende).
ColumnLayout {
    id: wurzel

    property string fehler: ""
    property string umbenennen: "" // Adresse des Geräts, das gerade umbenannt wird
    property bool zeigeAlle: false // auch Geräte ohne Namen
    readonly property var gekoppelt: Netz.btGeraete.filter(g => g.paired)
    readonly property var neu: (zeigeAlle ? Netz._btAlle.filter(g => !g.paired) : Netz.btGeraete.filter(g => !g.paired)).slice(0, zeigeAlle ? 40 : 20)
    // Kopfhörer melden ihren Akku erst, wenn BlueZ das darf (Experimental).
    readonly property bool akkuFehlt: Netz.btExperimentell === false && gekoppelt.some(g => Netz.btTyp(g).symbol === "headphones" && Netz.btAkku(g) < 0)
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
        visible: Netz.btAn && wurzel.gekoppelt.length > 0
        text: Sprache.t("Meine Geräte", "My devices")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.gekoppelt
        }
        delegate: geraetZeile
    }
    Zeile {
        visible: Netz.btAn && wurzel.akkuFehlt
        symbol: "battery_unknown"
        titel: Sprache.t("Akkustand von Kopfhörern", "Battery level of headphones")
        zeile: Sprache.t("Viele Kopfhörer melden ihn erst nach einer Systemeinstellung (einmal mit Passwort).", "Many headphones only report it after a system setting (once, with your password).")
        Knopf {
            text: Sprache.t("Einschalten", "Turn on")
            onGedrueckt: Netz.btAkkuFreischalten()
        }
    }
    Ueberschrift {
        visible: Netz.btAn
        text: Sprache.t("Geräte in der Nähe", "Devices nearby")
    }
    Schrift {
        visible: Netz.btAn && wurzel.neu.length === 0
        Layout.fillWidth: true
        Layout.leftMargin: 44
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Suche Geräte … Das Gerät muss bereit zum Koppeln sein (bei Kopfhörern meist den Knopf am Etui gedrückt halten).", "Looking for devices … The device must be ready to pair (for headphones, usually hold the button on the case).")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.neu
        }
        delegate: geraetZeile
    }
    Zeile {
        visible: Netz.btAn && (Netz.btUnbenannt > 0 || wurzel.zeigeAlle)
        symbol: "visibility"
        titel: wurzel.zeigeAlle ? Sprache.t("Alle Geräte werden gezeigt", "Showing all devices") : Netz.btUnbenannt + Sprache.t(" Geräte ohne Namen ausgeblendet", " devices without a name hidden")
        zeile: Sprache.t("Meist Telefone, Uhren und Ähnliches, die nur kurz senden.", "Mostly phones, watches and the like that only broadcast briefly.")
        Knopf {
            text: wurzel.zeigeAlle ? Sprache.t("Ausblenden", "Hide") : Sprache.t("Zeigen", "Show")
            onGedrueckt: wurzel.zeigeAlle = !wurzel.zeigeAlle
        }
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
        ColumnLayout {
            id: geraet
            required property var modelData
            readonly property var g: modelData
            readonly property bool beschaeftigt: g.pairing || g.state === BluetoothDeviceState.Connecting || g.state === BluetoothDeviceState.Disconnecting
            readonly property real akku: Netz.btAkku(g)
            readonly property bool nenne: wurzel.umbenennen === g.address
            Layout.fillWidth: true
            spacing: 4
            Zeile {
                klickbar: !geraet.beschaeftigt
                symbol: Netz.btSymbol(geraet.g)
                an: geraet.g.connected
                titel: Netz.btName(geraet.g)
                zeile: {
                    const g = geraet.g;
                    const typ = Netz.btTyp(g);
                    const teile = typ.symbol !== "bluetooth" && Netz.btBenannt(g) ? [Sprache.t(typ.de, typ.en)] : [];
                    teile.push(g.pairing ? Sprache.t("Kopple …", "Pairing …") : geraet.beschaeftigt ? Sprache.t("Einen Moment …", "One moment …") : g.connected ? Sprache.t("Verbunden", "Connected") : g.paired ? Sprache.t("Nicht verbunden – klicken verbindet", "Not connected – click to connect") : Sprache.t("Klicken koppelt", "Click to pair"));
                    if (geraet.akku >= 0 && g.connected)
                        teile.push(Sprache.t("Akku ", "Battery ") + Math.round(geraet.akku * 100) + " %");
                    return teile.join(" · ");
                }
                onGewaehlt: {
                    const g = geraet.g;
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
                Knopf {
                    visible: geraet.g.connected
                    text: Sprache.t("Trennen", "Disconnect")
                    onGedrueckt: geraet.g.disconnect()
                }
                Knopf {
                    visible: geraet.g.paired
                    flach: true
                    symbol: "edit"
                    Accessible.name: Sprache.t("Umbenennen", "Rename")
                    onGedrueckt: {
                        wurzel.umbenennen = geraet.nenne ? "" : geraet.g.address;
                        name.text = Netz.btName(geraet.g);
                    }
                }
                Bestaetigen {
                    visible: geraet.g.paired
                    text: Sprache.t("Entfernen", "Remove")
                    frage: Sprache.t("Kopplung lösen?", "Unpair?")
                    onBestaetigt: geraet.g.forget()
                }
            }
            RowLayout {
                visible: geraet.nenne
                Layout.fillWidth: true
                Layout.leftMargin: 44
                spacing: 8
                Suchfeld {
                    id: name
                    Layout.fillWidth: true
                    symbol: "edit"
                    hinweis: Sprache.t("Neuer Name (leer: Name des Geräts)", "New name (empty: the device’s own name)")
                    onVisibleChanged: if (visible) {
                        feld.forceActiveFocus();
                        feld.selectAll();
                    }
                    onAngenommen: uebernehmen.gedrueckt()
                }
                Knopf {
                    id: uebernehmen
                    aktiv: true
                    text: Sprache.t("Übernehmen", "Apply")
                    onGedrueckt: {
                        Netz.btUmbenennen(geraet.g, name.text);
                        wurzel.umbenennen = "";
                    }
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
        }
    }
}
