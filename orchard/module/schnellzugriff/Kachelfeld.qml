import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Das Raster mit den Kacheln: vier Spalten aus gleich großen Quadraten. Fehlt ein Gerät, steht die
// Kachel grau da statt eines Lochs. Musik erscheint nur, wenn etwas läuft (beim Bearbeiten immer).
// Beim Bearbeiten: ziehen sortiert, das Minus entfernt, Rechtsklick oder lange drücken wechselt die Größe.
Item {
    id: wurzel

    property bool bearbeiten: false
    readonly property int spalten: Katalog.spalten
    readonly property int luecke: 10
    readonly property real feld: (width - (spalten - 1) * luecke) / spalten
    // Beim Ziehen gilt der Entwurf, gespeichert wird beim Loslassen.
    property var entwurf: null
    readonly property var liste: entwurf ?? Katalog.gewaehlt.filter(k => bearbeiten || k.id !== "musik" || Medien.da)
    readonly property var raster: Katalog.lege(liste)
    property bool _bewegt: false
    signal seiteGewuenscht(string name)

    implicitHeight: Math.max(0, raster.zeilen * (feld + luecke) - luecke)
    Component.onCompleted: Qt.callLater(() => _bewegt = true)

    function entferne(id) {
        Katalog.speichere(Katalog.gewaehlt.filter(k => k.id !== id));
    }
    function naechsteGroesse(id) {
        const g = Katalog.karte(id).groessen;
        if (g.length < 2)
            return;
        Klang.spiele("klick");
        Katalog.speichere(Katalog.gewaehlt.map(k => k.id === id ? { id: id, groesse: g[(g.indexOf(k.groesse) + 1) % g.length] } : k));
    }
    // Nach vorn oder hinten rücken, auch mit den Pfeiltasten.
    function verschiebe(id, um) {
        const l = liste.slice(), i = l.findIndex(k => k.id === id), j = Math.max(0, Math.min(l.length - 1, i + um));
        l.splice(j, 0, l.splice(i, 1)[0]);
        return l;
    }

    Repeater {
        model: ScriptModel {
            values: wurzel.liste.map(k => k.id)
        }
        Item {
            id: platz
            required property string modelData
            readonly property var eintrag: wurzel.liste.find(k => k.id === modelData) ?? { id: modelData, groesse: "klein" }
            readonly property var ort: wurzel.raster.plan[modelData] ?? { x: 0, y: 0, b: 1, h: 1 }
            readonly property real zielX: ort.x * (wurzel.feld + wurzel.luecke)
            readonly property real zielY: ort.y * (wurzel.feld + wurzel.luecke)
            readonly property bool gezogen: zug.drag.active
            readonly property var k: Katalog.karte(modelData)
            x: zielX
            y: zielY
            width: ort.b * (wurzel.feld + wurzel.luecke) - wurzel.luecke
            height: ort.h * (wurzel.feld + wurzel.luecke) - wurzel.luecke
            z: gezogen ? 2 : 0
            scale: gezogen ? 1.05 : 1
            activeFocusOnTab: wurzel.bearbeiten
            Accessible.role: Accessible.Button
            Accessible.name: Katalog.name(k)
            Keys.enabled: wurzel.bearbeiten
            Keys.onLeftPressed: Katalog.speichere(wurzel.verschiebe(modelData, -1))
            Keys.onRightPressed: Katalog.speichere(wurzel.verschiebe(modelData, 1))
            Keys.onDeletePressed: wurzel.entferne(modelData)
            Keys.onSpacePressed: wurzel.naechsteGroesse(modelData)
            component Gleiten: NumberAnimation {
                duration: Bewegung.oeffnen * 0.7
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
            Behavior on x {
                enabled: wurzel._bewegt && !platz.gezogen
                Gleiten {}
            }
            Behavior on y {
                enabled: wurzel._bewegt && !platz.gezogen
                Gleiten {}
            }
            Behavior on width {
                enabled: wurzel._bewegt
                Gleiten {}
            }
            Behavior on height {
                enabled: wurzel._bewegt
                Gleiten {}
            }
            Behavior on scale {
                Gleiten {}
            }

            Kachel {
                anchors.fill: parent
                kennung: platz.modelData
                groesse: platz.eintrag.groesse
                bearbeiten: wurzel.bearbeiten
                onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
            }
            MouseArea {
                id: zug
                property string zuletzt: ""
                anchors.fill: parent
                enabled: wurzel.bearbeiten
                visible: enabled
                hoverEnabled: true
                preventStealing: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: platz
                drag.threshold: 4
                onClicked: e => {
                    if (e.button === Qt.RightButton)
                        wurzel.naechsteGroesse(platz.modelData);
                }
                onPressAndHold: e => {
                    if (e.button === Qt.LeftButton && !drag.active)
                        wurzel.naechsteGroesse(platz.modelData);
                }
                onPositionChanged: {
                    if (!drag.active)
                        return;
                    const mx = platz.x + platz.width / 2, my = platz.y + platz.height / 2;
                    const s = wurzel.feld + wurzel.luecke;
                    const plan = wurzel.raster.plan;
                    const ziel = wurzel.liste.find(k => {
                        const o = plan[k.id];
                        return k.id !== platz.modelData && mx >= o.x * s && mx < (o.x + o.b) * s && my >= o.y * s && my < (o.y + o.h) * s;
                    })?.id ?? "";
                    // Erst wenn die Mitte auf einer anderen Kachel liegt: sonst springen beide hin und her.
                    if (ziel === zuletzt)
                        return;
                    zuletzt = ziel;
                    if (ziel !== "")
                        wurzel.entwurf = wurzel.verschiebe(platz.modelData, wurzel.liste.findIndex(k => k.id === ziel) - wurzel.liste.findIndex(k => k.id === platz.modelData));
                }
                onReleased: {
                    zuletzt = "";
                    if (wurzel.entwurf)
                        Katalog.speichere(wurzel.entwurf);
                    wurzel.entwurf = null;
                    // Das Ziehen hat die Bindung gelöst.
                    Qt.callLater(() => {
                        platz.x = Qt.binding(() => platz.zielX);
                        platz.y = Qt.binding(() => platz.zielY);
                    });
                }
            }
            // Entfernen: ein ruhiges graues Minus an der Ecke, wie beim Wackeln auf dem Telefon.
            Rectangle {
                id: weg
                visible: wurzel.bearbeiten && !platz.gezogen
                x: -7
                y: -7
                width: 22
                height: 22
                radius: 11
                color: wegMaus.containsMouse ? Optik.warnung : Qt.tint(Optik.grund, Qt.rgba(Optik.text.r, Optik.text.g, Optik.text.b, 0.45))
                border.width: 1
                border.color: Optik.kartenLinie
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t("Entfernen", "Remove")
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: 2
                    radius: 1
                    color: Optik.grund
                }
                MouseArea {
                    id: wegMaus
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.entferne(platz.modelData);
                    }
                }
            }
            Rectangle {
                anchors.fill: parent
                visible: platz.activeFocus
                color: "transparent"
                radius: Optik.kartenRundung
                border.width: 2
                border.color: Optik.akzent
            }
        }
    }
}
