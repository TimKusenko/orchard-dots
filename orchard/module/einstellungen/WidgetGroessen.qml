import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.module.karten

// Einstellungen → Widgets: Größe jeder Karte auf dem Schreibtisch (klein, mittel, groß).
// Gespeichert als „groesse" im Eintrag der Karte in widgets.liste; die Bildschirmränder bleiben gleich.
ColumnLayout {
    id: wurzel
    spacing: 6

    readonly property var liste: Einstellungen.wert("widgets.liste", []).filter(w => w && Karten.karte(w.id))

    Schrift {
        visible: wurzel.liste.length === 0
        leise: true
        text: Sprache.t("Noch keine Karten auf dem Schreibtisch.", "No cards on the desktop yet.")
    }
    Repeater {
        model: wurzel.liste
        RowLayout {
            id: zeile
            required property var modelData
            readonly property var karte: Karten.karte(modelData.id)
            Layout.fillWidth: true
            spacing: 10
            Symbol {
                name: zeile.karte.symbol
                groesse: 18
                color: Optik.leise
            }
            Schrift {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Sprache.t(zeile.karte.de, zeile.karte.en)
            }
            Segment {
                werte: [["klein", "Klein", "Small"], ["mittel", "Mittel", "Medium"], ["gross", "Groß", "Large"]]
                wert: zeile.modelData.groesse ?? "mittel"
                onGewaehlt: neu => Einstellungen.setze("widgets.liste", wurzel.liste.map(w => w.id === zeile.modelData.id ? Object.assign({}, w, { groesse: neu }) : w))
            }
        }
    }
}
