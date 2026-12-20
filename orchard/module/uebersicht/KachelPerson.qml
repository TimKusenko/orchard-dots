import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Wer hier arbeitet und worauf. Das Bild kommt aus ~/.face, sonst steht da der Anfangsbuchstabe.
Item {
    id: wurzel

    readonly property string name: Quickshell.env("USER") || Quickshell.env("LOGNAME") || ""
    property string bild: ""
    property string arch: "Arch Linux"
    Component.onCompleted: System.gebraucht++
    Component.onDestruction: System.gebraucht--

    Process {
        running: true
        command: ["sh", "-c", ". /etc/os-release; echo \"$NAME\"; for b in ~/.face ~/.face.icon; do [ -r \"$b\" ] && echo \"$b\" && exit; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.trim().split("\n");
                wurzel.arch = z[0] || wurzel.arch;
                wurzel.bild = z[1] ? "file://" + z[1] : "";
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
            text: wurzel.name
            groesse: Optik.gross + 4
            font.weight: Font.DemiBold
        }
        Repeater {
            model: [["deployed_code", wurzel.arch + " · Hyprland"], ["schedule", Sprache.t("An seit ", "Up ") + System.dauer(System.laufzeit)]]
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
