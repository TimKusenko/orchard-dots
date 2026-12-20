import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.karten

// Infos am linken und rechten Bildschirmrand. Welche Karten: Einstellungen → Ränder.
Klappe {
    id: fenster

    required property string rand
    readonly property int innen: 14
    readonly property var karten: Einstellungen.wert("raender." + rand + "Karten", []).filter((k, i, l) => Karten.karte(k) && l.indexOf(k) === i)
    name: "rand" + rand
    lage: rand
    haftet: true
    breite: Karten.breite + 2 * innen
    hoehe: Math.max(80, spalte.implicitHeight + 2 * innen)

    Flickable {
        anchors.fill: parent
        anchors.margins: fenster.innen
        contentHeight: spalte.implicitHeight
        clip: contentHeight > height + 1
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: Karten.breite
            spacing: Karten.luecke
            Schrift {
                visible: fenster.karten.length === 0
                width: parent.width
                topPadding: 16
                bottomPadding: 16
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                leise: true
                text: Sprache.t("Noch keine Karten gewählt: Einstellungen → Bildschirmränder", "No cards chosen yet: Settings → Screen edges")
            }
            Repeater {
                model: fenster.karten
                Karte {
                    id: karte
                    required property string modelData
                    width: Karten.breite
                    // Karten mit eigener Höhe dürfen kleiner sein, wenn sie wenig zu zeigen haben.
                    height: lader.item && lader.item.implicitHeight > 0 ? lader.item.implicitHeight : Karten.hoehe(modelData)
                    Behavior on height {
                        enabled: fenster.auf > 0.99
                        NumberAnimation {
                            duration: Bewegung.effekt
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Bewegung.weich
                        }
                    }
                    Loader {
                        id: lader
                        anchors.fill: parent
                        active: fenster.visible
                        source: Karten.quelle(karte.modelData)
                    }
                }
            }
        }
    }
}
