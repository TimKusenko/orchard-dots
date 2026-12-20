import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import qs.dienste
import qs.bausteine

// WLAN-Liste mit Passwort, Trennen, Vergessen und versteckten Netzen.
ColumnLayout {
    id: wurzel

    property var gewaehlt: null
    property string fehler: ""
    property bool versteckt: false
    signal zurueck
    spacing: 6
    Component.onCompleted: {
        Netz.suchende++;
        Netz.zuschauer++;
    }
    Component.onDestruction: {
        Netz.suchende--;
        Netz.zuschauer--;
    }

    Kopf {
        titel: Sprache.t("WLAN", "Wi-Fi")
        schalterDa: Netz.wlanDa
        an: Netz.wlanAn
        onUmgeschaltet: neu => Netz.schalte(neu)
        onZurueck: wurzel.zurueck()
    }
    Eintrag {
        visible: Netz.kabel !== null
        symbol: "lan"
        text: Sprache.t("Kabel", "Wired")
        zeile: [Sprache.t("Verbunden", "Connected"), Netz.adresse].filter(t => t !== "").join(" · ")
        an: true
        ruht: true
    }
    Hinweis {
        visible: Netz.netze.length === 0
        symbol: Netz.wlanDa && Netz.wlanAn ? "wifi_find" : "wifi_off"
        text: !Netz.wlanDa ? Sprache.t("Dieses Gerät hat kein WLAN.", "This device has no Wi-Fi.") : !Netz.wlanAn ? Sprache.t("WLAN ist aus.", "Wi-Fi is off.") : Sprache.t("Suche Netze …", "Looking for networks …")
    }
    Repeater {
        model: ScriptModel {
            values: Netz.netze.slice(0, 25)
        }
        ColumnLayout {
            id: netz
            required property var modelData
            readonly property bool offen: wurzel.gewaehlt === modelData
            Layout.fillWidth: true
            spacing: 6
            function waehle() {
                const n = modelData;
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
                target: netz.modelData
                function onConnectionFailed(grund) {
                    wurzel.gewaehlt = netz.modelData;
                    wurzel.fehler = grund === ConnectionFailReason.NoSecrets || grund === ConnectionFailReason.WifiAuthTimeout ? Sprache.t("Das Passwort stimmt nicht.", "Wrong password.") : Sprache.t("Verbindung fehlgeschlagen.", "Could not connect.");
                }
                function onConnectedChanged() {
                    if (netz.modelData.connected && netz.offen)
                        wurzel.gewaehlt = null;
                }
            }
            Eintrag {
                symbol: Netz.balken(netz.modelData.signalStrength)
                text: netz.modelData.name
                an: netz.modelData.connected
                zeile: netz.modelData.stateChanging ? Sprache.t("Verbinde …", "Connecting …") : netz.modelData.connected ? [Sprache.t("Verbunden", "Connected"), Netz.band, Netz.adresse].filter(t => t !== "").join(" · ") : netz.modelData.known ? Sprache.t("Bekannt", "Saved") : ""
                onGewaehlt: netz.waehle()
                Symbol {
                    visible: !Netz.offenesNetz(netz.modelData)
                    name: "lock"
                    groesse: 15
                    color: Optik.leise
                }
            }
            ColumnLayout {
                visible: netz.offen
                Layout.fillWidth: true
                Layout.leftMargin: 8
                Layout.rightMargin: 8
                Layout.bottomMargin: 8
                Schrift {
                    visible: wurzel.fehler !== ""
                    text: wurzel.fehler
                    color: Optik.warnung
                }
                Schrift {
                    visible: Netz.brauchtKonto(netz.modelData) && !netz.modelData.known
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    leise: true
                    text: Sprache.t("Dieses Netz braucht Benutzername und Passwort. Einmal im Terminal einrichten: nmtui", "This network needs a user name and password. Set it up once in a terminal: nmtui")
                }
                RowLayout {
                    visible: !netz.modelData.connected && !Netz.offenesNetz(netz.modelData) && !Netz.brauchtKonto(netz.modelData)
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
                            netz.modelData.connectWithPsk(passwort.text);
                            passwort.text = "";
                        }
                    }
                }
                RowLayout {
                    Knopf {
                        visible: netz.modelData.connected
                        text: Sprache.t("Trennen", "Disconnect")
                        onGedrueckt: netz.modelData.disconnect()
                    }
                    Knopf {
                        visible: netz.modelData.known
                        text: Sprache.t("Vergessen", "Forget")
                        onGedrueckt: {
                            netz.modelData.forget();
                            wurzel.gewaehlt = null;
                        }
                    }
                }
            }
        }
    }

    Eintrag {
        visible: Netz.wlanDa && Netz.wlanAn
        symbol: "visibility_off"
        text: Sprache.t("Verstecktes Netz …", "Hidden network …")
        onGewaehlt: wurzel.versteckt = !wurzel.versteckt
        Symbol {
            name: wurzel.versteckt ? "expand_less" : "expand_more"
            color: Optik.leise
        }
    }
    ColumnLayout {
        id: geheimnetz
        property string fehler: ""
        visible: wurzel.versteckt && Netz.wlanAn
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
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
                    wurzel.versteckt = false;
                else
                    geheimnetz.fehler = Sprache.t("Verbindung fehlgeschlagen. Stimmen Name und Passwort?", "Could not connect. Are name and password right?");
            }
        }
        Suchfeld {
            id: name
            Layout.fillWidth: true
            symbol: "wifi"
            hinweis: Sprache.t("Name des Netzes", "Network name")
            onVisibleChanged: if (visible)
                feld.forceActiveFocus()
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
}
