import QtQuick
import qs.dienste
import qs.bausteine

// Ergebnis von „orchard-ki pruefe“: jeder Schritt mit Haken oder Kreuz und einem Satz, was zu tun ist.
// Leer, solange nichts geprüft wurde; während der Prüfung dreht der letzte Schritt.
Column {
    id: wurzel

    property var schritte: [] // [{id, ok, text}]
    property bool laeuft: false
    readonly property var namen: ({
            adresse: Sprache.t("Adresse", "Address"),
            tunnel: Sprache.t("SSH-Tunnel", "SSH tunnel"),
            erreichbar: Sprache.t("Erreichbar", "Reachable"),
            schnittstelle: Sprache.t("KI-Schnittstelle", "AI interface"),
            schluessel: Sprache.t("Schlüssel", "Key"),
            modelle: Sprache.t("Modelle", "Models")
        })
    spacing: 6
    visible: schritte.length > 0 || laeuft

    Repeater {
        model: wurzel.schritte
        Row {
            id: zeile
            required property var modelData
            width: wurzel.width
            spacing: 10
            Symbol {
                name: zeile.modelData.ok ? "check_circle" : "cancel"
                groesse: 18
                color: zeile.modelData.ok ? Optik.gut : Optik.warnung
            }
            Schrift {
                width: zeile.width - 28
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                lineHeight: 1.25
                text: "<b>" + (wurzel.namen[zeile.modelData.id] ?? zeile.modelData.id) + "</b>  " + zeile.modelData.text.replace(/&/g, "&amp;").replace(/</g, "&lt;")
                textFormat: Text.StyledText
                leise: zeile.modelData.ok
            }
        }
    }
    Row {
        visible: wurzel.laeuft
        spacing: 10
        Symbol {
            name: "progress_activity"
            groesse: 18
            color: Optik.akzent
            RotationAnimator on rotation {
                running: wurzel.laeuft && wurzel.visible
                from: 0
                to: 360
                duration: 1100
                loops: Animation.Infinite
            }
        }
        Schrift {
            text: Sprache.t("Prüfe Verbindung …", "Testing connection …")
            leise: true
        }
    }
}
