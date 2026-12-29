import QtQuick
import qs.dienste
import qs.bausteine

// Ein Titel in einer Liste. Doppelklick oder Enter spielt, rechts das Menü.
Item {
    id: wurzel

    property var titel: null
    property int nummer: 0 // > 0: Nummer statt Cover (im Album)
    property bool albumZeigen: true
    property bool gerade: false
    readonly property bool laeuftHier: titel !== null && Bibliothek.titel?.id === titel.id
    readonly property bool spielbar: titel?.spielbar ?? true
    readonly property bool fehlt: titel?.offline === "fehlt" // nicht gefunden: wird beim Laden übersprungen
    signal spielen
    signal menue(real x, real y)

    height: 54
    activeFocusOnTab: true
    Accessible.role: Accessible.ListItem
    Accessible.name: (titel?.titel ?? "") + ", " + (titel?.kuenstler ?? "")
    Keys.onReturnPressed: spielen()
    Keys.onMenuPressed: menue(width - 40, height / 2)

    Rectangle {
        anchors.fill: parent
        radius: Math.min(14, Optik.kartenRundung)
        color: maus.containsMouse || wurzel.activeFocus ? Optik.beruehrt : wurzel.laeuftHier ? Qt.alpha(Optik.akzent, 0.14) : "transparent"
    }
    Item {
        id: links
        x: 8
        width: 40
        height: parent.height
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.nummer > 0 && !wurzel.laeuftHier && !maus.containsMouse
            text: wurzel.nummer
            leise: true
            font.features: ({ tnum: 1 })
        }
        Cover {
            visible: wurzel.nummer === 0
            anchors.centerIn: parent
            width: 40
            height: 40
            radius: 9
            // 40 px Vorschau: klein dekodiert (≈ 37 KB statt 360 KB je Album) – lange Titellisten sparen viel Speicher.
            mass: 96
            cover: wurzel.titel?.cover ?? ""
            symbol: "music_note"
            opacity: maus.containsMouse || wurzel.laeuftHier ? 0.35 : 1
        }
        Symbol {
            anchors.centerIn: parent
            visible: wurzel.laeuftHier || maus.containsMouse
            name: wurzel.laeuftHier && !maus.containsMouse ? "graphic_eq" : "play_arrow"
            voll: true
            groesse: 22
            color: wurzel.laeuftHier ? Optik.akzent : Optik.text
        }
    }
    Column {
        anchors.left: links.right
        anchors.leftMargin: 12
        anchors.right: wurzel.albumZeigen && wurzel.width > 620 ? album.left : rechts.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.titel?.titel ?? ""
            color: wurzel.laeuftHier ? Optik.akzent : Optik.text
            font.weight: Font.Medium
        }
        Schrift {
            width: parent.width
            text: (wurzel.fehlt ? Sprache.t("Nicht verfügbar", "Not available") + " · " : "") + (wurzel.titel?.kuenstler ?? "")
            color: wurzel.fehlt ? Optik.warnung : Optik.leise
            stufe: "klein"
        }
    }
    Schrift {
        id: album
        visible: wurzel.albumZeigen && wurzel.width > 620
        anchors.right: rechts.left
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(260, wurzel.width * 0.3)
        text: wurzel.titel?.album ?? ""
        leise: true
    }
    Row {
        id: rechts
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        // Feste Breiten: Nichts erscheint oder verschwindet, sonst springen die Spalten beim Überfahren.
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            opacity: (wurzel.titel?.offline ?? "") !== "" ? 1 : 0
            readonly property bool weg: wurzel.titel?.offline === "fehler" || wurzel.fehlt
            name: wurzel.titel?.offline === "da" ? "download_done" : wurzel.fehlt ? "block" : weg ? "error" : "downloading"
            groesse: 17
            color: wurzel.titel?.offline === "da" ? Optik.akzent : weg ? Optik.warnung : Optik.leise
            Accessible.ignored: false
            Accessible.name: wurzel.titel?.offline === "da" ? Sprache.t("Heruntergeladen", "Downloaded") : weg ? Sprache.t("Nicht verfügbar: ", "Not available: ") + Sprache.t(wurzel.titel?.grund?.de ?? "", wurzel.titel?.grund?.en ?? "") : Sprache.t("Wird geladen", "Downloading")
        }
        Herz {
            anchors.verticalCenter: parent.verticalCenter
            opacity: an || maus.containsMouse || activeFocus ? 1 : 0
            ziel: wurzel.titel?.id ?? ""
            an: (wurzel.titel?.favorit ?? 0) === 1
            groesse: 17
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: 46
            horizontalAlignment: Text.AlignRight
            text: Bibliothek.zeit(wurzel.titel?.dauer ?? 0)
            leise: true
            font.features: ({ tnum: 1 })
        }
        Knopf {
            width: 32
            height: 32
            flach: true
            symbol: "more_horiz"
            opacity: maus.containsMouse || beruehrt || wurzel.activeFocus ? 1 : 0
            Accessible.name: Sprache.t("Mehr", "More")
            onGedrueckt: wurzel.menue(x, y + height)
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        z: -1
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton)
                wurzel.menue(e.x, e.y);
            else if (e.x < links.x + links.width + 4)
                wurzel.spielen();
            else
                wurzel.forceActiveFocus();
        }
        onDoubleClicked: e => {
            if (e.button === Qt.LeftButton)
                wurzel.spielen();
        }
    }
    opacity: spielbar ? 1 : 0.4
}
