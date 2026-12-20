import QtQuick
import qs.dienste
import qs.bausteine

// Dicker Regler, senkrecht oder waagrecht. Ziehen, Mausrad, Pfeiltasten; das Symbol schaltet stumm,
// der Knopf am anderen Ende öffnet die Unterseite.
Item {
    id: wurzel

    required property var k
    property bool senkrecht: true
    readonly property real wert: Math.max(0, Math.min(1, k.wert()))
    readonly property bool an: k.an()
    property real _hand: 0
    property real _rest: 0
    readonly property real gezeigt: maus.zieht ? _hand : wert
    readonly property real dick: senkrecht ? width : height
    readonly property real lang: senkrecht ? height : width
    readonly property real griff: Math.min(dick, 64) // Platz für das Symbol, zugleich die kleinste Füllung
    signal seiteGewuenscht(string name)

    function setze(v) {
        _hand = Math.max(0, Math.min(1, v));
        k.setze(_hand);
    }
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: Katalog.name(k)
    Keys.onUpPressed: setze(wert + 0.05)
    Keys.onDownPressed: setze(wert - 0.05)
    Keys.onLeftPressed: setze(wert - 0.05)
    Keys.onRightPressed: setze(wert + 0.05)
    Keys.onSpacePressed: k.tue && k.tue()
    Keys.onReturnPressed: seiteGewuenscht(k.seite)

    Karte {
        id: bahn
        anchors.fill: parent
        radius: Math.min(wurzel.dick / 2, Optik.rundung * 1.2)
        beruehrt: maus.containsMouse
        border.width: wurzel.activeFocus ? 2 : Optik.glas ? 1 : 0
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.kartenLinie

        Rectangle {
            id: fuellung
            property real mass: wurzel.griff + (wurzel.lang - wurzel.griff) * wurzel.gezeigt
            width: wurzel.senkrecht ? parent.width : mass
            height: wurzel.senkrecht ? mass : parent.height
            y: parent.height - height
            radius: Math.min(bahn.radius, mass / 2)
            color: wurzel.an ? Optik.akzent : Optik.beruehrt
            Behavior on mass {
                enabled: !maus.zieht && Bewegung.an
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.weich
                }
            }
            Behavior on color {
                ColorAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
    }
    MouseArea {
        id: maus
        property bool aufSymbol: false
        property bool zieht: false
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        function lage(e) {
            return wurzel.senkrecht ? wurzel.height - e.y : e.x;
        }
        function nimm(e) {
            wurzel.setze((lage(e) - wurzel.griff / 2) / Math.max(1, wurzel.lang - wurzel.griff));
        }
        onPressed: e => {
            aufSymbol = lage(e) < wurzel.griff;
            if (aufSymbol)
                return;
            wurzel._hand = wurzel.wert;
            zieht = true;
            nimm(e);
        }
        onPositionChanged: e => {
            if (!pressed || aufSymbol && lage(e) < wurzel.griff)
                return;
            aufSymbol = false;
            if (!zieht)
                wurzel._hand = wurzel.wert;
            zieht = true;
            nimm(e);
        }
        onReleased: {
            Klang.spiele("regler");
            if (aufSymbol)
                wurzel.k.tue ? wurzel.k.tue() : wurzel.seiteGewuenscht(wurzel.k.seite);
            zieht = false;
        }
        onCanceled: zieht = false
        onWheel: e => {
            // Touchpads schicken viele kleine Stücke; 120 ist eine Raste am Mausrad.
            wurzel._rest += e.angleDelta.y;
            const n = Math.trunc(wurzel._rest / 120);
            if (n === 0)
                return;
            wurzel._rest -= n * 120;
            wurzel.setze(wurzel.wert + n * 0.05);
        }
    }
    Symbol {
        x: ((wurzel.senkrecht ? wurzel.width : wurzel.griff) - width) / 2
        y: wurzel.height - ((wurzel.senkrecht ? wurzel.griff : wurzel.height) + height) / 2
        name: wurzel.k.zeichen()
        groesse: 23
        voll: true
        color: wurzel.an ? Optik.aufAkzent : Optik.text
    }
    // Am anderen Ende: beim Ziehen die Zahl, sonst der Weg zur Unterseite.
    Item {
        id: ende
        readonly property bool gedeckt: fuellung.mass > wurzel.lang - 26
        width: 34
        height: 34
        x: wurzel.senkrecht ? (wurzel.width - width) / 2 : wurzel.width - width - 9
        y: wurzel.senkrecht ? 9 : (wurzel.height - height) / 2
        Schrift {
            anchors.centerIn: parent
            visible: maus.zieht
            text: Math.round(wurzel.gezeigt * 100)
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
            color: ende.gedeckt && wurzel.an ? Optik.aufAkzent : Optik.text
        }
        Rectangle {
            anchors.fill: parent
            visible: !maus.zieht
            radius: 17
            color: endeMaus.containsMouse ? (ende.gedeckt ? Qt.rgba(0, 0, 0, 0.14) : Optik.beruehrt) : "transparent"
            Symbol {
                anchors.centerIn: parent
                name: "more_horiz"
                groesse: 20
                color: ende.gedeckt && wurzel.an ? Optik.aufAkzent : Optik.leise
            }
            MouseArea {
                id: endeMaus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    Klang.spiele("klick");
                    wurzel.seiteGewuenscht(wurzel.k.seite);
                }
            }
        }
    }
}
