import QtQuick
import qs.dienste
import qs.bausteine

// Der Knopf rechts an jedem Programm: „Laden“, während der Installation ein Fortschrittsbalken mit Prozent,
// danach „Öffnen“ (oder „Installiert“, wenn es nichts zu öffnen gibt). AUR und Flatpak laufen im Terminal.
Item {
    id: wurzel

    property bool da: false
    property int prozent: -1 // ≥ 0: läuft gerade hier
    property bool wartet: false // ein Terminal läuft für dieses Paket
    property bool gesperrt: false // eine andere Installation läuft
    property bool oeffnenGeht: false
    property bool gross: false
    signal laden
    signal oeffnen

    readonly property bool laeuft: prozent >= 0
    readonly property string text: laeuft ? (prozent > 0 ? prozent + " %" : Sprache.t("Warte …", "Waiting …")) : wartet ? Sprache.t("Im Terminal …", "In terminal …") : da ? (oeffnenGeht ? Sprache.t("Öffnen", "Open") : Sprache.t("Installiert", "Installed")) : Sprache.t("Laden", "Get")
    readonly property bool klickbar: !laeuft && !wartet && (da ? oeffnenGeht : !gesperrt)

    implicitWidth: Math.max(gross ? 120 : 86, schrift.implicitWidth + 28)
    implicitHeight: gross ? 36 : 30
    opacity: !da && gesperrt && !laeuft ? 0.45 : 1
    Accessible.role: Accessible.Button
    Accessible.name: text

    Rectangle {
        id: grund
        anchors.fill: parent
        radius: height / 2
        color: wurzel.laeuft ? Optik.beruehrt : wurzel.da ? (maus.containsMouse && wurzel.klickbar ? Qt.tint(Optik.beruehrt, Qt.alpha(Optik.text, 0.06)) : Optik.beruehrt) : Qt.alpha(Optik.akzent, maus.containsMouse && wurzel.klickbar ? 0.28 : 0.18)
        clip: true
        // Fortschritt füllt die Pille von links
        Rectangle {
            visible: wurzel.laeuft
            height: parent.height
            width: parent.width * Math.max(0.06, wurzel.prozent / 100)
            radius: parent.radius
            color: Qt.alpha(Optik.akzent, 0.45)
            Behavior on width {
                enabled: Bewegung.an
                NumberAnimation {
                    duration: Bewegung.effekt * 2
                }
            }
        }
        Schrift {
            id: schrift
            anchors.centerIn: parent
            text: wurzel.text
            groesse: wurzel.gross ? Optik.gross : Optik.klein + 1
            font.weight: Font.Bold
            font.features: ({ tnum: 1 })
            color: wurzel.da || wurzel.laeuft || wurzel.wartet ? Optik.text : Optik.akzent
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: wurzel.klickbar ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: {
            if (!wurzel.klickbar)
                return;
            if (wurzel.da)
                wurzel.oeffnen();
            else
                wurzel.laden();
        }
    }
}
