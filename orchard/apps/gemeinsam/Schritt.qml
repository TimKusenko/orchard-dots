import QtQuick
import QtQuick.Effects
import qs.dienste
import qs.bausteine

// Ein Schritt eines geführten Ablaufs als Einrichtungskarte (in allen Programmen gleich):
// eine deckende, runde Karte (520 px, Radius 20, Schatten) in der Mitte. Oben Symbol, Frage und Satz,
// darunter das Nötige; unten mittig die Punkte, darunter „Zurück" links und der Hauptknopf rechts.
// Kurze Schritte stehen in der Mitte, lange lassen sich rollen.
Flickable {
    id: wurzel

    property string frage: ""
    property string text: ""
    property string symbol: ""
    property int nummer: 0 // ab 1; 0 = ohne Punkte
    property int von: 0
    property bool zurueck: false
    property string haupt: "" // Hauptknopf, leer = keiner
    property string hauptSymbol: ""
    property bool hauptGeht: true
    property string neben: "" // leiser zweiter Knopf
    property string fehler: ""
    property bool beschaeftigt: false
    property int breite: 520
    default property alias inhalt: mitte.data
    signal weiter
    signal zurueckGewaehlt
    signal nebenGewaehlt

    contentHeight: Math.max(height, karte.height + 48)
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // Neuer Schritt: leise von unten einblenden.
    onFrageChanged: if (Bewegung.an)
        rein.restart()
    ParallelAnimation {
        id: rein
        NumberAnimation {
            target: karte
            property: "opacity"
            from: 0
            to: 1
            duration: Bewegung.oeffnen * 0.6
        }
        NumberAnimation {
            target: karte
            property: "verschub"
            from: 14
            to: 0
            duration: Bewegung.oeffnen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    RectangularShadow {
        anchors.fill: karte
        visible: karte.opacity > 0
        opacity: karte.opacity
        radius: karte.radius
        offset.y: 8
        blur: 28
        spread: 0
        color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.38 : 0.14)
    }
    Rectangle {
        id: karte
        property real verschub: 0
        x: Math.round((wurzel.width - width) / 2)
        y: Math.max(24, Math.round((wurzel.height - height) / 2)) + verschub
        width: Math.min(Math.max(520, wurzel.breite), wurzel.width - 48)
        height: spalte.implicitHeight + 64
        radius: 20
        color: Rahmen.karte
        border.width: 1
        border.color: Optik.kartenLinie

        Column {
            id: spalte
            x: 32
            y: 32
            width: parent.width - 64
            spacing: 14

            Rectangle {
                visible: wurzel.symbol !== ""
                width: 56
                height: 56
                radius: 28
                color: Qt.alpha(Optik.akzent, 0.16)
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.symbol
                    groesse: 28
                    color: Optik.akzent
                }
            }
            Schrift {
                width: parent.width
                text: wurzel.frage
                groesse: Optik.gross + 7
                font.weight: Font.Bold
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: wurzel.text
                leise: true
                lineHeight: 1.25
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            Column {
                id: mitte
                width: parent.width
                spacing: 10
            }
            Rectangle {
                width: parent.width
                height: fehlerText.implicitHeight + 22
                visible: wurzel.fehler !== ""
                radius: 12
                color: Qt.alpha(Optik.warnung, 0.15)
                Symbol {
                    x: 12
                    y: 11
                    name: "error"
                    color: Optik.warnung
                }
                Schrift {
                    id: fehlerText
                    x: 42
                    y: 11
                    width: parent.width - 54
                    text: wurzel.fehler
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
            Item {
                width: 1
                height: 4
            }
            // Punkte unten mittig
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                visible: wurzel.von > 1
                Repeater {
                    model: wurzel.von
                    Rectangle {
                        required property int index
                        width: index + 1 === wurzel.nummer ? 18 : 7
                        height: 7
                        radius: 3.5
                        color: index + 1 <= wurzel.nummer ? Optik.akzent : Optik.beruehrt
                        Behavior on width {
                            NumberAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                    }
                }
            }
            // Zurück links, Hauptknopf rechts
            Item {
                width: parent.width
                height: 40
                visible: wurzel.zurueck || wurzel.haupt !== "" || wurzel.neben !== ""
                Knopf {
                    visible: wurzel.zurueck
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    implicitHeight: 40
                    flach: true
                    symbol: "arrow_back"
                    text: Sprache.t("Zurück", "Back")
                    enabled: !wurzel.beschaeftigt
                    onGedrueckt: wurzel.zurueckGewaehlt()
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Knopf {
                        visible: wurzel.neben !== ""
                        implicitHeight: 40
                        flach: true
                        text: wurzel.neben
                        onGedrueckt: wurzel.nebenGewaehlt()
                    }
                    Knopf {
                        visible: wurzel.haupt !== ""
                        implicitHeight: 40
                        aktiv: true
                        symbol: wurzel.beschaeftigt ? "hourglass_top" : wurzel.hauptSymbol
                        text: wurzel.haupt
                        enabled: wurzel.hauptGeht && !wurzel.beschaeftigt
                        onGedrueckt: wurzel.weiter()
                    }
                }
            }
        }
    }
}
