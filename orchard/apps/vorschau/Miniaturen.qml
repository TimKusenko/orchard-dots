import QtQuick
import qs.dienste
import qs.bausteine

// Miniaturen aller Seiten: Klick springt hin, Strg-Klick/Umschalt-Klick wählt mehrere, Ziehen ordnet um,
// Rechtsklick dreht, löscht, exportiert (auch die ganze Auswahl) oder fügt Seiten aus einer anderen PDF ein.
// Seiten mit Suchtreffern tragen eine kleine Marke mit der Anzahl. PDFs aus Dateien lassen sich hineinziehen.
Item {
    id: wurzel

    required property var vorschau
    property int ziehtVon: -1
    property int ziehtNach: -1
    signal menue(int i, real x, real y)

    ListView {
        id: liste
        anchors.fill: parent
        anchors.topMargin: 14
        anchors.bottomMargin: 10
        clip: true
        spacing: 10
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.vorschau.seiten
        currentIndex: wurzel.vorschau.aktuelleSeite
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Item {
            id: zeile
            required property var modelData
            required property int index
            readonly property string schluessel: modelData.q + "|" + modelData.s
            readonly property bool quer: modelData.drehen % 180 !== 0
            readonly property real weite: Math.max(100, Math.min(220, liste.width - 40))
            readonly property real innenB: quer ? weite * modelData.b / modelData.h : weite
            readonly property real innenH: innenB * modelData.h / modelData.b
            readonly property string bild: (wurzel.vorschau.stand, wurzel.vorschau.bilder[schluessel + "|300"] ?? "")
            readonly property bool an: wurzel.vorschau.aktuelleSeite === index
            readonly property bool markiert: wurzel.vorschau.auswahl.length > 1 && wurzel.vorschau.auswahl.includes(index)
            readonly property int funde: modelData.q === wurzel.vorschau.pfad ? (wurzel.vorschau.trefferJeSeite[modelData.s + 1] ?? 0) : 0
            width: liste.width
            height: (quer ? innenB : innenH) + 30
            Component.onCompleted: if (bild === "")
                wurzel.vorschau.bitte(modelData.q, modelData.s, 300)
            opacity: wurzel.ziehtVon === index ? 0.35 : 1
            Rectangle {
                // Einfügemarke beim Umordnen
                visible: wurzel.ziehtVon >= 0 && wurzel.ziehtNach === zeile.index && wurzel.ziehtNach !== wurzel.ziehtVon
                width: 120
                height: 3
                radius: 1.5
                anchors.horizontalCenter: parent.horizontalCenter
                y: -7
                color: Optik.akzent
            }
            Rectangle {
                id: rahmen
                anchors.horizontalCenter: parent.horizontalCenter
                y: 2
                width: (zeile.quer ? zeile.innenH : zeile.innenB) + 8
                height: (zeile.quer ? zeile.innenB : zeile.innenH) + 8
                radius: 7
                color: zeile.markiert ? Qt.alpha(Optik.akzent, 0.4) : zeile.an ? Qt.alpha(Optik.akzent, 0.22) : "transparent"
                border.width: zeile.an || zeile.markiert ? 2 : 0
                border.color: Optik.akzent
                Rectangle {
                    anchors.centerIn: parent
                    width: zeile.innenB
                    height: zeile.innenH
                    rotation: zeile.modelData.drehen
                    color: "#ffffff"
                    Image {
                        anchors.fill: parent
                        source: zeile.bild !== "" ? "file://" + zeile.bild : ""
                        asynchronous: true
                        sourceSize.width: 300
                    }
                }
                // Marke: so viele Treffer der Suche auf dieser Seite
                Rectangle {
                    visible: zeile.funde > 0
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: -4
                    width: Math.max(20, fundZahl.implicitWidth + 10)
                    height: 20
                    radius: 10
                    color: "#f2a516"
                    Schrift {
                        id: fundZahl
                        anchors.centerIn: parent
                        stufe: "klein"
                        leise: false
                        color: "#1a1a1a"
                        font.weight: Font.DemiBold
                        text: zeile.funde > 99 ? "99+" : String(zeile.funde)
                    }
                }
            }
            // Gewählte Seiten: Zahl in einer Akzent-Pille
            Rectangle {
                visible: zeile.markiert
                anchors.centerIn: nummer
                width: nummer.width + 16
                height: nummer.implicitHeight + 4
                radius: height / 2
                color: Optik.akzent
            }
            Schrift {
                id: nummer
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: rahmen.bottom
                anchors.topMargin: 3
                color: zeile.markiert ? Optik.aufAkzent : leise ? Optik.leise : Optik.text
                text: zeile.modelData.q !== wurzel.vorschau.pfad ? (zeile.index + 1) + " · " + zeile.modelData.q.replace(/^.*\//, "") : String(zeile.index + 1)
                width: Math.min(implicitWidth, liste.width - 20)
                elide: Text.ElideMiddle
                stufe: "klein"
                leise: !zeile.an && !zeile.markiert
                font.weight: zeile.an || zeile.markiert ? Font.DemiBold : Font.Normal
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real startY
                property bool zieht: false
                onPressed: m => {
                    startY = m.y;
                    zieht = false;
                }
                onPositionChanged: m => {
                    if (!(pressedButtons & Qt.LeftButton))
                        return;
                    if (!zieht && Math.abs(m.y - startY) > 8) {
                        zieht = true;
                        wurzel.ziehtVon = zeile.index;
                    }
                    if (zieht) {
                        const p = mapToItem(liste.contentItem, m.x, m.y);
                        const ziel = liste.indexAt(liste.width / 2, p.y);
                        wurzel.ziehtNach = ziel < 0 ? (p.y < 0 ? 0 : wurzel.vorschau.seiten.length - 1) : ziel;
                    }
                }
                onReleased: m => {
                    if (zieht && wurzel.ziehtNach >= 0)
                        wurzel.vorschau.verschiebeSeite(wurzel.ziehtVon, wurzel.ziehtNach);
                    zieht = false;
                    wurzel.ziehtVon = -1;
                    wurzel.ziehtNach = -1;
                }
                onClicked: m => {
                    if (m.button === Qt.RightButton) {
                        const p = mapToItem(wurzel.vorschau, m.x, m.y);
                        wurzel.menue(zeile.index, p.x, p.y);
                    } else
                        wurzel.vorschau.waehleSeite(zeile.index, m.modifiers);
                }
            }
        }
    }
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            for (const u of d.urls) {
                const p = decodeURIComponent(String(u).replace(/^file:\/\//, ""));
                if (/\.pdf$/i.test(p))
                    wurzel.vorschau.einfuegen(p, wurzel.vorschau.seiten.length);
            }
        }
    }
}
