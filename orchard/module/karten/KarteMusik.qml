import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.uebersicht
import qs.module.musik

// Musik: das Cover als kleine drehende Platte. In einer hohen Karte alles untereinander.
// Läuft nichts: kleinere Platte, ein Satz und ein Knopf, der das Musik-Programm öffnet – keine leere Fläche.
Item {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property bool hoch: height > width * 1.3
    Component.onCompleted: Medien.gebraucht++
    Component.onDestruction: Medien.gebraucht--

    Platte {
        id: huelle
        kranz: false
        cover: Medien.da ? (wurzel.s?.trackArtUrl ?? "") : ""
        da: Medien.da
        laeuft: Medien.laeuft
        width: wurzel.hoch ? Math.min(Medien.da ? 148 : 104, wurzel.width - 44) : Medien.da ? 112 : 84
        height: width
        x: wurzel.hoch ? (wurzel.width - width) / 2 : 14
        y: wurzel.hoch ? (Medien.da ? 20 : (wurzel.height - width - leer.height - 18) / 2) : Medien.da ? 14 : (wurzel.height - height) / 2
    }
    Column {
        id: leer
        visible: !Medien.da
        x: wurzel.hoch ? 12 : huelle.x + huelle.width + 14
        width: wurzel.width - x - 12
        y: wurzel.hoch ? huelle.y + huelle.height + 18 : (wurzel.height - height) / 2
        spacing: 4
        Schrift {
            width: parent.width
            horizontalAlignment: wurzel.hoch ? Text.AlignHCenter : Text.AlignLeft
            text: Sprache.t("Gerade still", "Nothing playing")
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            horizontalAlignment: wurzel.hoch ? Text.AlignHCenter : Text.AlignLeft
            wrapMode: Text.Wrap
            maximumLineCount: 3
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Titel und Knöpfe erscheinen, sobald etwas spielt.", "Title and controls appear once something plays.")
        }
        Item {
            width: 1
            height: 6
        }
        Knopf {
            anchors.horizontalCenter: wurzel.hoch ? parent.horizontalCenter : undefined
            height: 32
            radius: 16
            symbol: "library_music"
            symbolGroesse: 16
            text: Sprache.t("Musik öffnen", "Open Music")
            aktiv: true
            onGedrueckt: {
                Quickshell.execDetached(["orchard-app", "musik"]);
                Flaechen.schliesse();
            }
        }
    }
    Column {
        visible: Medien.da
        x: wurzel.hoch ? 14 : huelle.x + huelle.width + 12
        y: wurzel.hoch ? huelle.y + huelle.height + 16 : huelle.y + (huelle.height - height) / 2
        width: wurzel.width - x - 14
        spacing: 4
        Schrift {
            width: parent.width
            horizontalAlignment: wurzel.hoch ? Text.AlignHCenter : Text.AlignLeft
            text: wurzel.s?.trackTitle ?? ""
            font.weight: Font.DemiBold
            groesse: wurzel.hoch ? Optik.gross + 2 : Optik.gross
            wrapMode: Text.Wrap
            maximumLineCount: wurzel.hoch ? 2 : 3
        }
        Schrift {
            width: parent.width
            horizontalAlignment: wurzel.hoch ? Text.AlignHCenter : Text.AlignLeft
            text: wurzel.s?.trackArtist || wurzel.s?.identity || ""
            color: Optik.akzent
            groesse: Optik.klein + 1
        }
        Schrift {
            visible: wurzel.hoch && text !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.s?.trackAlbum ?? ""
            leise: true
            groesse: Optik.klein
        }
    }
    MedienKnoepfe {
        visible: Medien.da
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: wurzel.hoch ? 20 : 16
        gross: wurzel.hoch ? 46 : 50
    }
}
