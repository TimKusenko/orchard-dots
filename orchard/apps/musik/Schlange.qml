import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Warteschlange: ziehen zum Umsortieren, Menü zum Entfernen.
Item {
    id: wurzel

    Seitenliste {
        id: liste
        befehl: "schlange"
        args: ({})
    }
    Connections {
        target: Bibliothek
        property int vorher: -1
        function onStandChanged() {
            if ((Bibliothek.stand.v ?? 0) !== vorher) {
                vorher = Bibliothek.stand.v ?? 0;
                liste.neu();
            }
        }
    }
    Item {
        id: kopf
        width: parent.width
        height: 36
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: liste.anzahl + Sprache.t(" Titel", liste.anzahl === 1 ? " song" : " songs")
            leise: true
        }
        Knopf {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            flach: true
            symbol: "clear_all"
            text: Sprache.t("Leeren", "Clear")
            enabled: liste.anzahl > 1
            onGedrueckt: Bibliothek.tue("schlange_aendere", { leeren: true })
        }
    }
    ListView {
        id: zeilen
        anchors.top: kopf.bottom
        anchors.topMargin: 6
        width: parent.width
        anchors.bottom: parent.bottom
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: liste.anzahl
        cacheBuffer: 400
        ScrollBar.vertical: ScrollBar {}
        property int ziel: -1
        // Beim Öffnen steht der laufende Titel oben, die gespielten liegen darüber.
        property bool gesetzt: false
        onCountChanged: if (!gesetzt && count > 0) {
            gesetzt = true;
            Qt.callLater(() => positionViewAtIndex(Math.max(0, (Bibliothek.stand.platz ?? 0) - 1), ListView.Beginning));
        }
        delegate: Item {
            id: zeile
            required property int index
            readonly property var d: (liste.v, liste.zeile(index))
            readonly property bool gespielt: index < (Bibliothek.stand.platz ?? 0)
            width: zeilen.width - 10
            height: 54
            Rectangle {
                visible: zeilen.ziel === zeile.index
                width: parent.width
                height: 2
                color: Optik.akzent
            }
            TitelZeile {
                x: 26
                width: parent.width - 26
                titel: zeile.d
                albumZeigen: false
                opacity: zeile.gespielt ? 0.5 : 1
                onSpielen: Bibliothek.tue("springe", { platz: zeile.index })
                onMenue: (x, y) => Ansicht.titelMenue(this, x, y, zeile.d, [null, { symbol: "remove", text: Sprache.t("Aus der Warteschlange", "Remove from queue"), gefahr: true, aus: zeile.index === Bibliothek.stand.platz, tun: () => Bibliothek.tue("schlange_aendere", { weg: [zeile.index] }) }])
            }
            Symbol {
                id: griff
                width: 26
                height: parent.height
                name: "drag_indicator"
                color: Optik.leise
                opacity: ziehen.containsMouse || ziehen.pressed ? 1 : 0.45
                MouseArea {
                    id: ziehen
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    property real start: 0
                    onPressed: e => start = mapToItem(zeilen, 0, e.y).y
                    onPositionChanged: e => {
                        if (pressed)
                            zeilen.ziel = Math.max(0, Math.min(liste.anzahl - 1, zeile.index + Math.round((mapToItem(zeilen, 0, e.y).y - start) / zeile.height)));
                    }
                    onReleased: {
                        if (zeilen.ziel >= 0 && zeilen.ziel !== zeile.index)
                            Bibliothek.tue("schlange_aendere", { von: zeile.index, nach: zeilen.ziel });
                        zeilen.ziel = -1;
                    }
                }
            }
        }
    }
    Leer {
        anchors.centerIn: zeilen
        visible: liste.geladen && liste.anzahl === 0
        symbol: "queue_music"
        titel: Sprache.t("Die Warteschlange ist leer", "The queue is empty")
    }
}
