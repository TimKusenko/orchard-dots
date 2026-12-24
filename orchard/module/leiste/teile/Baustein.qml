import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Grundlage aller Bausteine der Leiste: Symbol und/oder Text auf eigenem Knopfgrund, oder eigener Inhalt.
// wunsch/mindest: so breit wäre er gern und so schmal darf er werden; ziel: so breit ist er gerade gedacht.
Item {
    id: wurzel

    property var leiste
    property string kennung
    property real ziel: 0
    readonly property var teil: Teile.teil(kennung)

    property string symbol: ""
    property bool symbolVoll: gefuellt
    property color symbolFarbe: vorn
    property string text: ""
    property int textLaenge: 120 // längster Text in px
    property bool gefuellt: false // an oder verbunden: volles Symbol
    property bool hervor: false // eingeschaltet (Nicht stören, Laden …): Akzentfläche, wenn die Leiste farbig ist
    property bool warnt: false
    property color fuellung: wurzel.leiste.akzent
    property color aufFuellung: wurzel.leiste.aufAkzent
    property bool da: true
    property bool mitGrund: true // zeigt einen eigenen Knopfgrund
    property bool klickbar: true
    property bool offen: teil?.flaeche !== undefined && Flaechen.offen === teil.flaeche
    property string name: Sprache.t(teil?.de ?? "", teil?.en ?? "")
    property string info: "" // welche kleine Info aufklappt: info/Info<…>.qml
    default property alias inhalt: eigen.data
    signal gedrueckt
    signal rechts
    signal mittig
    signal gedreht(int n)

    // Ruhe ist der Normalfall: Verbunden oder laut ist kein Grund für Farbe, nur Eingeschaltetes und Warnungen.
    readonly property bool bemalt: warnt || hervor && leiste.farbig
    readonly property color vorn: warnt ? (wurzel.leiste.dunkel ? "#101114" : "#ffffff") : bemalt ? aufFuellung : wurzel.leiste.text
    readonly property real hoehe: leiste.hoehe - 2 * leiste.rand // für den Inhalt
    readonly property real grundHoehe: leiste.knopfHoehe
    readonly property real luft: (grundHoehe - hoehe) / 2
    readonly property int symbolGroesse: Math.round(Math.max(13, Math.min(24, 10 + leiste.hoehe * 0.19)))
    readonly property real textBreite: text === "" ? 0 : Math.min(textLaenge, mass.breite)
    property real wunsch: text === "" ? grundHoehe : symbol === "" ? textBreite + 2 * polster : textBreite + symbolGroesse + 6 + 2 * polster - 2
    property real mindest: symbol === "" ? wunsch : grundHoehe
    readonly property real polster: Math.round(grundHoehe * 0.34)
    readonly property bool knapp: ziel < wunsch - 1

    activeFocusOnTab: klickbar
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: wurzel.gedrueckt()
    Keys.onReturnPressed: wurzel.gedrueckt()
    Keys.onSpacePressed: wurzel.gedrueckt()

    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: wurzel.grundHoehe
        radius: Math.min(height / 2, Optik.rundung * 0.7)
        color: wurzel.warnt ? Optik.warnung : wurzel.bemalt ? wurzel.fuellung : wurzel.offen || zeiger.hovered && wurzel.klickbar ? wurzel.leiste.beruehrt : wurzel.mitGrund && wurzel.leiste.farbig && wurzel.leiste.form !== "pillen" ? wurzel.leiste.knopf : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "#ffffff"
            opacity: wurzel.bemalt && zeiger.hovered ? 0.14 : 0
        }
    }
    Symbol {
        id: bild
        visible: wurzel.symbol !== ""
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.symbolGroesse
        x: wurzel.text === "" || wurzel.knapp ? (parent.width - width) / 2 : wurzel.polster - 2
        name: wurzel.symbol
        groesse: wurzel.symbolGroesse
        voll: wurzel.symbolVoll
        color: wurzel.symbolFarbe
    }
    Mass {
        id: mass
        von: schrift
    }
    Schrift {
        id: schrift
        visible: wurzel.text !== "" && (wurzel.symbol === "" || !wurzel.knapp)
        anchors.verticalCenter: parent.verticalCenter
        x: wurzel.symbol === "" ? wurzel.polster : bild.x + bild.width + 6
        width: wurzel.textBreite
        text: wurzel.text
        color: wurzel.vorn
        groesse: Optik.klein + (wurzel.leiste.hoehe >= 46 ? 2 : 1)
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
    // Reicht bis an den Bildschirmrand, damit man den Knopf dort nicht verfehlt.
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: wurzel.leiste.unten ? 0 : -wurzel.leiste.abstand
        anchors.bottomMargin: wurzel.leiste.unten ? -wurzel.leiste.abstand : 0
        enabled: wurzel.klickbar
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        property real rest: 0
        onClicked: e => {
            Klang.spiele("klick");
            if (e.button === Qt.RightButton)
                wurzel.rechts();
            else if (e.button === Qt.MiddleButton)
                wurzel.mittig();
            else
                wurzel.gedrueckt();
        }
        onWheel: e => {
            rest += e.angleDelta.y;
            const n = Math.trunc(rest / 120);
            rest -= n * 120;
            if (n !== 0)
                wurzel.gedreht(n);
        }
    }
    Item {
        id: eigen
        anchors.fill: parent
    }
    Rectangle {
        anchors.centerIn: parent
        width: parent.width
        height: wurzel.grundHoehe
        radius: Math.min(height / 2, Optik.rundung * 0.7)
        visible: wurzel.activeFocus
        color: "transparent"
        border.width: 2
        border.color: wurzel.leiste.akzent
    }
    HoverHandler {
        id: zeiger
        onHoveredChanged: hovered ? wurzel.leiste.info.rein(wurzel) : wurzel.leiste.info.raus(wurzel)
    }
}
