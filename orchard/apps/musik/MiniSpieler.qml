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

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Ansicht.laeuftOffen = !Ansicht.laeuftOffen
    }
    // Fortschritt: 4 px am unteren Rand, mit 16 px Greiffläche zum Springen.
    Item {
        id: spur
        readonly property bool springbar: wurzel.t !== null && wurzel.t.quelle !== "radio"
        visible: Bibliothek.laenge > 0
        x: wurzel.radius
        width: parent.width - 2 * wurzel.radius
        height: 16
        anchors.bottom: parent.bottom
        z: 2
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: greifen.containsMouse ? 6 : 4
            radius: height / 2
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.1)
            Rectangle {
                height: parent.height
                radius: parent.radius
                width: parent.width * (Bibliothek.laenge > 0 ? Math.min(1, Bibliothek.ort / Bibliothek.laenge) : 0)
                color: Optik.akzent
            }
        }
        MouseArea {
            id: greifen
            anchors.fill: parent
            enabled: spur.springbar
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: e => Bibliothek.tue("springe", { s: Math.max(0, Math.min(1, e.x / width)) * Bibliothek.laenge })
        }
        Accessible.role: Accessible.ProgressBar
        Accessible.name: Sprache.t("Fortschritt", "Progress")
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
