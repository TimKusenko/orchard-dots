import QtQuick
import qs.dienste
import qs.bausteine
import "Schreiben.js" as Schreiben

// Die Notizen links: Angeheftetes zuerst, dann die zuletzt geänderten.
ListView {
    id: wurzel

    property string gewaehlt: ""
    property var angeheftet: []
    property var stellen: ({}) // Treffer der Volltextsuche: pfad → Textstelle
    property string hervor: "" // Suchwörter, die in Titel und Vorschau hervorgehoben werden
    signal oeffne(string pfad)
    property var titelVon: n => n.titel // die App zeigt bei neuen Notizen schon die erste Zeile
    signal menue(var notiz, real x, real y)

    function wann(s) {
        const d = new Date(s * 1000), jetzt = new Date();
        if (d.toDateString() === jetzt.toDateString())
            return d.toLocaleTimeString(Sprache.gebiet, "HH:mm");
        if (jetzt - d < 6 * 86400000)
            return d.toLocaleDateString(Sprache.gebiet, "dddd");
        return d.toLocaleDateString(Sprache.gebiet, d.getFullYear() === jetzt.getFullYear() ? "d. MMM" : "dd.MM.yyyy");
    }

    delegate: Item {
        id: zeile
        required property var modelData
        required property int index
        readonly property var n: modelData
        readonly property bool an: wurzel.gewaehlt === n.pfad
        // Abschnittskopf (Angeheftet, Heute, Gestern …), wenn sich der Abschnitt gegenüber der Zeile davor ändert
        readonly property bool kopf: (n.abschnitt ?? "") !== "" && (index === 0 || wurzel.model[index - 1]?.abschnitt !== n.abschnitt)
        readonly property int oben: kopf ? 34 : 0
        width: ListView.view.width
        height: 60 + oben
        Schrift {
            visible: zeile.kopf
            x: 14
            y: 12
            text: zeile.n.abschnitt ?? ""
            groesse: Optik.klein
            font.weight: Font.Bold
            leise: true
        }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: zeile.oben
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            radius: Optik.kartenRundung
            color: zeile.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.32 : 0.22) : maus.containsMouse ? Optik.beruehrt : "transparent"
        }
        Schrift {
            id: titel
            x: 14
            y: 10 + zeile.oben
            width: parent.width - 28 - (stift.visible ? 20 : 0) - (aufg.visible ? aufg.implicitWidth + 8 : 0)
            text: wurzel.hervor === "" ? wurzel.titelVon(zeile.n) : Schreiben.markiere(wurzel.titelVon(zeile.n), wurzel.hervor, Optik.akzent)
            textFormat: wurzel.hervor === "" ? Text.PlainText : Text.StyledText
            font.weight: Font.DemiBold
        }
        Schrift {
            id: aufg
            visible: zeile.n.offen + zeile.n.fertig > 0
            anchors.right: stift.visible ? stift.left : parent.right
            anchors.rightMargin: stift.visible ? 6 : 14
            anchors.verticalCenter: titel.verticalCenter
            text: zeile.n.fertig + "/" + (zeile.n.offen + zeile.n.fertig)
            groesse: Optik.klein
            font.features: ({ tnum: 1 })
            color: zeile.n.offen === 0 ? Optik.gut : Optik.leise
        }
        Symbol {
            id: stift
            visible: zeile.n.gruppe === "a"
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: titel.verticalCenter
            name: "push_pin"
            voll: true
            groesse: 14
            color: Optik.akzent
        }
        // Wie im Notizbuch: Datum und Vorschau in einer Zeile
        Schrift {
            id: datum
            x: 14
            y: 33 + zeile.oben
            text: wurzel.wann(zeile.n.zeit)
            groesse: Optik.klein
            color: zeile.an ? Optik.text : Optik.leise
            font.features: ({ tnum: 1 })
        }
        Schrift {
            anchors.left: datum.right
            anchors.leftMargin: 8
            anchors.right: parent.right
            anchors.rightMargin: 14
            anchors.verticalCenter: datum.verticalCenter
            readonly property string roh: wurzel.stellen[zeile.n.pfad] || zeile.n.anfang || Sprache.t("Kein weiterer Text", "No additional text")
            text: wurzel.hervor === "" ? roh : Schreiben.markiere(roh, wurzel.hervor, Optik.akzent)
            textFormat: wurzel.hervor === "" ? Text.PlainText : Text.StyledText
            groesse: Optik.klein
            leise: true
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            anchors.topMargin: zeile.oben
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                if (e.button === Qt.RightButton)
                    wurzel.menue(zeile.n, mapToItem(wurzel, e.x, e.y).x, mapToItem(wurzel, e.x, e.y).y);
                else
                    wurzel.oeffne(zeile.n.pfad);
            }
        }
    }
}
