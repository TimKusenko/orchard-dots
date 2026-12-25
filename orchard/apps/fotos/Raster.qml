import QtQuick
import qs.dienste
import qs.bausteine
import "../../module/suche" as S

// Alle Bilder als enges Raster nach Tagen, Monaten oder Jahren (oder nach Gruppen wie bei Duplikaten):
// quadratische Kacheln, 2 px Abstand, feine Rundung. Nur sichtbare Zeilen leben; fehlende Vorschaubilder
// werden erst bestellt, wenn ihre Zeile auftaucht.
ListView {
    id: wurzel

    required property var fotos // Fotos.qml: alle, vorschau(), bitte(), auswahl, sammlung
    property int groesse: 150
    property string gliederung: "monate" // tage | monate | jahre | gruppen (Einträge tragen g und gt)
    readonly property int spalten: Math.max(2, Math.floor((width + 2) / groesse))
    readonly property real zelle: (width + 2) / spalten // die letzte Spalte trägt ihre Lücke über den Rand
    readonly property bool waehlt: fotos.waehlt

    function tagText(d) {
        const heute = new Date(), gestern = new Date(heute.getFullYear(), heute.getMonth(), heute.getDate() - 1);
        if (d.toDateString() === heute.toDateString())
            return Sprache.t("Heute", "Today");
        if (d.toDateString() === gestern.toDateString())
            return Sprache.t("Gestern", "Yesterday");
        return d.toLocaleDateString(Sprache.gebiet, d.getFullYear() === heute.getFullYear() ? Sprache.t("dddd, d. MMMM", "dddd, d MMMM") : Sprache.t("dddd, d. MMMM yyyy", "dddd, d MMMM yyyy"));
    }
    // Zeilen: { kopf: "Dezember 2026", anzahl, von, bis } oder { von, bis } (Stellen in fotos.alle)
    readonly property var zeilen: {
        const l = [], a = fotos.alle, art = gliederung;
        const schluessel = x => {
            if (art === "gruppen")
                return x.g;
            const d = new Date(x.d * 1000);
            return art === "jahre" ? d.getFullYear() : art === "tage" ? d.getFullYear() * 10000 + d.getMonth() * 100 + d.getDate() : d.getFullYear() * 12 + d.getMonth();
        };
        let i = 0;
        while (i < a.length) {
            const d = new Date(a[i].d * 1000), k = schluessel(a[i]);
            let j = i;
            while (j < a.length && schluessel(a[j]) === k)
                j++;
            const kopf = art === "gruppen" ? a[i].gt ?? "" : art === "jahre" ? String(d.getFullYear()) : art === "tage" ? tagText(d) : d.toLocaleDateString(Sprache.gebiet, "MMMM yyyy");
            l.push({ kopf: kopf, anzahl: j - i, von: i, bis: j });
            for (let m = i; m < j; m += spalten)
                l.push({ von: m, bis: Math.min(j, m + spalten) });
            i = j;
        }
        return l;
    }
    signal oeffne(int stelle)
    signal menue(int stelle, real x, real y)
    signal gruppenAktion(int von, int bis)
    property string gruppenKnopf: "" // Beschriftung des Knopfs in jedem Gruppenkopf (leer: keiner)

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
            id: kopfText
            visible: zeile.kopf
            x: 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            width: Math.min(implicitWidth, parent.width - 220)
            text: zeile.modelData.kopf ?? ""
            groesse: wurzel.gliederung === "tage" || wurzel.gliederung === "gruppen" ? Optik.gross + 2 : Optik.gross + 5
            font.weight: Font.Bold
            Schrift {
                anchors.left: parent.right
                anchors.leftMargin: 10
                anchors.baseline: parent.baseline
                text: wurzel.gliederung === "gruppen" ? "" : zeile.modelData.anzahl ?? ""
                leise: true
            }
        }
        Knopf {
            visible: zeile.kopf && wurzel.gruppenKnopf !== ""
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            height: 30
            symbol: "delete_sweep"
            text: wurzel.gruppenKnopf
            onGedrueckt: wurzel.gruppenAktion(zeile.modelData.von, zeile.modelData.bis)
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
                    readonly property bool gewaehlt: e ? wurzel.fotos.auswahl[e.p] === true : false
                    width: wurzel.zelle
                    height: wurzel.zelle
                    onVChanged: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    Component.onCompleted: if (v === "" && e)
                        wurzel.fotos.bitte(e.p)
                    S.Rundbild {
                        id: bild
                        x: 0
                        y: 0
                        width: parent.width - 2
                        height: parent.height - 2
                        rund: 3
                        mass: 256
                        // Bis das Vorschaubild da ist, liest Qt das Original verkleinert (JPEG/PNG können das schnell).
                        source: kachel.v !== "" ? "file://" + kachel.v : kachel.e && kachel.e.qt ? wurzel.fotos.url(kachel.e.p) : ""
                        scale: maus.pressed ? 0.97 : kachel.gewaehlt ? 0.9 : 1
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
                            border.width: kachel.activeFocus || kachel.gewaehlt ? 2 : 0
                            border.color: Optik.akzent
                        }
                        // Favorit: kleines Herz unten links
                        Symbol {
                            visible: kachel.e ? wurzel.fotos.sammlung.favoriten[kachel.e.p] === true : false
                            x: 6
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            name: "favorite"
                            voll: true
                            groesse: Math.max(13, Math.min(18, wurzel.zelle * 0.12))
                            color: "white"
                            style: Text.Raised
                            styleColor: Qt.rgba(0, 0, 0, 0.45)
                        }
                        // Bei Duplikaten: welches Bild bleibt
                        Rectangle {
                            visible: kachel.e?.behalten === true
                            x: 6
                            y: 6
                            width: behaltenText.implicitWidth + 14
                            height: 22
                            radius: 11
                            color: Optik.akzent
                            Schrift {
                                id: behaltenText
                                anchors.centerIn: parent
                                text: Sprache.t("Behalten", "Keep")
                                groesse: Optik.klein - 1
                                color: Optik.aufAkzent
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                    // Auswahl: Haken oben rechts (leerer Kreis beim Überfahren, solange ausgewählt wird)
                    Rectangle {
                        visible: kachel.gewaehlt || wurzel.waehlt && maus.containsMouse
                        anchors.right: parent.right
                        anchors.rightMargin: 9
                        y: 7
                        width: 22
                        height: 22
                        radius: 11
                        color: kachel.gewaehlt ? Optik.akzent : Qt.rgba(0, 0, 0, 0.25)
                        border.width: 2
                        border.color: "white"
                        Symbol {
                            visible: kachel.gewaehlt
                            anchors.centerIn: parent
                            name: "check"
                            groesse: 14
                            color: Optik.aufAkzent
                        }
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: m => {
                            if (m.button === Qt.RightButton) {
                                const p = mapToItem(wurzel, m.x, m.y);
                                wurzel.menue(kachel.stelle, p.x, p.y);
                            } else if (m.modifiers & Qt.ShiftModifier)
                                wurzel.fotos.waehleBis(kachel.stelle);
                            else if (m.modifiers & Qt.ControlModifier || wurzel.waehlt)
                                wurzel.fotos.waehle(kachel.stelle);
                            else
                                wurzel.oeffne(kachel.stelle);
                        }
                        onDoubleClicked: m => {
                            if (wurzel.waehlt && m.button === Qt.LeftButton && !(m.modifiers & (Qt.ControlModifier | Qt.ShiftModifier)))
                                wurzel.oeffne(kachel.stelle);
                        }
                    }
                }
            }
        }
    }
}
