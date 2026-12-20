import QtQuick
import Quickshell
import qs.dienste

// Die Programme als Gitter: eine lange Seite zum Scrollen oder ganze Seiten mit Punkten darunter.
Item {
    id: wurzel

    property var liste: []
    property int kachel: 112
    property int symbol: 56
    property bool seitenweise: false
    property real auf: 1
    property int auswahl: 0
    readonly property int spalten: Math.max(1, Math.floor(width / kachel))
    readonly property int proSeite: spalten * Math.max(1, Math.floor((height - 26) / kachel))
    readonly property int seiten: Math.max(1, Math.ceil(liste.length / proSeite))
    signal gewaehlt(var programm)
    signal menueGewuenscht(var programm, real x, real y)

    function nachVorn() {
        auswahl = 0;
        if (inhalt.item)
            inhalt.item.zeige(0, true);
    }
    function gehe(n) {
        const neu = auswahl + n;
        if (neu < 0 || neu >= liste.length)
            return;
        auswahl = neu;
        inhalt.item.zeige(neu, false);
    }
    function blaettere(n) {
        auswahl = Math.max(0, Math.min(liste.length - 1, auswahl + n * proSeite));
        inhalt.item.zeige(auswahl, false);
    }

    component Kachel: Programmkachel {
        id: teil
        property int nummer
        width: wurzel.kachel
        height: wurzel.kachel
        symbol: wurzel.symbol
        an: nummer === wurzel.auswahl
        onGewaehlt: wurzel.gewaehlt(programm)
        onMenueGewuenscht: (x, y) => {
            const p = mapToItem(wurzel, x, y);
            wurzel.menueGewuenscht(programm, p.x, p.y);
        }
        // Beim Öffnen kommen die Reihen nacheinander.
        opacity: Math.max(0, Math.min(1, wurzel.auf * 1.7 - Math.floor((nummer % wurzel.proSeite) / wurzel.spalten) * 0.14))
    }

    Loader {
        id: inhalt
        anchors.fill: parent
        sourceComponent: wurzel.seitenweise ? seiten : rolle
    }
    Component {
        id: rolle
        GridView {
            function zeige(i, sofort) {
                if (sofort)
                    positionViewAtBeginning();
                else
                    positionViewAtIndex(i, GridView.Contain);
            }
            cellWidth: wurzel.kachel
            cellHeight: wurzel.kachel
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: ScriptModel {
                values: wurzel.liste
            }
            delegate: Kachel {
                required property var modelData
                required property int index
                programm: modelData
                nummer: index
            }
            Behavior on contentY {
                enabled: !parent?.moving
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.OutCubic
                }
            }
        }
    }
    Component {
        id: seiten
        Item {
            function zeige(i, sofort) {
                const s = Math.floor(i / wurzel.proSeite);
                if (sofort)
                    buch.positionViewAtIndex(0, ListView.Beginning);
                buch.currentIndex = s;
            }
            ListView {
                id: buch
                anchors.fill: parent
                anchors.bottomMargin: 26
                orientation: ListView.Horizontal
                snapMode: ListView.SnapOneItem
                highlightRangeMode: ListView.StrictlyEnforceRange
                highlightMoveDuration: Bewegung.oeffnen
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                model: wurzel.seiten
                // Wer blättert, nimmt die Auswahl mit.
                onCurrentIndexChanged: if (Math.floor(wurzel.auswahl / wurzel.proSeite) !== currentIndex && moving)
                    wurzel.auswahl = currentIndex * wurzel.proSeite
                delegate: Grid {
                    id: seite
                    required property int index
                    width: buch.width
                    height: buch.height
                    columns: wurzel.spalten
                    Repeater {
                        model: ScriptModel {
                            values: wurzel.liste.slice(seite.index * wurzel.proSeite, (seite.index + 1) * wurzel.proSeite)
                        }
                        Kachel {
                            required property var modelData
                            required property int index
                            programm: modelData
                            nummer: seite.index * wurzel.proSeite + index
                        }
                    }
                }
                WheelHandler {
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    property real rest: 0
                    onWheel: e => {
                        rest += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x;
                        if (Math.abs(rest) < 120)
                            return;
                        wurzel.blaettere(rest > 0 ? -1 : 1);
                        rest = 0;
                    }
                }
            }
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                height: 18
                spacing: 2
                visible: wurzel.seiten > 1
                Repeater {
                    model: wurzel.seiten
                    Item {
                        id: punkt
                        required property int index
                        readonly property bool an: index === buch.currentIndex
                        width: an ? 30 : 16
                        height: 18
                        Behavior on width {
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: punkt.an ? 22 : 8
                            height: 8
                            radius: 4
                            color: punkt.an ? Optik.akzent : Optik.text
                            opacity: punkt.an ? 1 : 0.35
                            Behavior on width {
                                NumberAnimation {
                                    duration: Bewegung.effekt
                                }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                wurzel.auswahl = punkt.index * wurzel.proSeite;
                                buch.currentIndex = punkt.index;
                            }
                        }
                    }
                }
            }
        }
    }
}
