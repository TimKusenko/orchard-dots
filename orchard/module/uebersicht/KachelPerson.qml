import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Begrüßung mit Bild (aus ~/.face, sonst der Anfangsbuchstabe) und wie lange der Rechner schon läuft.
// Der Name kommt aus dem Benutzerkonto (voller Name, sonst der Anmeldename).
Item {
    id: wurzel

    readonly property string kurz: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
    property string voll: ""
    readonly property string name: {
        const n = (voll || kurz).split(" ")[0];
        return n.slice(0, 1).toUpperCase() + n.slice(1);
    }
    property string bild: ""
    SystemClock {
        id: uhr
        precision: SystemClock.Hours
    }
    readonly property string gruss: {
        const h = uhr.hours;
        return h < 5 ? Sprache.t("Gute Nacht", "Good night") : h < 11 ? Sprache.t("Guten Morgen", "Good morning") : h < 18 ? Sprache.t("Guten Tag", "Good afternoon") : Sprache.t("Guten Abend", "Good evening");
    }
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    Process {
        running: true
        command: ["sh", "-c", "getent passwd \"$(id -un)\" | cut -d: -f5 | cut -d, -f1; for b in ~/.face ~/.face.icon; do [ -r \"$b\" ] && echo \"$b\" && exit; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.split("\n");
                wurzel.voll = (z[0] || "").trim();
                wurzel.bild = z[1] ? "file://" + z[1].trim() : "";
            }
        }
    }
    ClippingRectangle {
        id: kopf
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        width: 72
        height: 72
        radius: 36
        color: Qt.alpha(Optik.akzent, 0.28)
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.bild === ""
            text: wurzel.name.slice(0, 1).toUpperCase()
            groesse: 32
            font.weight: Font.DemiBold
            color: Optik.akzent
        }
        Image {
            anchors.fill: parent
            source: wurzel.bild
            sourceSize: Qt.size(144, 144)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
    Column {
        anchors {
            left: kopf.right
            right: parent.right
            leftMargin: 16
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 5
        Schrift {
            width: parent.width
            text: wurzel.gruss + (wurzel.name !== "" ? ", " + wurzel.name : "")
            elide: Text.ElideRight
            groesse: Optik.gross + 4
            font.weight: Font.DemiBold
        }
        Repeater {
            model: [["schedule", Sprache.t("Eingeschaltet: ", "On for ") + System.dauer(System.laufzeit)]]
            Row {
                required property var modelData
                width: parent.width
                spacing: 7
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: modelData[0]
                    groesse: 15
                    color: Optik.akzent
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 22
                    text: modelData[1]
                    leise: true
                    groesse: Optik.klein + 1
                }
            }
        }
    }
}
