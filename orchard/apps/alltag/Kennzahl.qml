import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eine Zahl auf einen Blick: Symbol, Titel, großer Wert, kleiner Text, darunter wie weit das Ziel erreicht ist
// (anteil < 0: ohne Balken).
Karte {
    id: wurzel

    property string symbol: ""
    property color ton: Optik.akzent
    property string titel: ""
    property string wert: ""
    property string text: ""
    property real anteil: -1
    Layout.fillWidth: true
    Layout.fillHeight: true
    implicitHeight: spalte.implicitHeight + 30
    implicitWidth: 200
    Accessible.role: Accessible.StaticText
    Accessible.name: titel + ": " + wert + ", " + text

    ColumnLayout {
        id: spalte
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 6
        RowLayout {
            spacing: 8
            Symbol {
                name: wurzel.symbol
                groesse: 18
                color: wurzel.ton
                voll: wurzel.anteil >= 1
            }
            Schrift {
                Layout.fillWidth: true
                text: wurzel.titel
                leise: true
                groesse: Optik.klein + 1
                elide: Text.ElideRight
            }
            Symbol {
                visible: wurzel.anteil >= 1
                name: "check_circle"
                groesse: 18
                voll: true
                color: Optik.gut
                Accessible.name: Sprache.t("Ziel erreicht", "Goal reached")
            }
        }
        Schrift {
            text: wurzel.wert
            groesse: Optik.gross + 6
            font.weight: Font.DemiBold
        }
        Rectangle {
            visible: wurzel.anteil >= 0
            Layout.fillWidth: true
            height: 6
            radius: 3
            color: Qt.alpha(wurzel.ton, 0.16)
            Rectangle {
                width: parent.width * Math.min(1, Math.max(0, wurzel.anteil))
                height: parent.height
                radius: 3
                color: wurzel.ton
                Behavior on width {
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.text
            leise: true
            groesse: Optik.klein
            elide: Text.ElideRight
        }
    }
}
