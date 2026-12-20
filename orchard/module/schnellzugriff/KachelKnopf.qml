import QtQuick
import qs.dienste
import qs.bausteine

// Klein: runder Knopf mit Wort darunter. Breit: Pille mit Name und Zustand.
// Gibt es eine Unterseite, schaltet bei der breiten Kachel der Kreis und der Rest öffnet die Seite.
Item {
    id: wurzel

    required property var k
    property bool klein: true
    property bool beschriftet: true
    readonly property bool an: k.an ? k.an() : false
    readonly property string zeichen: k.zeichen ? k.zeichen() : k.symbol
    readonly property string seite: k.seite ?? ""
    readonly property bool zweiteilig: !klein && seite !== "" && k.tue !== undefined
    signal seiteGewuenscht(string name)

    function druecke() {
        Klang.spiele(k.an && k.tue ? (an ? "aus" : "an") : "klick");
        if (k.tue)
            k.tue();
        else if (seite !== "")
            seiteGewuenscht(seite);
    }
    function oeffne() {
        if (k.rechts)
            k.rechts();
        else if (seite !== "")
            seiteGewuenscht(seite);
        else
            druecke();
    }

    activeFocusOnTab: true
    Accessible.role: k.an ? Accessible.CheckBox : Accessible.Button
    Accessible.name: Katalog.name(k)
    Accessible.checked: an
    Accessible.onPressAction: druecke()
    Keys.onSpacePressed: druecke()
    Keys.onReturnPressed: zweiteilig ? oeffne() : druecke()
    Keys.onMenuPressed: oeffne()

    scale: flaecheMaus.pressed && !kreisMaus.containsMouse ? 0.96 : 1
    Behavior on scale {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    Karte {
        anchors.fill: parent
        visible: !wurzel.klein
        radius: Math.min(height / 2, Optik.rundung)
        beruehrt: flaecheMaus.containsMouse
        border.width: wurzel.activeFocus ? 2 : Optik.glas ? 1 : 0
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.kartenLinie
    }
    MouseArea {
        id: flaecheMaus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressAndHold: wurzel.oeffne()
        onClicked: e => e.button === Qt.RightButton || wurzel.zweiteilig ? wurzel.oeffne() : wurzel.druecke()
    }

    Rectangle {
        id: kreis
        readonly property real rand: 12
        width: wurzel.klein ? Math.min(wurzel.width, wurzel.height - (wurzel.beschriftet ? 21 : 0)) : Math.min(46, wurzel.height - 2 * rand)
        height: width
        x: wurzel.klein ? (wurzel.width - width) / 2 : rand
        y: wurzel.klein ? (wurzel.beschriftet ? 0 : (wurzel.height - height) / 2) : (wurzel.height - height) / 2
        radius: Math.min(width / 2, Optik.rundung * 2)
        color: wurzel.an ? Optik.akzent : (wurzel.klein ? flaecheMaus.containsMouse : kreisMaus.containsMouse) || !wurzel.klein ? Optik.beruehrt : Optik.erhoben
        border.width: wurzel.klein && wurzel.activeFocus ? 2 : wurzel.klein && Optik.glas ? 1 : 0
        border.color: wurzel.activeFocus ? Optik.text : Optik.kartenLinie
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Symbol {
            anchors.centerIn: parent
            name: wurzel.zeichen
            groesse: wurzel.klein ? 23 : 21
            voll: wurzel.an
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
        // Aufhellen beim Überfahren, auch wenn die Kachel an ist.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "#ffffff"
            opacity: wurzel.an && (kreisMaus.containsMouse || wurzel.klein && flaecheMaus.containsMouse) ? 0.16 : 0
        }
        MouseArea {
            id: kreisMaus
            anchors.fill: parent
            enabled: wurzel.zweiteilig
            visible: enabled
            hoverEnabled: true
            onClicked: wurzel.druecke()
        }
    }
    Schrift {
        visible: wurzel.klein && wurzel.beschriftet
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(implicitWidth, parent.width + 8)
        text: Katalog.kurz(wurzel.k)
        groesse: Optik.klein
        leise: !wurzel.an
    }
    Column {
        visible: !wurzel.klein
        anchors {
            left: kreis.right
            right: parent.right
            leftMargin: 10
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 1
        Schrift {
            width: parent.width
            text: Katalog.name(wurzel.k)
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: !Katalog.da(wurzel.k) ? wurzel.k.grund() : wurzel.k.zeile ? wurzel.k.zeile() : wurzel.k.an ? (wurzel.an ? Sprache.t("An", "On") : Sprache.t("Aus", "Off")) : ""
            leise: true
            groesse: Optik.klein
        }
    }
}
