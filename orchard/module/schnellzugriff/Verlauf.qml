import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Mitteilungsverlauf.
ColumnLayout {
    id: wurzel

    property int hoechstens: 20
    property bool mitTitel: true
    spacing: 8
    RowLayout {
        Layout.fillWidth: true
        visible: Mitteilungen.verlauf.length > 0
        Schrift {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            text: wurzel.mitTitel ? Sprache.t("Mitteilungen", "Notifications") : ""
            font.weight: Font.DemiBold
        }
        Knopf {
            flach: true
            text: Sprache.t("Alle löschen", "Clear all")
            onGedrueckt: Mitteilungen.raeumeAuf()
        }
    }
    Repeater {
        model: ScriptModel {
            values: Mitteilungen.verlauf.slice(0, wurzel.hoechstens)
        }
        MitteilungsKarte {
            required property var modelData
            Layout.fillWidth: true
            m: modelData
            onWeg: m.dismiss()
        }
    }
}
