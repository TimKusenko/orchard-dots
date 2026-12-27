import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// VPN-Verbindungen an- und ausschalten. Anlegen, Importieren und Passwörter: Einstellungen → VPN.
ColumnLayout {
    id: wurzel

    signal zurueck
    spacing: 6
    Component.onCompleted: {
        Vpn.meldung = "";
        Vpn.lies();
    }

    Kopf {
        titel: "VPN"
        schalterDa: Vpn.verbindungen.length > 0
        an: Vpn.aktiv
        onUmgeschaltet: Vpn.umschalten()
        onZurueck: wurzel.zurueck()
    }
    Hinweis {
        visible: Vpn.gelesen && Vpn.verbindungen.length === 0
        symbol: "vpn_key_off"
        text: Sprache.t("Noch keine VPN-Verbindung. Lege eine in den Einstellungen an.", "No VPN connection yet. Add one in the settings.")
    }
    Repeater {
        model: ScriptModel {
            values: Vpn.verbindungen
            objectProp: "uuid"
        }
        Eintrag {
            id: zeile_
            required property var modelData
            symbol: modelData.aktiv ? "vpn_lock" : "vpn_key"
            text: modelData.name
            zeile: Vpn.schaltet === modelData.uuid ? Sprache.t("Schaltet …", "Switching …") : Vpn.passwortFuer === modelData.uuid ? Sprache.t("Braucht ein Passwort – in den Einstellungen", "Needs a password – in the settings") : modelData.aktiv ? Sprache.t("Verbunden", "Connected") : Sprache.t("Aus", "Off")
            an: modelData.aktiv
            onGewaehlt: Vpn.passwortFuer === modelData.uuid ? Flaechen.oeffne("einstellungen", "vpn") : Vpn.schalte(modelData, !modelData.aktiv)
            Schalter {
                an: zeile_.modelData.aktiv
                enabled: Vpn.schaltet === ""
                name: zeile_.modelData.name
                onUmgeschaltet: neu => Vpn.schalte(zeile_.modelData, neu)
            }
        }
    }
    Schrift {
        visible: Vpn.meldung !== ""
        Layout.fillWidth: true
        Layout.leftMargin: 4
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: Vpn.meldung
    }
    Knopf {
        Layout.alignment: Qt.AlignRight
        flach: true
        symbol: "settings"
        text: Sprache.t("VPN-Einstellungen", "VPN settings")
        onGedrueckt: Flaechen.oeffne("einstellungen", "vpn")
    }
}
