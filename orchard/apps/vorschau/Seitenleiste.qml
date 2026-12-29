import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Seitenleiste der PDF-Ansicht mit Reitern: Seiten (Miniaturen), Inhalt (Lesezeichen der Datei),
// Treffer der Suche mit Textausschnitt und Notizen (alle Anmerkungen). Reiter ohne Inhalt bleiben weg;
// nur der gezeigte Reiter wird gebaut (Loader), damit die Leiste wenig Speicher braucht.
Item {
    id: wurzel

    required property var vorschau
    signal menue(int i, real x, real y)

    readonly property var reiterListe: {
        const l = [["seiten", "Seiten", "Pages", "grid_view"]];
        if (vorschau.inhalt.length > 0)
            l.push(["inhalt", "Inhalt", "Contents", "toc"]);
        if (vorschau.suchText.trim().length >= 2)
            l.push(["treffer", "Treffer", "Results", "search"]);
        if (vorschau.anmerkungsListe.length > 0)
            l.push(["notizen", "Notizen", "Notes", "sticky_note_2"]);
        return l;
    }
    readonly property string aktiv: reiterListe.some(r => r[0] === vorschau.reiter) ? vorschau.reiter : "seiten"

    Segmente {
        id: reiter
        visible: wurzel.reiterListe.length > 1
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        height: 32
        knapp: true
        werte: wurzel.reiterListe
        wert: wurzel.aktiv
        onGewaehlt: id => wurzel.vorschau.reiter = id
    }
    Schrift {
        id: kopf
        visible: wurzel.aktiv !== "seiten"
        x: 14
        width: parent.width - 28
        anchors.top: reiter.visible ? reiter.bottom : parent.top
        anchors.topMargin: 12
        stufe: "abschnitt"
        text: wurzel.aktiv === "inhalt" ? Sprache.t("Inhalt", "Contents") : wurzel.aktiv === "notizen" ? Sprache.t("%1 Anmerkungen", "%1 annotations").arg(wurzel.vorschau.anmerkungsListe.length) : wurzel.vorschau.treffer.length === 0 ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("%1 Treffer", "%1 results").arg(wurzel.vorschau.treffer.length)
    }
    Loader {
        anchors.top: kopf.visible ? kopf.bottom : reiter.visible ? reiter.bottom : parent.top
        anchors.topMargin: kopf.visible ? 6 : reiter.visible ? 4 : 0
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        sourceComponent: wurzel.aktiv === "inhalt" ? inhaltTeil : wurzel.aktiv === "treffer" ? trefferTeil : wurzel.aktiv === "notizen" ? notizenTeil : seitenTeil
    }

    Component {
        id: seitenTeil
        Miniaturen {
            vorschau: wurzel.vorschau
            onMenue: (i, x, y) => wurzel.menue(i, x, y)
        }
    }

    // Lesezeichen der Datei, eingerückt nach Tiefe; die Stelle, an der man gerade liest, ist hervorgehoben.
    Component {
        id: inhaltTeil
        ListView {
            id: inhaltListe
            clip: true
            leftMargin: 8
            rightMargin: 8
            bottomMargin: 10
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.vorschau.inhalt
            readonly property int hier: {
                const l = wurzel.vorschau.inhalt, s = wurzel.vorschau.seiteInDatei(wurzel.vorschau.aktuelleSeite);
                let b = -1;
                for (let i = 0; i < l.length; i++)
                    if (l[i].seite > 0 && l[i].seite <= s && (b < 0 || l[i].seite > l[b].seite))
                        b = i; // bei mehreren Einträgen auf derselben Seite der erste
                return b;
            }
            delegate: LeistenZeile {
                required property var modelData
                required property int index
                width: inhaltListe.width - 16
                implicitHeight: modelData.tiefe === 0 ? 34 : 30
                text: "\u2003".repeat(modelData.tiefe) + modelData.titel
                zusatz: modelData.seite > 0 ? String(modelData.seite) : ""
                an: inhaltListe.hier === index
                onGewaehlt: wurzel.vorschau.zeigeDateiSeite(modelData.seite)
            }
        }
    }

    // Fundstellen mit ein paar Wörtern davor und danach; die aktuelle ist hervorgehoben.
    Component {
        id: trefferTeil
        ListView {
            id: trefferListe
            clip: true
            leftMargin: 8
            rightMargin: 8
            bottomMargin: 10
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.vorschau.treffer
            currentIndex: wurzel.vorschau.trefferStelle
            onCurrentIndexChanged: if (currentIndex >= 0)
                positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Rectangle {
                id: fund
                required property var modelData
                required property int index
                readonly property bool an: wurzel.vorschau.trefferStelle === index
                width: trefferListe.width - 16
                height: spalte.implicitHeight + 14
                radius: Math.max(4, Math.min(12, Math.round(Optik.rundung * 0.35)))
                color: an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.24 : 0.16) : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)) : "transparent"
                Column {
                    id: spalte
                    x: 10
                    y: 7
                    width: parent.width - 20
                    spacing: 2
                    Schrift {
                        stufe: "klein"
                        text: Sprache.t("Seite %1", "Page %1").arg(fund.modelData.seite)
                    }
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        maximumLineCount: 3
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                        color: Optik.text
                        font.family: Optik.schrift
                        font.pixelSize: Optik.klein + 1
                        readonly property string fundFarbe: Optik.dunkel ? "#ffd166" : "#9a5b00"
                        text: wurzel.vorschau.html(fund.modelData.vor ?? "") + " <b><font color=\"" + fundFarbe + "\">" + wurzel.vorschau.html(fund.modelData.fund ?? wurzel.vorschau.suchText) + "</font></b> " + wurzel.vorschau.html(fund.modelData.nach ?? "")
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        wurzel.vorschau.trefferStelle = fund.index;
                        wurzel.vorschau.zeigeTreffer();
                    }
                }
            }
        }
    }

    // Alle Anmerkungen in Seitenfolge: Klick springt hin und wählt sie aus.
    Component {
        id: notizenTeil
        ListView {
            id: notizListe
            clip: true
            leftMargin: 8
            rightMargin: 8
            bottomMargin: 10
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.vorschau.anmerkungsListe
            delegate: Rectangle {
                id: eintrag
                required property var modelData
                readonly property bool an: wurzel.vorschau.gewaehlt.k === modelData.k && wurzel.vorschau.gewaehlt.i === modelData.i
                width: notizListe.width - 16
                height: Math.max(40, spalte.implicitHeight + 14)
                radius: Math.max(4, Math.min(12, Math.round(Optik.rundung * 0.35)))
                color: an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.24 : 0.16) : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)) : "transparent"
                Rectangle {
                    id: punkt
                    x: 10
                    y: 10
                    width: 22
                    height: 22
                    radius: 6
                    color: Qt.alpha(eintrag.modelData.farbe, 0.85)
                    Symbol {
                        anchors.centerIn: parent
                        name: eintrag.modelData.symbol
                        groesse: 15
                        color: Qt.colorEqual(eintrag.modelData.farbe, "#ffffff") || eintrag.modelData.hell ? "#1a1a1a" : "#ffffff"
                    }
                }
                Column {
                    id: spalte
                    anchors.left: punkt.right
                    anchors.leftMargin: 9
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    y: 7
                    spacing: 1
                    Schrift {
                        width: parent.width
                        text: eintrag.modelData.titel
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                    }
                    Schrift {
                        stufe: "klein"
                        text: Sprache.t("Seite %1", "Page %1").arg(eintrag.modelData.seite + 1)
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.vorschau.zeigeAnmerkung(eintrag.modelData)
                }
            }
        }
    }
}
