import QtQuick
import qs.dienste
import qs.bausteine

// Leerer Zustand, in allen Programmen gleich: Symbol (44 px) auf einer runden Scheibe (96 px) mit sanftem
// Verlauf und feiner Kante, Titel in der Stufe „Überschrift“, ein Satz leise darunter (höchstens 380 px breit),
// ein Hauptknopf. Weitere Knöpfe als Kinder: sie stehen in einer Reihe neben dem Hauptknopf.
// Beim Erscheinen blendet er einmal kurz ein und rückt ein Stück nach oben (abschaltbar über Bewegung).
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

    readonly property color _ton: warnt ? Optik.warnung : Optik.akzent
    width: Math.min(380, (parent?.width ?? 400) - 48)
    spacing: 8
    transform: Translate {
        id: rutsch
    }
    function _einblenden() {
        if (visible && Bewegung.flaechen)
            erscheinen.restart();
    }
    onVisibleChanged: _einblenden()
    Component.onCompleted: _einblenden()
    ParallelAnimation {
        id: erscheinen
        NumberAnimation {
            target: wurzel
            property: "opacity"
            from: 0
            to: 1
            duration: Bewegung.effekt * 1.4
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: rutsch
            property: "y"
            from: 10
            to: 0
            duration: Bewegung.effekt * 1.8
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }
    Rectangle {
        visible: wurzel.symbol !== "" // leer = kompakt, etwa in kleinen Fenstern
        anchors.horizontalCenter: parent.horizontalCenter
        width: 96
        height: 96
        radius: 48
        border.width: 1
        border.color: Qt.alpha(wurzel._ton, Optik.dunkel ? 0.22 : 0.2)
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.alpha(wurzel._ton, Optik.dunkel ? 0.2 : 0.14)
            }
            GradientStop {
                position: 1
                color: Qt.alpha(wurzel._ton, Optik.dunkel ? 0.07 : 0.05)
            }
        }
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 44
            color: wurzel._ton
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
        stufe: "ueberschrift"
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
        lineHeight: 1.3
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
