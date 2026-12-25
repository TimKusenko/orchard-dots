import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.dienste
import qs.bausteine

// Einstellungen → WLAN: ein/aus, Verbindung mit Einzelheiten, Netze in der Nähe, verstecktes Netz, Flugmodus.
// Gesucht wird nur, solange die Seite offen ist (Netz.suchende).
ColumnLayout {
    id: wurzel

    property var gewaehlt: null
    property string fehler: ""
    spacing: 4
    Component.onCompleted: {
        Netz.suchende++;
        Netz.zuschauer++;
    }
    Component.onDestruction: {
        Netz.suchende--;
        Netz.zuschauer--;
    }

    Zeile {
        symbol: Netz.wlanDa && Netz.wlanAn ? "wifi" : "wifi_off"
        an: Netz.wlanDa && Netz.wlanAn
        titel: Sprache.t("WLAN", "Wi-Fi")
        zeile: !Netz.wlanDa ? Sprache.t("Dieses Gerät hat kein WLAN.", "This device has no Wi-Fi.") : Netz.netz ? Sprache.t("Verbunden mit ", "Connected to ") + Netz.netz.name : Netz.wlanAn ? Sprache.t("Nicht verbunden", "Not connected") : Sprache.t("Aus", "Off")
        Schalter {
            visible: Netz.wlanDa
            an: Netz.wlanAn
            name: Sprache.t("WLAN", "Wi-Fi")
            onUmgeschaltet: neu => Netz.schalte(neu)
        }
    }
    Zeile {
        visible: Netz.wlanDa || Netz.btDa
        symbol: "flight"
        an: Netz.flug
        titel: Sprache.t("Flugmodus", "Airplane mode")
        zeile: Sprache.t("Schaltet WLAN und Bluetooth aus.", "Turns off Wi-Fi and Bluetooth.")
        Schalter {
            an: Netz.flug
            name: Sprache.t("Flugmodus", "Airplane mode")
            onUmgeschaltet: Netz.flugUm()
        }
    }

    // Aktuelle Verbindung mit Einzelheiten
    Ueberschrift {
        visible: Netz.verbunden
        text: Sprache.t("Verbindung", "Connection")
    }
    Zeile {
        visible: Netz.kabel !== null
        symbol: "lan"
        an: true
        titel: Sprache.t("Kabel", "Wired")
        zeile: Netz.kabel ? Netz.kabel.name : ""
    }
    ColumnLayout {
        visible: Netz.verbunden
        Layout.fillWidth: true
        Layout.leftMargin: 44
        spacing: 2
        Repeater {
            model: [[Sprache.t("Netz", "Network"), Netz.kabel ? Sprache.t("Kabel", "Wired") : Netz.netz?.name ?? ""], [Sprache.t("Adresse", "Address"), Netz.adresse], [Sprache.t("Frequenz", "Band"), Netz.kabel ? "" : Netz.band], [Sprache.t("Signal", "Signal"), Netz.netz && !Netz.kabel ? Math.round(Netz.netz.signalStrength * 100) + " %" : ""], [Sprache.t("Gerade", "Right now"), "↓ " + Netz.tempo(Netz.ab) + "   ↑ " + Netz.tempo(Netz.auf)], [Sprache.t("Schnittstelle", "Interface"), Netz.schnittstelle]].filter(z => z[1] !== "")
            delegate: Item {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 22
                Schrift {
                    width: 120
                    leise: true
                    groesse: Optik.klein
                    text: parent.modelData[0]
                }
                Schrift {
                    x: 130
                    width: parent.width - 130
                    groesse: Optik.klein
                    elide: Text.ElideRight
                    font.features: ({ tnum: 1 })
                    text: parent.modelData[1]
                }
            }
        }
    }

    // Netze in der Nähe
    Ueberschrift {
        visible: Netz.wlanDa && Netz.wlanAn
        text: Sprache.t("Netze in der Nähe", "Networks nearby")
    }
    Schrift {
        visible: Netz.wlanDa && Netz.wlanAn && Netz.netze.length === 0
        Layout.leftMargin: 44
        leise: true
        text: Sprache.t("Suche Netze …", "Looking for networks …")
    }
    Repeater {
        model: ScriptModel {
            values: Netz.netze.slice(0, 30)
        }
        ColumnLayout {
            id: netz
            required property var modelData
            readonly property var n: modelData
            readonly property bool offen: wurzel.gewaehlt === n
            Layout.fillWidth: true
            spacing: 4
            function waehle() {
                wurzel.fehler = "";
                if (offen)
                    wurzel.gewaehlt = null;
                else if (n.connected || Netz.brauchtKonto(n) && !n.known)
                    wurzel.gewaehlt = n;
                else if (n.known || Netz.offenesNetz(n))
                    n.connect();
                else
                    wurzel.gewaehlt = n;
            }
            Connections {
                target: netz.n
                function onConnectionFailed(grund) {
                    wurzel.gewaehlt = netz.n;
                    wurzel.fehler = grund === ConnectionFailReason.NoSecrets || grund === ConnectionFailReason.WifiAuthTimeout ? Sprache.t("Das Passwort stimmt nicht.", "Wrong password.") : Sprache.t("Verbindung fehlgeschlagen.", "Could not connect.");
                }
                function onConnectedChanged() {
                    if (netz.n.connected && netz.offen)
                        wurzel.gewaehlt = null;
                }
            }
            Zeile {
                klickbar: true
                symbol: Netz.balken(netz.n.signalStrength)
                an: netz.n.connected
                titel: netz.n.name
                zeile: netz.n.stateChanging ? Sprache.t("Verbinde …", "Connecting …") : netz.n.connected ? Sprache.t("Verbunden", "Connected") : netz.n.known ? Sprache.t("Gespeichert", "Saved") : Netz.offenesNetz(netz.n) ? Sprache.t("Offen – ohne Verschlüsselung", "Open – not encrypted") : ""
                onGewaehlt: netz.waehle()
                Symbol {
                    visible: !Netz.offenesNetz(netz.n)
                    name: "lock"
                    groesse: 15
                    color: Optik.leise
                }
                Symbol {
                    name: netz.offen ? "expand_less" : "chevron_right"
                    color: Optik.leise
                }
            }
            ColumnLayout {
                visible: netz.offen
                Layout.fillWidth: true
                Layout.leftMargin: 44
                Layout.bottomMargin: 6
                spacing: 6
                Schrift {
                    visible: wurzel.fehler !== ""
                    text: wurzel.fehler
                    color: Optik.warnung
                }
                Schrift {
                    visible: Netz.brauchtKonto(netz.n) && !netz.n.known
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    leise: true
                    text: Sprache.t("Dieses Netz braucht Benutzername und Passwort. Unten „Erweitert“ richtet es im Terminal ein.", "This network needs a user name and password. “Advanced” below sets it up in a terminal.")
                }
                RowLayout {
                    visible: !netz.n.connected && !Netz.offenesNetz(netz.n) && !Netz.brauchtKonto(netz.n)
                    Suchfeld {
                        id: passwort
                        Layout.fillWidth: true
                        symbol: "key"
                        geheim: true
                        hinweis: Sprache.t("Passwort", "Password")
                        onVisibleChanged: if (visible)
                            feld.forceActiveFocus()
                        onAngenommen: verbinden.gedrueckt()
                    }
                    Knopf {
                        id: verbinden
                        text: Sprache.t("Verbinden", "Connect")
                        aktiv: true
                        enabled: passwort.text.length >= 8
                        onGedrueckt: {
                            if (passwort.text.length < 8)
                                return;
                            wurzel.fehler = "";
                            netz.n.connectWithPsk(passwort.text);
                            passwort.text = "";
                        }
                    }
                }
                RowLayout {
                    spacing: 6
                    Knopf {
                        visible: netz.n.connected
                        text: Sprache.t("Trennen", "Disconnect")
                        onGedrueckt: netz.n.disconnect()
                    }
                    Bestaetigen {
                        visible: netz.n.known
                        text: Sprache.t("Vergessen", "Forget")
                        frage: Sprache.t("Passwort löschen?", "Delete the password?")
                        onBestaetigt: {
                            netz.n.forget();
                            wurzel.gewaehlt = null;
                        }
                    }
                }
            }
        }
    }

    // Verstecktes Netz
    Zeile {
        id: versteckt
        property bool offen: false
        visible: Netz.wlanDa && Netz.wlanAn
        klickbar: true
        symbol: "visibility_off"
        titel: Sprache.t("Verstecktes Netz verbinden …", "Join a hidden network …")
        onGewaehlt: offen = !offen
        Symbol {
            name: versteckt.offen ? "expand_less" : "expand_more"
            color: Optik.leise
        }
    }
    ColumnLayout {
        id: geheimnetz
        property string fehler: ""
        visible: versteckt.offen && Netz.wlanAn
        Layout.fillWidth: true
        Layout.leftMargin: 44
        function verbinde() {
            if (name.text.trim() === "" || wort.text !== "" && wort.text.length < 8 || Netz.verstecktLaeuft)
                return;
            fehler = "";
            Netz.verbindeVersteckt(name.text.trim(), wort.text);
            wort.text = "";
        }
        Connections {
            target: Netz
            function onVerstecktFertig(ok) {
                if (ok)
                    versteckt.offen = false;
                else
                    geheimnetz.fehler = Sprache.t("Verbindung fehlgeschlagen. Stimmen Name und Passwort?", "Could not connect. Are name and password right?");
            }
        }
        Suchfeld {
            id: name
            Layout.fillWidth: true
            symbol: "wifi"
            hinweis: Sprache.t("Name des Netzes", "Network name")
            onAngenommen: wort.feld.forceActiveFocus()
        }
        Suchfeld {
            id: wort
            Layout.fillWidth: true
            symbol: "key"
            geheim: true
            hinweis: Sprache.t("Passwort, leer bei offenem Netz", "Password, empty for an open network")
            onAngenommen: geheimnetz.verbinde()
        }
        Schrift {
            visible: text !== ""
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Optik.warnung
            text: geheimnetz.fehler
        }
        Knopf {
            Layout.alignment: Qt.AlignRight
            aktiv: true
            enabled: !Netz.verstecktLaeuft && name.text.trim() !== "" && (wort.text === "" || wort.text.length >= 8)
            text: Netz.verstecktLaeuft ? Sprache.t("Verbinde …", "Connecting …") : Sprache.t("Verbinden", "Connect")
            onGedrueckt: geheimnetz.verbinde()
        }
    }
    Zeile {
        symbol: "settings_ethernet"
        titel: Sprache.t("Erweitert", "Advanced")
        zeile: Sprache.t("Feste Adressen, VPN, Firmennetze – im Terminal mit nmtui.", "Static addresses, VPN, enterprise networks – in a terminal with nmtui.")
        Knopf {
            symbol: "terminal"
            text: Sprache.t("Öffnen", "Open")
            onGedrueckt: Quickshell.execDetached(["kitty", "-e", "nmtui"])
        }
    }
}
