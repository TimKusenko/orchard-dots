import QtQuick
import qs.dienste
import qs.bausteine

// Glas unter Sperr-Elementen: echtes Glas (Ausschnitt des Schreibtischbilds), wenn der Hintergrund das
// Schreibtischbild ist; sonst mattes Glas in der Optik-Farbe. Die Lage wird aus der Ansicht berechnet.
Item {
    id: glas

    property Item ansicht: null // die Sperransicht (Bezug für die Lage)
    property bool echt: false
    property real rund: height / 2
    property real _tick: 0 // ändert sich mit Bewegung der Ansicht, damit die Lage nachkommt
    anchors.fill: parent

    function ort() {
        void glas._tick;
        void glas.width;
        return glas.ansicht ? glas.mapToItem(glas.ansicht, 0, 0) : Qt.point(0, 0);
    }
    Flaeche {
        anchors.fill: parent
        visible: glas.echt
        radius: glas.rund
        deckung: Optik.decke("sperre")
        ortX: glas.ort().x
        ortY: glas.ort().y
        schirmB: glas.ansicht?.width ?? 1366
        schirmH: glas.ansicht?.height ?? 768
    }
    Rectangle {
        anchors.fill: parent
        visible: !glas.echt
        radius: glas.rund
        color: Qt.alpha(Optik.glasGrund, Math.max(0.55, Optik.decke("sperre")))
        border.width: 1
        border.color: Optik.linie
    }
}
