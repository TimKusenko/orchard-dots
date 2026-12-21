import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.uebersicht
import qs.module.musik

// Musik: das Cover als kleine drehende Platte. In einer hohen Karte alles untereinander.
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
        width: wurzel.hoch ? Math.min(148, wurzel.width - 44) : 112
        height: width
        x: wurzel.hoch ? (wurzel.width - width) / 2 : 14
        y: wurzel.hoch ? (Medien.da ? 20 : (wurzel.height - width - 34) / 2) : 14
    }
    Schrift {
        visible: !Medien.da
        x: wurzel.hoch ? 12 : huelle.x + huelle.width + 12
        width: wurzel.width - x - 12
        y: wurzel.hoch ? huelle.y + huelle.height + 16 : huelle.y
        height: wurzel.hoch ? implicitHeight : huelle.height
        horizontalAlignment: wurzel.hoch ? Text.AlignHCenter : Text.AlignLeft
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Es läuft keine Musik", "Nothing is playing")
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
