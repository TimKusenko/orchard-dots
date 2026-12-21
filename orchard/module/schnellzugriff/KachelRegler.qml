import QtQuick
import qs.dienste
import qs.bausteine

// Breiter Regler über die ganze Rasterbreite: oben Name und Wert, darunter der Balken mit Symbol.
// Ziehen, Mausrad, Pfeiltasten; das Symbol schaltet stumm, der Pfeil oben rechts (oder Rechtsklick)
// öffnet die Unterseite, z. B. das Ausgabegerät.
Item {
    id: wurzel

    required property var k
    readonly property bool geht: Katalog.da(k)
    readonly property real wert: geht ? Math.max(0, Math.min(1, k.wert())) : 0
    readonly property bool an: geht && k.an()
    property real _hand: 0
    property real _rest: 0
    readonly property real gezeigt: maus.zieht ? _hand : wert
    signal seiteGewuenscht(string name)

    function setze(v) {
        _hand = Math.max(0, Math.min(1, v));
        k.setze(_hand);
    }
    activeFocusOnTab: enabled
    Accessible.role: Accessible.Slider
    Accessible.name: Katalog.name(k)
    Keys.onUpPressed: setze(wert + 0.05)
    Keys.onDownPressed: setze(wert - 0.05)
    Keys.onLeftPressed: setze(wert - 0.05)
    Keys.onRightPressed: setze(wert + 0.05)
    Keys.onSpacePressed: k.tue && k.tue()
    Keys.onReturnPressed: seiteGewuenscht(k.seite)
    Keys.onMenuPressed: seiteGewuenscht(k.seite)

    Karte {
        anchors.fill: parent
        beruehrt: maus.containsMouse && !maus.pressed
        border.width: wurzel.activeFocus ? 2 : 1
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.kartenLinie
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: wurzel.seiteGewuenscht(wurzel.k.seite)
    }

    Schrift {
        id: titel
        x: 14
        y: 11
        width: parent.width - 28 - mehr.width - wertText.implicitWidth
        text: Katalog.name(wurzel.k)
        font.weight: Font.DemiBold
    }
    Schrift {
        id: wertText
        anchors.right: mehr.left
        anchors.rightMargin: 4
        anchors.verticalCenter: titel.verticalCenter
        text: !wurzel.geht ? wurzel.k.grund() : !wurzel.an && wurzel.k.id === "ton" ? Sprache.t("Stumm", "Muted") : Math.round(wurzel.gezeigt * 100) + " %"
        leise: true
        groesse: Optik.klein
        font.features: ({ tnum: 1 })
    }
    // Weg zur Unterseite.
    Rectangle {
        id: mehr
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: titel.verticalCenter
        width: 26
        height: 26
        radius: 13
        visible: wurzel.geht
        color: mehrMaus.containsMouse ? Optik.beruehrt : "transparent"
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Mehr", "More")
        Symbol {
            anchors.centerIn: parent
            name: "chevron_right"
            groesse: 18
            color: Optik.leise
        }
        MouseArea {
            id: mehrMaus
            anchors.fill: parent
            anchors.margins: -4
            hoverEnabled: true
            onClicked: {
                Klang.spiele("klick");
                wurzel.seiteGewuenscht(wurzel.k.seite);
            }
        }
    }

    // Der Balken.
    Rectangle {
        id: bahn
        x: 12
        width: parent.width - 24
        height: Math.min(30, parent.height - 46)
        y: parent.height - height - 12
        radius: height / 2
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.07)
        border.width: 1
        border.color: Optik.kartenLinie

        Rectangle {
            id: fuellung
            property real mass: bahn.height + (bahn.width - bahn.height) * wurzel.gezeigt
            width: mass
            height: parent.height
            radius: height / 2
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
        Symbol {
            width: bahn.height
            height: bahn.height
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            name: wurzel.k.zeichen()
            groesse: 17
            voll: true
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
        MouseArea {
            id: maus
            property bool aufSymbol: false
            property bool zieht: false
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            hoverEnabled: true
            preventStealing: true
            function nimm(e) {
                wurzel.setze((e.x - bahn.height / 2) / Math.max(1, bahn.width - bahn.height));
            }
            onPressed: e => {
                aufSymbol = e.x < bahn.height;
                if (aufSymbol)
                    return;
                wurzel._hand = wurzel.wert;
                zieht = true;
                nimm(e);
            }
            onPositionChanged: e => {
                if (!pressed || aufSymbol && e.x < bahn.height)
                    return;
                aufSymbol = false;
                if (!zieht)
                    wurzel._hand = wurzel.wert;
                zieht = true;
                nimm(e);
            }
            onReleased: {
                Klang.spiele("regler");
                if (aufSymbol && wurzel.k.tue)
                    wurzel.k.tue();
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
    }
}
