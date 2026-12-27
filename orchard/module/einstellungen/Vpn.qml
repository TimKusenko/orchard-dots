import QtQuick
import QtQuick.Layouts
import QtQuick.Dialogs
import Quickshell
import qs.dienste
import qs.bausteine

// Einstellungen → VPN: Verbindungen an/aus, entfernen (mit Rückfrage), eine .conf (WireGuard) oder .ovpn (OpenVPN)
// übernehmen oder WireGuard von Hand anlegen. Alles über NetworkManager (bin/orchard-vpn), als du, ohne root.
// Gelesen wird beim Öffnen der Seite; ein Passwort fragt die Seite nur, wenn die Verbindung eins braucht.
ColumnLayout {
    id: wurzel

    property bool vonHand: false
    readonly property var arten: ({ wireguard: "WireGuard", openvpn: "OpenVPN", openconnect: "OpenConnect", vpnc: "VPNC", vpn: "VPN" })
    spacing: 4
    Component.onCompleted: {
        Vpn.meldung = "";
        Vpn.lies();
    }

    Connections {
        target: Vpn
        function onAngelegt() {
            wurzel.vonHand = false;
            for (const f of [nameFeld, privatFeld, adresseFeld, dnsFeld, peerFeld, pskFeld, endpunktFeld, erlaubtFeld])
                f.text = "";
        }
    }

    Schrift {
        visible: Vpn.meldung !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 44
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: Vpn.meldung
    }
    Zeile {
        visible: Vpn.fehlt !== ""
        symbol: "extension"
        titel: Sprache.t("Es fehlt ein Zusatz: %1", "An add-on is missing: %1").arg(Vpn.fehlt)
        zeile: Sprache.t("Im Laden unter „Dienste & Erweiterungen“ → VPN, dann die Datei noch einmal wählen.", "In the store under “Services & add-ons” → VPN, then choose the file again.")
        Knopf {
            text: Sprache.t("Im Laden holen", "Get in store")
            onGedrueckt: Quickshell.execDetached(["orchard-app", "laden", "dienste"])
        }
    }
    Zeile {
        visible: Vpn.gelesen && !Vpn.nmDa
        symbol: "error"
        titel: Sprache.t("NetworkManager antwortet nicht", "NetworkManager does not answer")
        zeile: Sprache.t("VPN-Verbindungen brauchen den Netzwerkdienst.", "VPN connections need the network service.")
    }

    // Die Verbindungen
    Repeater {
        model: ScriptModel {
            values: Vpn.verbindungen
            objectProp: "uuid"
        }
        ColumnLayout {
            id: eintrag
            required property var modelData
            Layout.fillWidth: true
            spacing: 4
            Zeile {
                symbol: eintrag.modelData.aktiv ? "vpn_lock" : "vpn_key"
                an: eintrag.modelData.aktiv
                titel: eintrag.modelData.name
                zeile: (wurzel.arten[eintrag.modelData.art] ?? "VPN") + "  ·  " + (Vpn.schaltet === eintrag.modelData.uuid ? Sprache.t("Schaltet …", "Switching …") : eintrag.modelData.verbindet ? Sprache.t("Verbindet …", "Connecting …") : eintrag.modelData.aktiv ? Sprache.t("Verbunden", "Connected") : Sprache.t("Aus", "Off"))
                Bestaetigen {
                    symbol: "delete"
                    text: ""
                    ja: Sprache.t("Entfernen", "Remove")
                    frage: Sprache.t("Verbindung entfernen?", "Remove connection?")
                    enabled: !Vpn.beschaeftigt
                    onBestaetigt: Vpn.loesche(eintrag.modelData)
                }
                Schalter {
                    an: eintrag.modelData.aktiv || eintrag.modelData.verbindet
                    enabled: Vpn.schaltet === ""
                    name: eintrag.modelData.name
                    onUmgeschaltet: neu => Vpn.schalte(eintrag.modelData, neu)
                }
            }
            // Passwort nur, wenn die Verbindung danach gefragt hat; es geht über stdin an orchard-vpn
            RowLayout {
                visible: Vpn.passwortFuer === eintrag.modelData.uuid
                Layout.fillWidth: true
                Layout.leftMargin: 44
                spacing: 8
                Suchfeld {
                    id: pw
                    Layout.fillWidth: true
                    symbol: "password"
                    geheim: true
                    hinweis: Sprache.t("Passwort für diese Verbindung", "Password for this connection")
                    onAngenommen: verbinden.gedrueckt()
                }
                Knopf {
                    id: verbinden
                    aktiv: true
                    text: Sprache.t("Verbinden", "Connect")
                    enabled: pw.text !== ""
                    onGedrueckt: {
                        Vpn.schalte(eintrag.modelData, true, pw.text);
                        pw.text = "";
                    }
                }
            }
        }
    }
    Zeile {
        visible: Vpn.gelesen && Vpn.nmDa && Vpn.verbindungen.length === 0
        symbol: "vpn_lock"
        titel: Sprache.t("Noch keine VPN-Verbindung", "No VPN connection yet")
        zeile: Sprache.t("Dein Anbieter gibt dir meist eine Datei (.conf oder .ovpn) – die kannst du hier übernehmen.", "Your provider usually gives you a file (.conf or .ovpn) – you can import it here.")
    }

    Ueberschrift {
        text: Sprache.t("Hinzufügen", "Add")
    }
    Zeile {
        symbol: "upload_file"
        titel: Sprache.t("Datei übernehmen", "Import a file")
        zeile: Sprache.t("WireGuard (.conf) oder OpenVPN (.ovpn). Die Verbindung bleibt danach aus.", "WireGuard (.conf) or OpenVPN (.ovpn). The connection stays off afterwards.")
        Knopf {
            text: Sprache.t("Datei wählen …", "Choose file …")
            enabled: !Vpn.beschaeftigt
            onGedrueckt: dateiWahl.open()
        }
    }
    Zeile {
        symbol: "edit_note"
        titel: Sprache.t("WireGuard von Hand", "WireGuard by hand")
        zeile: Sprache.t("Schlüssel, Adresse und Server selbst eintragen.", "Enter keys, address and server yourself.")
        Knopf {
            text: wurzel.vonHand ? Sprache.t("Zuklappen", "Collapse") : Sprache.t("Anlegen …", "Add …")
            onGedrueckt: wurzel.vonHand = !wurzel.vonHand
        }
    }
    GridLayout {
        visible: wurzel.vonHand
        Layout.fillWidth: true
        Layout.leftMargin: 44
        columns: 2
        columnSpacing: 10
        rowSpacing: 6
        Feld {
            id: nameFeld
            Layout.columnSpan: 2
            schluessel: "name"
            symbol: "badge"
            hinweis: Sprache.t("Name, z. B. „Zuhause“", "Name, e.g. “Home”")
        }
        Feld {
            id: privatFeld
            Layout.columnSpan: 2
            schluessel: "privat"
            symbol: "key"
            geheim: true
            hinweis: Sprache.t("Privater Schlüssel (PrivateKey)", "Private key (PrivateKey)")
        }
        Feld {
            id: adresseFeld
            schluessel: "adresse"
            symbol: "lan"
            hinweis: Sprache.t("Adresse, z. B. 192.0.2.2/32", "Address, e.g. 192.0.2.2/32")
        }
        Feld {
            id: dnsFeld
            schluessel: "dns"
            symbol: "dns"
            hinweis: Sprache.t("DNS (frei lassen geht)", "DNS (optional)")
        }
        Feld {
            id: peerFeld
            Layout.columnSpan: 2
            schluessel: "peer"
            symbol: "key_vertical"
            hinweis: Sprache.t("Schlüssel des Servers (PublicKey)", "Server key (PublicKey)")
        }
        Feld {
            id: endpunktFeld
            schluessel: "endpunkt"
            symbol: "dns"
            hinweis: Sprache.t("Server, z. B. vpn.example.org:51820", "Server, e.g. vpn.example.org:51820")
        }
        Feld {
            id: erlaubtFeld
            schluessel: "erlaubt"
            symbol: "alt_route"
            hinweis: Sprache.t("Erlaubte Netze (leer: alles)", "Allowed networks (empty: all)")
        }
        Feld {
            id: pskFeld
            Layout.columnSpan: 2
            schluessel: "psk"
            symbol: "enhanced_encryption"
            geheim: true
            hinweis: Sprache.t("Zusätzlicher Schlüssel (PresharedKey, frei lassen geht)", "Pre-shared key (optional)")
        }
        Item {
            Layout.fillWidth: true
        }
        Knopf {
            Layout.alignment: Qt.AlignRight
            aktiv: true
            symbol: "add"
            text: Sprache.t("Anlegen", "Add")
            enabled: !Vpn.beschaeftigt && nameFeld.text !== "" && privatFeld.text !== "" && peerFeld.text !== "" && adresseFeld.text !== "" && endpunktFeld.text !== ""
            onGedrueckt: Vpn.neu({ name: nameFeld.text, privat: privatFeld.text, adresse: adresseFeld.text, dns: dnsFeld.text, peer: peerFeld.text, psk: pskFeld.text, endpunkt: endpunktFeld.text, erlaubt: erlaubtFeld.text, wach: 25 })
        }
    }

    // Eingabefeld, das rot umrandet wird, wenn orchard-vpn es beanstandet
    component Feld: Suchfeld {
        property string schluessel: ""
        Layout.fillWidth: true
        loeschbar: false
        Rectangle {
            anchors.fill: parent
            visible: Vpn.fehlerFeld === parent.schluessel
            radius: height / 2
            color: "transparent"
            border.width: 2
            border.color: Optik.warnung
        }
    }

    FileDialog {
        id: dateiWahl
        title: Sprache.t("VPN-Datei", "VPN file")
        nameFilters: [Sprache.t("VPN-Einstellungen", "VPN configurations") + " (*.conf *.ovpn)"]
        onAccepted: Vpn.importiere(decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }
}
