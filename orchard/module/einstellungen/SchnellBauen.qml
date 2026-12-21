import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Das Kontrollzentrum zusammenstellen: ziehen, Größe wechseln, entfernen, hinzufügen. Wirkt sofort.
// Das Raster hier ist genau das echte: gleiche Breite, gleiche Kacheln; was auf diesem Gerät fehlt, steht grau da.
Item {
    id: wurzel

    implicitHeight: spalte.implicitHeight

    Column {
        id: spalte
        width: parent.width
        spacing: 16
        Item {
            width: parent.width
            height: kopf.implicitHeight
            Column {
                id: kopf
                width: parent.width - vorgabe.width - 12
                spacing: 2
                Schrift {
                    text: Sprache.t("Kacheln", "Tiles")
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Ziehen sortiert, Rechtsklick oder lange drücken wechselt die Größe, das Minus entfernt. Grau: fehlt auf diesem Gerät. Musik erscheint nur, wenn etwas läuft.", "Drag to sort, right-click or long press changes the size, the minus removes. Grey: missing on this device. Music only appears while something plays.")
                }
            }
            Knopf {
                id: vorgabe
                anchors.right: parent.right
                symbol: "restart_alt"
                text: Sprache.t("Vorgabe", "Default")
                onGedrueckt: Einstellungen.zuruecksetzen("schnellzugriff.kacheln")
            }
        }
        // So breit wie im Kontrollzentrum selbst, damit man sieht, was herauskommt.
        Kachelfeld {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width - 12, Math.max(320, Math.min(560, Einstellungen.wert("schnellzugriff.breite", 384))) - 32)
            bearbeiten: true
        }
        Vorrat {
            width: parent.width
        }
    }
}
