import QtQuick
import qs.dienste
import qs.bausteine

// Die Notizen links: Angeheftetes zuerst, dann die zuletzt geänderten.
ListView {
    id: wurzel

    property string gewaehlt: ""
    property var angeheftet: []
    property var stellen: ({}) // Treffer der Volltextsuche: pfad → Textstelle
    signal oeffne(string pfad)
    signal menue(var notiz, real x, real y)

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    spacing: 2
    keyNavigationEnabled: false
    section.property: "gruppe"
    section.delegate: Schrift {
        required property string section
        width: ListView.view.width
        height: 30
        leftPadding: 12
        text: section === "a" ? Sprache.t("Angeheftet", "Pinned") : Sprache.t("Notizen", "Notes")
        leise: true
        groesse: Optik.klein
        font.weight: Font.DemiBold
        visible: wurzel.angeheftet.length > 0
    }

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
        readonly property var n: modelData
        readonly property bool an: wurzel.gewaehlt === n.pfad
        width: ListView.view.width
        height: 74
        Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 2
            anchors.rightMargin: 2
            radius: Optik.kartenRundung
            color: zeile.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.32 : 0.22) : maus.containsMouse ? Optik.beruehrt : "transparent"
        }
        Schrift {
            id: titel
            x: 14
            y: 10
            width: parent.width - 28 - (stift.visible ? 20 : 0)
            text: zeile.n.titel
            font.weight: Font.DemiBold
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
        Schrift {
            id: zeit
            x: 14
            y: 32
            text: wurzel.wann(zeile.n.zeit) + (zeile.n.ordner ? "  ·  " + zeile.n.ordner : "")
            groesse: Optik.klein
            color: zeile.an ? Optik.text : Optik.leise
        }
        Schrift {
            x: 14
            y: 50
            width: parent.width - 28
            text: wurzel.stellen[zeile.n.pfad] || zeile.n.anfang || Sprache.t("Leer", "Empty")
            leise: true
            groesse: Optik.klein
        }
        Schrift {
            visible: zeile.n.offen + zeile.n.fertig > 0
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 32
            text: "☑ " + zeile.n.fertig + "/" + (zeile.n.offen + zeile.n.fertig)
            groesse: Optik.klein
            color: zeile.n.offen === 0 ? Optik.gut : Optik.leise
        }
        MouseArea {
            id: maus
            anchors.fill: parent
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
