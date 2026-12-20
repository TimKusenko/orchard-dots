import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.karten

// Klappt unter der Uhr auf. Welche Karten und in welcher Reihenfolge: Einstellungen → Übersicht.
Klappe {
    id: fenster

    readonly property int spalten: Math.max(1, Math.min(4, Einstellungen.wert("uebersicht.spalten", 3)))
    readonly property var plan: Karten.ordne(Einstellungen.wert("uebersicht.karten", []), spalten)
    readonly property int rand: 12

    name: "uebersicht"
    lage: "oben"
    haftet: true
    breite: spalten * (Karten.breite + Karten.luecke) - Karten.luecke + 2 * rand
    hoehe: Math.max(80, plan.hoehe + 2 * rand)

    Flickable {
        anchors.fill: parent
        anchors.margins: fenster.rand
        contentHeight: fenster.plan.hoehe
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        Schrift {
            visible: fenster.plan.teile.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: 18
            leise: true
            text: Sprache.t("Karten gibt es in den Einstellungen → Übersicht.", "Add cards in Settings → Overview.")
        }
        Repeater {
            model: ScriptModel {
                values: fenster.plan.teile
                objectProp: "id"
            }
            Karte {
                id: teil
                required property var modelData
                required property int index
                x: modelData.x
                y: modelData.y
                width: Karten.breite
                height: modelData.hoehe
                // Die Karten kommen nacheinander.
                readonly property real auf: Math.max(0, Math.min(1, fenster.auf * 1.6 - index * 0.09))
                opacity: fenster.offen ? auf : 1
                transform: Translate {
                    y: fenster.offen ? (1 - teil.auf) * 18 : 0
                }
                Loader {
                    anchors.fill: parent
                    active: fenster.visible
                    source: Karten.quelle(teil.modelData.id)
                }
            }
        }
    }
}
