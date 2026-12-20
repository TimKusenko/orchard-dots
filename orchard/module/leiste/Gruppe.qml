import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.leiste.teile

// Links, Mitte oder Rechts: eine Reihe von Bausteinen. Wie breit jeder werden darf, bestimmt die Leiste (ordne).
Item {
    id: gruppe

    required property var leiste
    property var liste: []
    readonly property bool insel: leiste.form === "inseln"
    readonly property real polster: insel ? leiste.rand : 0
    readonly property bool leer: reihe.width <= 0

    width: leer ? 0 : reihe.width + 2 * polster
    height: leiste.hoehe

    function zellen() {
        const l = [];
        for (let i = 0; i < felder.count; i++) {
            const z = felder.itemAt(i);
            if (z)
                l.push(z);
        }
        return l;
    }

    Loader {
        anchors.fill: parent
        active: gruppe.insel && gruppe.leiste.grund && !gruppe.leer
        sourceComponent: Flaeche {
            radius: gruppe.leiste.radius
            ortX: gruppe.x
            ortY: gruppe.leiste.ortY + gruppe.y
            schirmB: gruppe.leiste.width
            schirmH: gruppe.leiste.modelData.height
        }
    }
    Row {
        id: reihe
        x: gruppe.polster
        height: parent.height
        spacing: gruppe.leiste.luecke
        Repeater {
            id: felder
            model: ScriptModel {
                values: gruppe.liste
            }
            onCountChanged: Qt.callLater(gruppe.leiste.ordne)
            Item {
                id: zelle
                required property string modelData
                readonly property var teil: Teile.teil(modelData)
                readonly property var b: lader.item
                readonly property real wunsch: b?.da ? b.wunsch : 0
                readonly property real mindest: b?.da ? Math.min(b.mindest, b.wunsch) : 0
                property real ziel: 0
                property bool fertig: false // die erste Breite gilt sofort
                onWunschChanged: Qt.callLater(gruppe.leiste.ordne)
                onMindestChanged: Qt.callLater(gruppe.leiste.ordne)
                height: parent.height
                width: ziel
                clip: width < ziel - 1 || ziel < mindest
                Behavior on width {
                    enabled: zelle.fertig && Bewegung.an
                    NumberAnimation {
                        duration: Bewegung.oeffnen * 0.6
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.weich
                    }
                }
                Loader {
                    anchors.fill: parent
                    active: gruppe.leiste.form === "pillen" && gruppe.leiste.grund && !zelle.teil.nackt && zelle.width > 1
                    sourceComponent: Flaeche {
                        radius: gruppe.leiste.radius
                        ortX: gruppe.x + zelle.x
                        ortY: gruppe.leiste.ortY + gruppe.y
                        schirmB: gruppe.leiste.width
                        schirmH: gruppe.leiste.modelData.height
                    }
                }
                Loader {
                    id: lader
                    anchors.fill: parent
                    Component.onCompleted: setSource(Teile.quelle(zelle.modelData), {
                        leiste: gruppe.leiste,
                        kennung: zelle.modelData
                    })
                }
                Binding {
                    target: lader.item
                    property: "ziel"
                    value: zelle.ziel
                }
            }
        }
    }
}
