import QtQuick
import qs.dienste
import qs.bausteine

// Eine Glaskachel mit rundem Symbol. Klein (Quadrat): Kreis oben, darunter der volle Name.
// Breit: Kreis links, Name und Zustand daneben. Gibt es eine Unterseite, schaltet bei der breiten
// Kachel der Kreis und der Rest öffnet die Seite; Rechtsklick oder lange drücken öffnet sie immer.
Item {
    id: wurzel

    required property var k
    property bool klein: true
    property bool beschriftet: true
    readonly property bool an: k.an ? k.an() : false
    readonly property string zeichen: k.zeichen ? k.zeichen() : k.symbol
    readonly property string seite: k.seite ?? ""
    readonly property bool zweiteilig: !klein && seite !== "" && k.tue !== undefined
    readonly property string zustand: !Katalog.da(k) ? k.grund() : k.zeile ? k.zeile() : k.an ? (an ? Sprache.t("An", "On") : Sprache.t("Aus", "Off")) : ""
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

    activeFocusOnTab: enabled
    Accessible.role: k.an ? Accessible.CheckBox : Accessible.Button
    Accessible.name: Katalog.name(k)
    Accessible.description: zustand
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

    KachelGrund {
        id: grund
        anchors.fill: parent
        beruehrt: flaecheMaus.containsMouse && !kreisMaus.containsMouse
        fokus: wurzel.activeFocus
    }
    MouseArea {
        id: flaecheMaus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressAndHold: wurzel.oeffne()
        onClicked: e => e.button === Qt.RightButton || wurzel.zweiteilig ? wurzel.oeffne() : wurzel.druecke()
    }

    // Klein: Kreis und Name als Gruppe mittig im Quadrat.
    Column {
        id: gruppe
        visible: wurzel.klein
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 5
        Item {
            id: kleinPlatz
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(40, wurzel.width * (wurzel.beschriftet ? 0.48 : 0.7))
            height: width
        }
        Schrift {
            visible: wurzel.beschriftet
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            // Nur an Wortgrenzen umbrechen; ein zu langes Wort wird etwas kleiner statt zerschnitten.
            wrapMode: Text.WordWrap
            fontSizeMode: Text.HorizontalFit
            minimumPixelSize: Math.max(10, Optik.klein - 1)
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 0.92
            text: Katalog.name(wurzel.k)
            groesse: Optik.klein
            font.weight: wurzel.an ? Font.DemiBold : Font.Medium
        }
    }

    Rectangle {
        id: kreis
        readonly property real rand: 12
        width: wurzel.klein ? kleinPlatz.width : Math.min(40, wurzel.height - 2 * rand)
        height: width
        x: wurzel.klein ? gruppe.x + kleinPlatz.x : rand
        y: wurzel.klein ? gruppe.y + kleinPlatz.y : (wurzel.height - height) / 2
        radius: width / 2
        // Ohne Kasten trägt der Kreis allein: etwas kräftiger, damit das Symbol auf wenig Hintergrund klar steht.
        color: wurzel.an ? Optik.akzent : kreisMaus.containsMouse || !grund.kasten && flaecheMaus.containsMouse ? Optik.beruehrt : grund.kasten ? Optik.erhoben : Optik.dunkel ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(1, 1, 1, 0.72)
        border.width: wurzel.an ? 0 : 1
        border.color: Optik.kartenLinie
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Symbol {
            anchors.centerIn: parent
            name: wurzel.zeichen
            groesse: Math.round(parent.width * 0.52)
            voll: wurzel.an
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
        // Aufhellen beim Überfahren, auch wenn die Kachel an ist.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: Optik.glanz
            opacity: wurzel.an && (kreisMaus.containsMouse || wurzel.klein && flaecheMaus.containsMouse) ? 0.5 : 0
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

    Column {
        visible: !wurzel.klein
        anchors {
            left: kreis.right
            right: parent.right
            leftMargin: 10
            rightMargin: 10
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
            text: wurzel.zustand
            leise: true
            groesse: Optik.klein
        }
    }
}
