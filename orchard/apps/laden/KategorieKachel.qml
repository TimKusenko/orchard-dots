import QtQuick
import qs.dienste
import qs.bausteine

// Eine Kategorie auf „Entdecken“: getöntes Symbol, Name, Anzahl. Ein Klick öffnet ihre Seite.
Karte {
    id: wurzel

    property var k: null // Eintrag aus katalog.json (symbol, …)
    property string name: ""
    property int anzahl: 0
    property string unter: "" // statt der Anzahl
    signal gewaehlt

    height: 58
    radius: Optik.kartenRundung + 2
    beruehrt: maus.containsMouse
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: name
    Keys.onReturnPressed: gewaehlt()
    border.color: activeFocus ? Optik.akzent : Optik.kartenLinie

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wurzel.gewaehlt()
    }
    Rectangle {
        id: zeichen
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        width: 38
        height: 38
        radius: 11
        color: Qt.alpha(Optik.akzent, 0.16)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.k?.symbol ?? "apps"
            groesse: 21
            color: Optik.akzent
        }
    }
    Column {
        anchors {
            left: zeichen.right
            leftMargin: 10
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        Schrift {
            width: parent.width
            text: wurzel.name
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            text: wurzel.unter !== "" ? wurzel.unter : wurzel.anzahl === 1 ? Sprache.t("1 Programm", "1 program") : Sprache.t("%1 Programme", "%1 programs").arg(wurzel.anzahl)
            leise: true
            groesse: Optik.klein
        }
    }
}
