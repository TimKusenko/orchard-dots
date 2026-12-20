import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Das Raster mit den Kacheln. Beim Bearbeiten: ziehen sortiert, „–" entfernt, der Pfeil wechselt die Größe.
Item {
    id: wurzel

    property bool bearbeiten: false
    property int spalten: Math.max(3, Math.min(6, Einstellungen.wert("schnellzugriff.spalten", 4)))
    readonly property bool senkrecht: Einstellungen.wert("schnellzugriff.reglerArt", "senkrecht") !== "waagrecht"
    readonly property bool beschriftet: Einstellungen.wert("schnellzugriff.beschriftung", true)
    readonly property int luecke: 10
    readonly property real feldB: (width - (spalten - 1) * luecke) / spalten
    readonly property real feldH: beschriftet ? 76 : Math.min(72, feldB)
    // Beim Ziehen gilt der Entwurf, gespeichert wird beim Loslassen.
    property var entwurf: null
    readonly property var liste: entwurf ?? Katalog.gewaehlt.filter(k => bearbeiten || Katalog.da(Katalog.karte(k.id)))
    readonly property var raster: Katalog.lege(liste, spalten, senkrecht)
    property bool _bewegt: false
    signal seiteGewuenscht(string name)

    implicitHeight: raster.zeilen * (feldH + luecke) - luecke
    Component.onCompleted: Qt.callLater(() => _bewegt = true)

    function entferne(id) {
        Katalog.speichere(Katalog.gewaehlt.filter(k => k.id !== id));
    }
    function naechsteGroesse(id) {
        const g = Katalog.karte(id).groessen;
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
            readonly property real zielX: ort.x * (wurzel.feldB + wurzel.luecke)
            readonly property real zielY: ort.y * (wurzel.feldH + wurzel.luecke)
            readonly property bool gezogen: zug.drag.active
            readonly property var k: Katalog.karte(modelData)
            // Kleine Kacheln sind rund: die Marken sitzen am Kreis, nicht an der Ecke des Felds.
            readonly property bool rund: eintrag.groesse === "klein" && k.art !== "regler"
            readonly property real kreis: Math.min(width, height - (wurzel.beschriftet ? 21 : 0))
            readonly property point ein: rund ? Qt.point((width - kreis) / 2, wurzel.beschriftet ? 0 : (height - kreis) / 2) : Qt.point(0, 0)
            readonly property size umriss: rund ? Qt.size(kreis, kreis) : Qt.size(width, height)
            x: zielX
            y: zielY
            width: ort.b * (wurzel.feldB + wurzel.luecke) - wurzel.luecke
            height: ort.h * (wurzel.feldH + wurzel.luecke) - wurzel.luecke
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
                senkrecht: wurzel.senkrecht
                beschriftet: wurzel.beschriftet
                enabled: !wurzel.bearbeiten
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
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                drag.target: platz
                drag.threshold: 4
                onPositionChanged: {
                    if (!drag.active)
                        return;
                    const mx = platz.x + platz.width / 2, my = platz.y + platz.height / 2;
                    const s = wurzel.feldB + wurzel.luecke, z = wurzel.feldH + wurzel.luecke;
                    const plan = wurzel.raster.plan;
                    const ziel = wurzel.liste.find(k => {
                        const o = plan[k.id];
                        return k.id !== platz.modelData && mx >= o.x * s && mx < (o.x + o.b) * s && my >= o.y * z && my < (o.y + o.h) * z;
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
            component Marke: Rectangle {
                id: marke
                property string symbol
                property color farbe: Optik.text
                property string name
                signal gedrueckt
                width: 24
                height: 24
                radius: 12
                color: farbe
                scale: markeMaus.containsMouse ? 1.15 : 1
                Accessible.role: Accessible.Button
                Accessible.name: name
                Behavior on scale {
                    Gleiten {}
                }
                Symbol {
                    anchors.centerIn: parent
                    name: marke.symbol
                    groesse: 16
                    color: Optik.dunkel ? "#101114" : "#ffffff"
                }
                MouseArea {
                    id: markeMaus
                    anchors.fill: parent
                    anchors.margins: -3
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        marke.gedrueckt();
                    }
                }
            }
            Marke {
                visible: wurzel.bearbeiten && !platz.gezogen
                x: platz.ein.x - 6
                y: platz.ein.y - 6
                symbol: "remove"
                name: Sprache.t("Entfernen", "Remove")
                onGedrueckt: wurzel.entferne(platz.modelData)
            }
            Marke {
                visible: wurzel.bearbeiten && !platz.gezogen && platz.k.groessen.length > 1
                x: platz.ein.x + platz.umriss.width - width + 6
                y: platz.ein.y + platz.umriss.height - height + 6
                farbe: Optik.akzent
                symbol: "open_in_full"
                name: Sprache.t("Größe wechseln", "Change size")
                onGedrueckt: wurzel.naechsteGroesse(platz.modelData)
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
