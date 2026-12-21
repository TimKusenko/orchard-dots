import QtQuick
import qs.dienste
import qs.bausteine

// Unten im Fenster: was läuft, die wichtigsten Knöpfe, Lautstärke. Klick öffnet „Läuft gerade".
Karte {
    id: wurzel

    readonly property var t: Bibliothek.titel
    readonly property bool schmal: width < 720
    height: 74
    radius: Optik.kartenRundung + 4
    Component.onCompleted: Bibliothek.gebraucht++
    Component.onDestruction: Bibliothek.gebraucht--

    // Fortschritt als feine Linie am oberen Rand
    Rectangle {
        x: wurzel.radius
        y: 0
        height: 2
        radius: 1
        width: (parent.width - 2 * wurzel.radius) * (Bibliothek.laenge > 0 ? Math.min(1, Bibliothek.ort / Bibliothek.laenge) : 0)
        color: Optik.akzent
        visible: Bibliothek.laenge > 0
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Ansicht.laeuftOffen = !Ansicht.laeuftOffen
    }
    Cover {
        id: bild
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 52
        height: 52
        radius: 12
        cover: wurzel.t?.cover ?? ""
        symbol: wurzel.t?.quelle === "radio" ? "radio" : "music_note"
    }
    Column {
        anchors.left: bild.right
        anchors.leftMargin: 12
        anchors.right: knoepfe.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.t?.titel ?? Sprache.t("Nichts läuft", "Nothing playing")
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            text: wurzel.t ? (wurzel.t.kuenstler ?? "") + (Bibliothek.stand.puffert ? Sprache.t(" · lädt …", " · buffering …") : "") : Sprache.t("Wähle ein Album oder einen Titel.", "Pick an album or a song.")
            leise: true
            groesse: Optik.klein
        }
    }
    Steuerknoepfe {
        id: knoepfe
        anchors.centerIn: wurzel.schmal ? undefined : parent
        anchors.right: wurzel.schmal ? rechts.left : undefined
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        gross: 42
        alles: !wurzel.schmal
    }
    Row {
        id: rechts
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
        Schrift {
            visible: !wurzel.schmal && Bibliothek.laenge > 0
            anchors.verticalCenter: parent.verticalCenter
            text: Bibliothek.zeit(Bibliothek.ort) + " / " + Bibliothek.zeit(Bibliothek.laenge)
            leise: true
            groesse: Optik.klein
            font.features: ({ tnum: 1 })
        }
        Regler {
            visible: wurzel.width > 900
            anchors.verticalCenter: parent.verticalCenter
            width: 120
            height: 26
            symbol: wert < 0.01 ? "volume_off" : "volume_up"
            name: Sprache.t("Lautstärke", "Volume")
            wert: (Bibliothek.stand.lautstaerke ?? 80) / 100
            onBewegt: v => Bibliothek.tue("lautstaerke", { w: Math.round(v * 100) })
        }
        Knopf {
            width: 36
            height: 36
            flach: true
            aktiv: Ansicht.laeuftOffen && Ansicht.laeuftReiter === "schlange"
            symbol: "queue_music"
            Accessible.name: Sprache.t("Läuft gerade und Warteschlange", "Now playing and queue")
            onGedrueckt: {
                const zu = Ansicht.laeuftOffen && Ansicht.laeuftReiter === "schlange";
                Ansicht.laeuftReiter = "schlange";
                Ansicht.laeuftOffen = !zu;
            }
        }
    }
}
