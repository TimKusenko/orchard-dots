import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import qs.dienste
import qs.bausteine

// Bluetooth im Kontrollzentrum: meine Geräte und Geräte in der Nähe getrennt, mit Namen, Typ und Akku.
// Antippen verbindet/trennt/koppelt; „…“ öffnet Umbenennen und Vergessen.
ColumnLayout {
    id: wurzel

    property string fehler: ""
    property string offen: "" // Adresse des Geräts mit offenen Optionen
    readonly property var meine: Netz.btGeraete.filter(g => g.paired)
    readonly property var neue: Netz.btGeraete.filter(g => !g.paired).slice(0, 12)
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
        visible: !Netz.btAn || !Netz.btDa
        symbol: "bluetooth_disabled"
        text: !Netz.btDa ? Sprache.t("Dieses Gerät hat kein Bluetooth.", "This device has no Bluetooth.") : Sprache.t("Bluetooth ist aus.", "Bluetooth is off.")
    }
    Schrift {
        visible: wurzel.fehler !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 12
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: wurzel.fehler
    }
    Ueberschrift {
        visible: Netz.btAn && wurzel.meine.length > 0
        text: Sprache.t("Meine Geräte", "My devices")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.meine
        }
        delegate: geraetEintrag
    }
    Ueberschrift {
        visible: Netz.btAn
        text: Sprache.t("Geräte in der Nähe", "Devices nearby")
    }
    Repeater {
        model: ScriptModel {
            values: wurzel.neue
        }
        delegate: geraetEintrag
    }
    RowLayout {
        visible: Netz.btAn && wurzel.neue.length === 0
        Layout.fillWidth: true
        Layout.leftMargin: 12
        spacing: 8
        Symbol {
            name: "bluetooth_searching"
            groesse: 18
            color: Optik.leise
        }
        Schrift {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Suche … Kopfhörer zum Koppeln bereit machen (meist Knopf am Etui gedrückt halten).", "Searching … Put headphones in pairing mode (usually hold the button on the case).")
        }
    }
    Schrift {
        visible: Netz.btAn && Netz.btUnbenannt > 0
        Layout.fillWidth: true
        Layout.leftMargin: 12
        leise: true
        groesse: Optik.klein
        text: Netz.btUnbenannt + Sprache.t(" weitere ohne Namen ausgeblendet", " more without a name hidden")
    }
    Knopf {
        Layout.alignment: Qt.AlignRight
        flach: true
        symbol: "settings"
        text: Sprache.t("Bluetooth-Einstellungen", "Bluetooth settings")
        onGedrueckt: Flaechen.oeffne("einstellungen", "bluetooth")
    }

    Component {
        id: geraetEintrag
        ColumnLayout {
            id: geraet
            required property var modelData
            readonly property var g: modelData
            readonly property bool beschaeftigt: g.pairing || g.state === BluetoothDeviceState.Connecting || g.state === BluetoothDeviceState.Disconnecting
            readonly property bool zeigt: wurzel.offen === g.address
            readonly property real akku: Netz.btAkku(g)
            property bool umbenennen: false
            property bool sicher: false // „Vergessen“ will zweimal gedrückt sein
            Layout.fillWidth: true
            spacing: 4
            onZeigtChanged: if (!zeigt) {
                umbenennen = false;
                sicher = false;
            }

            Eintrag {
                symbol: Netz.btSymbol(geraet.g)
                text: Netz.btName(geraet.g)
                an: geraet.g.connected
                ruht: geraet.beschaeftigt
                zeile: {
                    const g = geraet.g;
                    const typ = Netz.btTyp(g);
                    const status = g.pairing ? Sprache.t("Kopple …", "Pairing …") : geraet.beschaeftigt ? Sprache.t("Einen Moment …", "One moment …") : g.connected ? Sprache.t("Verbunden", "Connected") : g.paired ? Sprache.t("Nicht verbunden", "Not connected") : Sprache.t("Antippen koppelt", "Tap to pair");
                    return (typ.symbol !== "bluetooth" && Netz.btBenannt(g) ? Sprache.t(typ.de, typ.en) + " · " : "") + status;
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
                Ring {
                    visible: geraet.akku >= 0 && geraet.g.connected
                    width: 32
                    height: 32
                    dicke: 3
                    wert: Math.max(0, geraet.akku)
                    farbe: geraet.akku <= 0.15 ? Optik.warnung : Optik.akzent
                    Schrift {
                        anchors.centerIn: parent
                        text: Math.round(geraet.akku * 100)
                        groesse: 10
                        font.weight: Font.DemiBold
                    }
                }
                Knopf {
                    visible: geraet.g.paired
                    height: 32
                    width: 32
                    radius: 16
                    flach: !geraet.zeigt
                    aktiv: geraet.zeigt
                    symbol: "more_horiz"
                    symbolGroesse: 18
                    Accessible.name: Sprache.t("Optionen", "Options")
                    onGedrueckt: wurzel.offen = geraet.zeigt ? "" : geraet.g.address
                }
            }
            // Optionen unter dem Gerät: Umbenennen, Vergessen.
            RowLayout {
                visible: geraet.zeigt && !geraet.umbenennen
                Layout.fillWidth: true
                Layout.leftMargin: 52
                spacing: 6
                Knopf {
                    symbol: geraet.g.connected ? "link_off" : "link"
                    text: geraet.g.connected ? Sprache.t("Trennen", "Disconnect") : Sprache.t("Verbinden", "Connect")
                    onGedrueckt: geraet.g.connected ? geraet.g.disconnect() : geraet.g.connect()
                }
                Knopf {
                    symbol: "edit"
                    Accessible.name: Sprache.t("Umbenennen", "Rename")
                    onGedrueckt: {
                        geraet.umbenennen = true;
                        name.text = Netz.btName(geraet.g);
                    }
                }
                Knopf {
                    symbol: "delete"
                    text: geraet.sicher ? Sprache.t("Wirklich?", "Sure?") : ""
                    farbe: geraet.sicher ? Optik.warnung : "transparent"
                    Accessible.name: Sprache.t("Vergessen", "Forget")
                    onGedrueckt: {
                        if (!geraet.sicher) {
                            geraet.sicher = true;
                            return;
                        }
                        wurzel.offen = "";
                        geraet.g.forget();
                    }
                }
            }
            RowLayout {
                visible: geraet.zeigt && geraet.umbenennen
                Layout.fillWidth: true
                Layout.leftMargin: 52
                spacing: 6
                Suchfeld {
                    id: name
                    Layout.fillWidth: true
                    symbol: "edit"
                    hinweis: Sprache.t("Name", "Name")
                    onVisibleChanged: if (visible) {
                        feld.forceActiveFocus();
                        feld.selectAll();
                    }
                    onAngenommen: fertig.gedrueckt()
                }
                Knopf {
                    id: fertig
                    aktiv: true
                    symbol: "check"
                    Accessible.name: Sprache.t("Übernehmen", "Apply")
                    onGedrueckt: {
                        Netz.btUmbenennen(geraet.g, name.text);
                        geraet.umbenennen = false;
                    }
                }
            }
            Connections {
                target: geraet.g
                function onPairingChanged() {
                    if (!geraet.g.pairing && !geraet.g.paired)
                        wurzel.fehler = Sprache.t("Koppeln hat nicht geklappt. Geräte mit PIN gehen in den Bluetooth-Einstellungen.", "Pairing failed. Devices with a PIN work in the Bluetooth settings.");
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
