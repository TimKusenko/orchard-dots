import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Fenster für eine aufklappende Fläche (Suche, Schnellzugriff …). Esc schließt.
// Bewusst geöffnet: deckt den Bildschirm ab, ein Klick daneben schließt.
// Am Bildschirmrand aufgegangen (Flaechen.perMaus): alles daneben bleibt bedienbar, die Fläche
// schließt, sobald die Maus weg ist.
// lage: "oben", "unten", "rechts", "mitte", "links"; haftet: wächst aus dem Rand statt zu schweben.
PanelWindow {
    id: fenster

    required property string name
    property string lage: "mitte"
    property bool haftet: false
    property real breite: 420
    property real hoehe: 480
    property real abstand: haftet ? 0 : 10
    property real obenFrei: Flaechen.obenBelegt + abstand
    property bool schleier: false
    property bool haelt: false // z. B. während jemand tippt: nicht von allein schließen
    property real einfahrt: 0 // > 0: schwebende Fläche fährt so viele Pixel seitlich herein statt von oben
    default property alias inhalt: halter.data
    readonly property bool offen: Flaechen.offen === name
    readonly property bool perMaus: offen && Flaechen.perMaus
    readonly property real auf: zustand.wert
    readonly property alias beruehrt: zeiger.hovered
    signal geoeffnet

    readonly property bool haengt: haftet && lage !== "mitte"
    readonly property real kanteUnten: haengt ? 0 : Flaechen.untenBelegt + abstand
    // Oben hängt die Fläche an der durchgehenden Leiste, sonst am Bildschirmrand selbst.
    readonly property real kanteOben: Flaechen.leisteVoll ? Flaechen.obenBelegt : 0

    visible: offen || auf > 0.001
    screen: Quickshell.screens.find(s => s.name === Flaechen.bildschirm) ?? Quickshell.screens[0]
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-" + name
    WlrLayershell.keyboardFocus: !offen ? WlrKeyboardFocus.None : Flaechen.perMaus ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive
    color: "transparent"
    onOffenChanged: if (offen) {
        warAufFlaeche = false;
        geoeffnet();
    }

    // Beim Öffnen per Maus nimmt das Fenster nur über der Fläche (bis zum Rand) Klicks an.
    mask: Region {
        x: fenster.perMaus ? (fenster.lage === "links" ? 0 : flaeche.x - 12) : 0
        y: fenster.perMaus ? (fenster.lage === "oben" ? 0 : flaeche.y - 12) : 0
        width: !fenster.offen ? 0 : fenster.perMaus ? flaeche.x + flaeche.width + (fenster.lage === "rechts" ? fenster.width : 12) - x : fenster.width
        height: !fenster.offen ? 0 : fenster.perMaus ? (fenster.lage === "unten" ? fenster.height : flaeche.y + flaeche.height + 12) - y : fenster.height
    }

    QtObject {
        id: zustand
        property real wert: fenster.offen ? 1 : 0
        Behavior on wert {
            NumberAnimation {
                duration: !Bewegung.flaechen ? 0 : fenster.offen ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.offen ? (fenster.haengt ? Bewegung.weich : Bewegung.federnd) : Bewegung.ruhig
            }
        }
    }

    property bool warAufFlaeche: false
    HoverHandler {
        id: zeiger
        onHoveredChanged: if (hovered)
            fenster.warAufFlaeche = true
    }
    Timer {
        // War die Maus noch gar nicht auf der Fläche, bleibt mehr Zeit.
        interval: fenster.warAufFlaeche ? 280 : 1200
        running: fenster.perMaus && !zeiger.hovered && !fenster.haelt
        onTriggered: Flaechen.schliesse()
    }

    Rectangle {
        anchors.fill: parent
        visible: fenster.schleier
        color: Qt.rgba(0, 0, 0, 0.35)
        opacity: Math.min(1, fenster.auf)
    }
    MouseArea {
        anchors.fill: parent
        enabled: !Flaechen.perMaus
        acceptedButtons: Qt.AllButtons
        onPressed: Flaechen.schliesse()
    }
    FocusScope {
        id: flaeche
        focus: true
        width: Math.min(fenster.breite, fenster.width - 2 * fenster.abstand)
        height: Math.min(fenster.hoehe, fenster.height - (fenster.haengt && fenster.lage === "oben" ? fenster.kanteOben + 24 : fenster.lage === "unten" ? Flaechen.obenBelegt + 24 + fenster.kanteUnten : fenster.haengt ? Flaechen.obenBelegt + Flaechen.untenBelegt + 2 * Optik.rundung : fenster.obenFrei + Flaechen.untenBelegt + fenster.abstand))
        x: fenster.lage === "rechts" ? fenster.width - width - fenster.abstand : fenster.lage === "links" ? fenster.abstand : Math.round((fenster.width - width) / 2)
        y: fenster.haengt && fenster.lage === "oben" ? fenster.kanteOben : fenster.lage === "unten" ? fenster.height - height - fenster.kanteUnten : fenster.lage === "mitte" ? Math.round((fenster.height - height) / 2) : fenster.haengt ? Math.round((fenster.height + Flaechen.obenBelegt - Flaechen.untenBelegt - height) / 2) : fenster.obenFrei
        opacity: fenster.haengt ? 1 : Math.min(1, fenster.auf * 1.4)
        scale: fenster.haengt ? 1 : 0.94 + 0.06 * fenster.auf
        transformOrigin: fenster.lage === "rechts" ? Item.TopRight : fenster.lage === "links" ? Item.TopLeft : fenster.lage === "oben" ? Item.Top : fenster.lage === "unten" ? Item.Bottom : Item.Center
        transform: Translate {
            x: fenster.haengt ? 0 : (fenster.lage === "links" ? -1 : 1) * fenster.einfahrt * (1 - fenster.auf)
            y: fenster.lage === "mitte" || fenster.haengt || fenster.einfahrt > 0 ? 0 : (fenster.lage === "unten" ? 14 : -14) * (1 - fenster.auf)
        }
        Keys.onEscapePressed: Flaechen.schliesse()

        Behavior on height {
            enabled: fenster.offen && fenster.auf > 0.99
            NumberAnimation {
                duration: Bewegung.oeffnen * 0.7
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Behavior on width {
            enabled: fenster.offen && fenster.auf > 0.99
            NumberAnimation {
                duration: Bewegung.oeffnen * 0.7
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }

        // Sichtbarer Teil: hängende Flächen wachsen aus ihrem Rand heraus.
        Item {
            id: sichtbar
            readonly property bool quer: fenster.lage === "links" || fenster.lage === "rechts"
            width: fenster.haengt && quer ? parent.width * fenster.auf : parent.width
            height: fenster.haengt && !quer ? parent.height * fenster.auf : parent.height
            x: fenster.haengt && fenster.lage === "rechts" ? parent.width - width : 0
            y: fenster.haengt && fenster.lage === "unten" ? parent.height - height : 0

            Flaeche {
                anchors.fill: parent
                haftet: fenster.haengt ? fenster.lage : ""
                ortX: flaeche.x + sichtbar.x
                ortY: flaeche.y + sichtbar.y
                schirmB: fenster.width
                schirmH: fenster.height
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onWheel: e => e.accepted = true
            }
            Item {
                anchors.fill: parent
                clip: fenster.haengt && fenster.auf < 0.999
                Item {
                    id: halter
                    width: flaeche.width
                    height: flaeche.height
                    // Der Inhalt schiebt sich mit der vorderen Kante herein.
                    x: fenster.haengt && fenster.lage === "links" ? parent.width - width : 0
                    y: fenster.haengt && fenster.lage === "oben" ? parent.height - height : 0
                    opacity: fenster.haengt ? Math.max(0, fenster.auf * 1.6 - 0.6) : 1
                }
            }
        }
    }
}
