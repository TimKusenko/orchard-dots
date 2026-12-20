import QtQuick
import qs.dienste
import qs.bausteine
import "Treffer.js" as Treffer

// Ein Treffer in der Liste, davor bei Bedarf die Überschrift seiner Gruppe. Der beste ist groß.
Item {
    id: wurzel

    property var e: ({})
    property string frage: ""
    property bool kopf: false
    property bool gewaehlt: false
    property int nummer: 0 // 1–9, solange Strg gedrückt ist
    property int symbolGroesse: 34
    readonly property bool gross: e.gross === true
    readonly property int kopfHoehe: kopf ? 30 : 0
    readonly property int zeilenHoehe: gross ? symbolGroesse + 46 : symbolGroesse + 14
    signal ueberfahren(point ort)
    signal geklickt(bool zweite)

    implicitHeight: kopfHoehe + zeilenHoehe
    Accessible.role: Accessible.ListItem
    Accessible.name: e.titel ?? ""

    Schrift {
        visible: wurzel.kopf
        x: 12
        y: 10
        width: parent.width - 24
        height: 16
        text: wurzel.e.gruppe ?? ""
        groesse: Optik.klein
        font.weight: Font.DemiBold
        leise: true
    }
    Zeichen {
        id: bild
        e: wurzel.e
        x: wurzel.gross ? 14 : 10
        y: wurzel.kopfHoehe + Math.round((wurzel.zeilenHoehe - height) / 2)
        groesse: wurzel.gross ? wurzel.symbolGroesse + 18 : wurzel.symbolGroesse
    }
    Column {
        anchors {
            left: bild.right
            leftMargin: wurzel.gross ? 16 : 12
            right: rechts.left
            rightMargin: 10
        }
        y: wurzel.kopfHoehe + Math.round((wurzel.zeilenHoehe - height) / 2)
        spacing: wurzel.gross ? 3 : 1
        Schrift {
            width: parent.width
            textFormat: Text.StyledText
            text: ["rechnen", "assistent", "web", "befehl"].indexOf(wurzel.e.art) >= 0 ? Treffer.sauber(wurzel.e.titel ?? "") : Treffer.fett(wurzel.e.titel ?? "", wurzel.frage)
            maximumLineCount: 1
            groesse: wurzel.gross ? Optik.gross + (wurzel.e.art === "rechnen" ? 13 : 7) : Optik.gross + 1
            font.weight: !wurzel.gross ? Font.Normal : wurzel.e.art === "rechnen" ? Font.DemiBold : Font.Medium // Treffendes hebt sich fett ab
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: wurzel.e.zeile ?? ""
            leise: !wurzel.e.dringend
            color: wurzel.e.dringend ? Optik.warnung : Optik.leise
            groesse: wurzel.gross ? Optik.gross : Optik.klein
            elide: wurzel.e.art === "datei" ? Text.ElideMiddle : Text.ElideRight
        }
    }
    Row {
        id: rechts
        anchors {
            right: parent.right
            rightMargin: 12
        }
        y: wurzel.kopfHoehe + Math.round((wurzel.zeilenHoehe - height) / 2)
        spacing: 8
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            visible: text !== ""
            text: wurzel.e.rechts ?? ""
            leise: true
            groesse: Optik.klein + 1
        }
        Rectangle {
            visible: wurzel.nummer > 0
            width: 20
            height: 20
            radius: 10
            color: Optik.akzent
            Schrift {
                anchors.centerIn: parent
                text: wurzel.nummer
                color: Optik.aufAkzent
                groesse: Optik.klein
                font.weight: Font.Bold
            }
        }
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            visible: wurzel.gewaehlt && wurzel.nummer === 0
            name: "keyboard_return"
            groesse: 16
            color: Optik.leise
        }
    }
    MouseArea {
        y: wurzel.kopfHoehe
        width: parent.width
        height: wurzel.zeilenHoehe
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        onPositionChanged: m => wurzel.ueberfahren(mapToItem(null, m.x, m.y))
        onClicked: m => wurzel.geklickt(m.button === Qt.MiddleButton || m.modifiers & Qt.ControlModifier)
    }
}
