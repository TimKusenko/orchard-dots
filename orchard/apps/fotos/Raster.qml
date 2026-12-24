import QtQuick
import qs.dienste
import qs.bausteine
import "../../module/suche" as S

// Alle Bilder als enges Raster nach Monaten: quadratische Kacheln, 2 px Abstand, feine Rundung.
// Nur sichtbare Zeilen leben; fehlende Vorschaubilder werden erst bestellt, wenn ihre Zeile auftaucht.
ListView {
    id: wurzel

    required property var fotos // Fotos.qml: alle, vorschau(), bitte()
    property int groesse: 150
    readonly property int spalten: Math.max(2, Math.floor((width + 2) / groesse))
    readonly property real zelle: (width + 2) / spalten // die letzte Spalte trägt ihre Lücke über den Rand
    // Zeilen: { kopf: "Dezember 2026", anzahl } oder { von, bis } (Stellen in fotos.alle)
    readonly property var zeilen: {
        const l = [], a = fotos.alle;
        const m = x => {
            const d = new Date(x.d * 1000);
            return d.getFullYear() * 12 + d.getMonth();
        };
        let i = 0;
        while (i < a.length) {
            const d = new Date(a[i].d * 1000), monat = m(a[i]);
            let j = i;
            while (j < a.length && m(a[j]) === monat)
                j++;
            l.push({ kopf: d.toLocaleDateString(Sprache.gebiet, "MMMM yyyy"), anzahl: j - i });
            for (let k = i; k < j; k += spalten)
                l.push({ von: k, bis: Math.min(j, k + spalten) });
            i = j;
        }
        return l;
    }
    signal oeffne(int stelle)
    signal menue(int stelle, real x, real y)

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: zeilen
    cacheBuffer: 400
    reuseItems: true

    delegate: Item {
        id: zeile
        required property var modelData
        readonly property bool kopf: modelData.kopf !== undefined
        width: wurzel.width
        height: kopf ? 50 : wurzel.zelle
        Schrift {
            visible: zeile.kopf
            x: 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            text: zeile.modelData.kopf ?? ""
            groesse: Optik.gross + 5
            font.weight: Font.Bold
            Schrift {
                anchors.left: parent.right
                anchors.leftMargin: 10
                anchors.baseline: parent.baseline
                text: zeile.modelData.anzahl ?? ""
                leise: true
            }
        }
        Row {
            visible: !zeile.kopf
            x: 0
            Repeater {
                model: zeile.kopf ? 0 : zeile.modelData.bis - zeile.modelData.von
                Item {
                    id: kachel
                    required property int index
                    readonly property int stelle: zeile.modelData.von + index
                    readonly property var e: wurzel.fotos.alle[stelle]
                    readonly property string v: e ? wurzel.fotos.vorschau(e) : ""
                    width: wurzel.zelle
                    height: wurzel.zelle
                    onVChanged: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    Component.onCompleted: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    S.Rundbild {
                        x: 0
                        y: 0
                        width: parent.width - 2
                        height: parent.height - 2
                        rund: 3
                        mass: 256
                        // Bis das Vorschaubild da ist, liest Qt das Original verkleinert (JPEG/PNG können das schnell).
                        source: kachel.v !== "" ? "file://" + kachel.v : kachel.e && kachel.e.qt ? wurzel.fotos.url(kachel.e.p) : ""
                        scale: maus.pressed ? 0.97 : 1
                        Behavior on scale {
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                        // Überfahren: ein leichter Schleier statt eines dicken Rahmens
                        Rectangle {
                            anchors.fill: parent
                            radius: 3
                            color: maus.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
                            border.width: kachel.activeFocus ? 2 : 0
                            border.color: Optik.akzent
                        }
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton) {
                                const p = mapToItem(wurzel, e.x, e.y);
                                wurzel.menue(kachel.stelle, p.x, p.y);
                            } else
                                wurzel.oeffne(kachel.stelle);
                        }
                    }
                }
            }
        }
    }
}
