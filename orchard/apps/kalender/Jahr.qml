import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Jahr: zwölf kleine Monate, Tage mit Terminen getönt (je mehr, desto kräftiger). Klick: Tag, Monatsname: Monat.
Item {
    id: wurzel

    required property var kal
    property date datum: new Date()
    readonly property int spalten: width > 900 ? 4 : 3
    readonly property real feldB: (width - 24 * (spalten - 1)) / spalten
    readonly property real feldH: (height - 20 * (12 / spalten - 1)) / (12 / spalten)
    property date jetzt: new Date()
    // Anzahl Termine je Tag
    readonly property var dichte: {
        const m = {};
        for (const t of kal.sichtbare) {
            let d = Z.tag(Z.lies(t.beginn));
            const e = t.ganztag ? Z.lies(t.ende) : new Date(+Z.lies(t.ende) - 60000);
            for (let i = 0; i < 40 && (d < e || i === 0); i++) {
                const k = Z.tagText(d);
                m[k] = (m[k] || 0) + 1;
                d = Z.plusTage(d, 1);
            }
        }
        return m;
    }

    Repeater {
        model: 12
        Item {
            id: monat
            required property int index
            readonly property date erster: new Date(wurzel.datum.getFullYear(), index, 1)
            readonly property date start: Z.wochenStart(erster, wurzel.kal.wochenBeginn)
            readonly property real zelle: Math.min((width - 4) / 7, (height - 52) / 6)
            x: (index % wurzel.spalten) * (wurzel.feldB + 24)
            y: Math.floor(index / wurzel.spalten) * (wurzel.feldH + 20)
            width: wurzel.feldB
            height: wurzel.feldH
            Schrift {
                text: monat.erster.toLocaleDateString(Sprache.gebiet, "MMMM")
                stufe: "ueberschrift"
                groesse: Optik.gross + 2
                color: monat.index === wurzel.jetzt.getMonth() && monat.erster.getFullYear() === wurzel.jetzt.getFullYear() ? Optik.akzent : Optik.text
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kal.zeigeMonat(monat.erster)
                }
            }
            Grid {
                y: 28
                columns: 7
                Repeater {
                    model: 7
                    Schrift {
                        required property int index
                        width: monat.zelle
                        height: 16
                        horizontalAlignment: Text.AlignHCenter
                        text: Sprache.gebiet.dayName((index + wurzel.kal.wochenBeginn) % 7, Locale.NarrowFormat)
                        stufe: "klein"
                        groesse: Optik.klein - 2
                    }
                }
                Repeater {
                    model: 42
                    Item {
                        id: tagF
                        required property int index
                        readonly property date d: Z.plusTage(monat.start, index)
                        readonly property bool hier: d.getMonth() === monat.index
                        readonly property int n: hier ? (wurzel.dichte[Z.tagText(d)] ?? 0) : 0
                        readonly property bool heute: Z.gleicherTag(d, wurzel.jetzt)
                        width: monat.zelle
                        height: monat.zelle
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - 3
                            height: width
                            radius: width / 2
                            visible: tagF.hier && (tagF.n > 0 || tagF.heute)
                            color: tagF.heute ? Optik.akzent : Qt.alpha(Optik.akzent, Math.min(0.55, 0.14 + tagF.n * 0.1))
                        }
                        Schrift {
                            anchors.centerIn: parent
                            visible: tagF.hier
                            text: tagF.d.getDate()
                            groesse: Optik.klein - 1
                            color: tagF.heute ? Optik.aufAkzent : Optik.text
                            font.weight: tagF.heute || tagF.n > 0 ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: tagF.hier
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.kal.zeigeTag(tagF.d)
                        }
                    }
                }
            }
        }
    }
}
