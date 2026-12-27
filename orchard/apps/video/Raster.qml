import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import "zeit.js" as Zeit

// Videos oder Ordner als Raster. eintraege: [{p, n, o, d, v, …}] oder Ordner [{ordner, n, anzahl, v, d}].
// Der Kopf (Titel, Sortierung, Zurück) kommt als Kinder in die Kopfzeile.
Item {
    id: wurzel

    property var eintraege: []
    property int aenderung: 0 // steigt, wenn Vorschaubilder kommen
    property var gesehen: ({})
    property string titel: ""
    property string zusatz: ""
    property bool ordner: false
    default property alias kopfInhalt: kopfReihe.data
    property alias kopfLinks: linksReihe.data
    readonly property int spalten: Math.max(1, Math.floor((width - 32) / (width > 1180 ? 290 : 250)))
    readonly property alias gitter: gitter
    signal oeffnen(var e)
    signal menue(var e, Item von, real x, real y)

    Item {
        id: kopf
        x: Rahmen.rand
        width: parent.width - 2 * Rahmen.rand
        height: 40
        Row {
            id: linksReihe
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
        }
        Schrift {
            id: kopfTitel
            anchors.left: linksReihe.right
            anchors.leftMargin: linksReihe.children.length > 0 ? 8 : 0
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.titel
            groesse: Optik.gross + 9
            font.weight: Font.Bold
            width: Math.min(implicitWidth, parent.width - kopfReihe.width - 80)
        }
        Schrift {
            anchors.left: kopfTitel.right
            anchors.leftMargin: 10
            anchors.baseline: kopfTitel.baseline
            text: wurzel.zusatz
            leise: true
        }
        Row {
            id: kopfReihe
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
        }
    }
    GridView {
        id: gitter
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: Rahmen.rand - 10
            rightMargin: 12
        }
        clip: true
        cellWidth: Math.floor((width - 4) / wurzel.spalten)
        cellHeight: Math.round((cellWidth - 20) * 9 / 16) + 76
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 600
        keyNavigationEnabled: true
        model: wurzel.eintraege.length
        ScrollBar.vertical: ScrollBar {}
        delegate: Item {
            id: zelle
            required property int index
            readonly property var e: (wurzel.aenderung, wurzel.eintraege[index] ?? null)
            readonly property var g: e && !wurzel.ordner ? (wurzel.gesehen[e.p] ?? null) : null
            width: gitter.cellWidth
            height: gitter.cellHeight
            Kachel {
                id: kachel
                x: 10
                y: 10
                width: parent.width - 20
                visible: zelle.e !== null
                ordner: wurzel.ordner
                titel: zelle.e?.n ?? ""
                bild: zelle.e?.v ?? ""
                dauer: zelle.e?.d ?? 0
                anzahl: zelle.e?.anzahl ?? 0
                anteil: zelle.g && Zeit.fortsetzen(zelle.g.pos, zelle.g.dauer) > 0 ? Zeit.anteil(zelle.g.pos, zelle.g.dauer) : 0
                zeile: {
                    const e = zelle.e;
                    if (!e)
                        return "";
                    if (wurzel.ordner)
                        return e.anzahl === 1 ? Sprache.t("1 Video", "1 video") : e.anzahl + Sprache.t(" Videos", " videos");
                    const g = zelle.g;
                    const rest = g ? Zeit.fortsetzen(g.pos, g.dauer) : 0;
                    if (rest > 0)
                        return Sprache.t("Noch ", "") + Zeit.lang(g.dauer - g.pos, Sprache.deutsch) + Sprache.t("", " left");
                    if (g && g.fertig)
                        return Sprache.t("Gesehen", "Watched") + (e.o !== "" ? " · " + e.o : "");
                    return [e.o, e.d > 0 ? Zeit.lang(e.d, Sprache.deutsch) : ""].filter(x => x !== "").join(" · ");
                }
                onOeffnen: wurzel.oeffnen(zelle.e)
                onMenue: (x, y) => wurzel.menue(zelle.e, kachel, x, y)
            }
        }
    }
}
