import QtQuick
import qs.dienste

// Regler von 0 bis 1. Ziehen, Mausrad, Pfeiltasten. Während des Ziehens führt die Hand,
// nicht der (verzögert gemeldete) Wert des Geräts.
Item {
    id: wurzel

    property real wert: 0
    property string symbol: ""
    property string name: ""
    property real schritt: 0.05
    readonly property bool zieht: maus.pressed
    property real _hand: 0
    readonly property real sichtbar: Math.max(0, Math.min(1, zieht ? _hand : wert))
    signal bewegt(real neu)
    signal symbolGedrueckt

    implicitHeight: 34
    implicitWidth: 220
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.Slider
    Accessible.name: name

    function _setze(v) {
        const n = Math.max(0, Math.min(1, v));
        _hand = n;
        bewegt(n);
    }
    Keys.onLeftPressed: _setze(wert - schritt)
    Keys.onRightPressed: _setze(wert + schritt)

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Optik.erhoben
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
        Rectangle {
            height: parent.height
            width: parent.height + (parent.width - parent.height) * wurzel.sichtbar
            radius: height / 2
            color: Optik.akzent
        }
        Symbol {
            width: parent.height
            height: parent.height
            name: wurzel.symbol
            groesse: 17
            voll: true
            color: Optik.aufAkzent
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        property bool aufSymbol: false
        function ort(x) {
            return (x - height / 2) / Math.max(1, width - height);
        }
        onPressed: e => {
            aufSymbol = e.x < height;
            wurzel._hand = wurzel.wert;
            if (!aufSymbol)
                wurzel._setze(ort(e.x));
        }
        onPositionChanged: e => {
            if (aufSymbol && Math.abs(e.x - height / 2) < height / 2)
                return;
            aufSymbol = false;
            wurzel._setze(ort(e.x));
        }
        onReleased: if (aufSymbol)
            wurzel.symbolGedrueckt()
        onWheel: e => wurzel._setze(wurzel.wert + (e.angleDelta.y > 0 ? 1 : -1) * wurzel.schritt)
    }
}
