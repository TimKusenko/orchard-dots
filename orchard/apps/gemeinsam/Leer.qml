import QtQuick
import qs.dienste
import qs.bausteine

// Leerer Zustand, in allen Programmen gleich: Symbol (48 px) auf runder Scheibe (88 px),
// Titel 17 px fett, ein Satz leise darunter (höchstens 360 px breit), ein Hauptknopf.
// Weitere Knöpfe als Kinder: sie stehen in einer Reihe neben dem Hauptknopf.
Column {
    id: wurzel

    property string symbol: ""
    property string titel: ""
    property string text: ""
    property string knopf: ""
    property string knopfSymbol: ""
    property bool warnt: false
    default property alias knoepfe: reihe.data
    signal gedrueckt

    width: Math.min(360, (parent?.width ?? 400) - 48)
    spacing: 8
    Rectangle {
        visible: wurzel.symbol !== "" // leer = kompakt, etwa in kleinen Fenstern
        anchors.horizontalCenter: parent.horizontalCenter
        width: 88
        height: 88
        radius: 44
        color: Qt.alpha(wurzel.warnt ? Optik.warnung : Optik.akzent, 0.14)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 48
            color: wurzel.warnt ? Optik.warnung : Optik.akzent
        }
    }
    Item {
        width: 1
        height: 6
        visible: wurzel.symbol !== ""
    }
    Schrift {
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        text: wurzel.titel
        groesse: Optik.gross + 4
        font.weight: Font.Bold
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Schrift {
        width: parent.width
        visible: text !== ""
        horizontalAlignment: Text.AlignHCenter
        text: wurzel.text
        leise: true
        lineHeight: 1.25
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Item {
        width: 1
        height: 8
        visible: wurzel.knopf !== "" || reihe.children.length > 0
    }
    Flow {
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitBreite, wurzel.width + 120)
        readonly property real implicitBreite: {
            let b = 0;
            for (const k of children)
                if (k.visible)
                    b += k.implicitWidth + spacing;
            return Math.max(0, b - spacing);
        }
        spacing: 8
        visible: wurzel.knopf !== "" || reihe.children.length > 0
        Knopf {
            visible: wurzel.knopf !== ""
            implicitHeight: 36
            aktiv: true
            symbol: wurzel.knopfSymbol
            text: wurzel.knopf
            onGedrueckt: wurzel.gedrueckt()
        }
        Row {
            id: reihe
            spacing: 8
        }
    }
}
