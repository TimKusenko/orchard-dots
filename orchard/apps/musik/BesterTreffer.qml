import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.musik

// Große Karte für den besten Treffer der Suche: ein Künstler (rundes Bild) oder ein Titel (Cover).
// Klick öffnet den Künstler bzw. das Album, der runde Knopf spielt sofort.
Rectangle {
    id: wurzel

    property var eintrag: null
    property var titelListe: [] // zum Abspielen ab diesem Titel
    readonly property bool kuenstler: eintrag?.art === "kuenstler"

    radius: Optik.kartenRundung
    color: maus.containsMouse ? Optik.beruehrt : Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035)
    border.width: 1
    border.color: Optik.kartenLinie
    clip: true
    Behavior on color {
        ColorAnimation {
            duration: Bewegung.effekt
        }
    }

    CoverHauch {
        anchors.fill: parent
        radius: parent.radius
        cover: Bibliothek.cover(wurzel.eintrag?.cover ?? "", 300)
        staerke: 0.35
    }
    Cover {
        id: bild
        x: 20
        y: 20
        width: Math.min(112, parent.height - 104)
        height: width
        mass: 300
        cover: wurzel.eintrag?.cover ?? ""
        rund: wurzel.kuenstler
        symbol: wurzel.kuenstler ? "person" : "music_note"
        scale: maus.containsMouse ? 1.04 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
    }
    Column {
        x: 20
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: parent.width - 96
        spacing: 3
        Schrift {
            width: parent.width
            text: wurzel.kuenstler ? (wurzel.eintrag?.name ?? "") : (wurzel.eintrag?.titel ?? "")
            groesse: 24
            font.weight: Font.Bold
        }
        Row {
            spacing: 8
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: art.implicitWidth + 14
                height: 20
                radius: 10
                color: Qt.alpha(Optik.akzent, 0.16)
                Schrift {
                    id: art
                    anchors.centerIn: parent
                    text: wurzel.kuenstler ? Sprache.t("Künstler", "Artist") : Sprache.t("Titel", "Song")
                    groesse: Optik.klein
                    color: Optik.akzent
                    font.weight: Font.DemiBold
                }
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                visible: !wurzel.kuenstler
                width: Math.min(implicitWidth, wurzel.width - 190)
                text: wurzel.eintrag?.kuenstler ?? ""
                leise: true
            }
        }
    }
    Knopf {
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 16
        width: 50
        height: 50
        radius: 25
        aktiv: true
        symbol: "play_arrow"
        symbolGroesse: 28
        opacity: maus.containsMouse || beruehrt ? 1 : 0.9
        Accessible.name: Sprache.t("Abspielen", "Play")
        onGedrueckt: {
            if (wurzel.kuenstler)
                Bibliothek.spiele({ art: "kuenstler", id: wurzel.eintrag.id });
            else {
                const ids = wurzel.titelListe.map(t => t.id);
                const ab = Math.max(0, ids.indexOf(wurzel.eintrag.id));
                Bibliothek.spiele(ab >= 0 && ids.length ? { titel: ids, ab: ab } : { titel: [wurzel.eintrag.id] });
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            if (wurzel.kuenstler)
                Ansicht.oeffne("kuenstler", wurzel.eintrag.id);
            else if (wurzel.eintrag?.album_id)
                Ansicht.oeffne("album", wurzel.eintrag.album_id);
        }
    }
}
