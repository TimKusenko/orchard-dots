import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.karten

// Infos am linken und rechten Bildschirmrand. Welche Karten: Einstellungen → Ränder.
Klappe {
    id: fenster

    required property string rand
    readonly property var plan: Karten.ordne(Einstellungen.wert("raender." + rand + "Karten", []), 1)
    name: "rand" + rand
    lage: rand
    haftet: true
    breite: Karten.breite + 28
    hoehe: Math.max(80, plan.hoehe + 28)

    Flickable {
        anchors.fill: parent
        anchors.margins: 14
        contentHeight: fenster.plan.hoehe
        clip: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        Repeater {
            model: fenster.plan.teile
            Karte {
                required property var modelData
                x: modelData.x
                y: modelData.y
                width: Karten.breite
                height: modelData.hoehe
                Loader {
                    anchors.fill: parent
                    active: fenster.visible
                    source: Karten.quelle(parent.modelData.id)
                }
            }
        }
    }
}
