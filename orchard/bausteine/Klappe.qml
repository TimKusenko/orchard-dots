import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Fenster für eine aufklappende Fläche (Suche, Schnellzugriff …). Esc schließt.
// Bewusst geöffnet: deckt den Bildschirm ab, ein Klick daneben schließt.
// Am Bildschirmrand aufgegangen (Flaechen.perMaus): alles daneben bleibt bedienbar, die Fläche
// schließt, sobald die Maus weg ist.
// lage: "oben", "unten", "rechts", "mitte", "links", "obenrechts", "obenlinks", "untenrechts"; haftet: wächst aus dem Rand statt zu schweben.
// obenrechts/obenlinks fallen wie ein Blatt unter der Leiste nach unten heraus (Kontrollzentrum).
PanelWindow {
    id: fenster

    required property string name
    property string lage: "mitte"
    property bool haftet: false
    property real breite: 420
    property real hoehe: 480
    property real abstand: haengt ? 0 : 10
    property real obenFrei: Flaechen.obenBelegt + abstand
    property bool schleier: false
    property bool haelt: false // z. B. während jemand tippt: nicht von allein schließen
    property bool beschaeftigt: false // solange wahr, wird die geschlossene Fläche nicht freigegeben (shell.qml)
    property real einfahrt: 0 // > 0: schwebende Fläche fährt so viele Pixel seitlich herein statt von oben
    property real deckung: -1 // 0–1: eigene Deckkraft des Hintergrunds (z. B. Kontrollzentrum); -1 = wie die Optik
    default property alias inhalt: halter.data
    readonly property bool offen: Flaechen.offen === name
    readonly property bool perMaus: offen && Flaechen.perMaus
    readonly property real auf: zustand.wert
    readonly property alias beruehrt: zeiger.hovered
    signal geoeffnet

    // Fallende Flächen hängen nur an einer durchgehenden Leiste; bei Inseln schweben sie darunter.
    readonly property bool haengt: haftet && lage !== "mitte" && !(faellt && !Flaechen.leisteVoll)
    readonly property bool faellt: lage === "obenrechts" || lage === "obenlinks"
    readonly property bool rechtsBuendig: lage === "rechts" || lage === "obenrechts" || lage === "untenrechts"
    readonly property bool unten: lage === "unten" || lage === "untenrechts" // wächst vom unteren Rand nach oben
    readonly property bool linksBuendig: lage === "links" || lage === "obenlinks"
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
        x: fenster.perMaus ? (fenster.linksBuendig ? 0 : flaeche.x - 12) : 0
        y: fenster.perMaus ? (fenster.lage === "oben" || fenster.faellt ? 0 : flaeche.y - 12) : 0
        width: !fenster.offen ? 0 : fenster.perMaus ? flaeche.x + flaeche.width + (fenster.rechtsBuendig ? fenster.width : 12) - x : fenster.width
        height: !fenster.offen ? 0 : fenster.perMaus ? (fenster.unten ? fenster.height : flaeche.y + flaeche.height + 12) - y : fenster.height
    }

    QtObject {
        id: zustand
        property real wert: fenster.offen ? 1 : 0
        Behavior on wert {
            NumberAnimation {
                duration: !Bewegung.flaechen ? 0 : fenster.offen ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.offen ? (fenster.haengt || fenster.faellt ? Bewegung.weich : Bewegung.federnd) : Bewegung.ruhig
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
        height: Math.min(fenster.hoehe, fenster.height - (fenster.faellt ? (fenster.haengt ? fenster.kanteOben : fenster.obenFrei) + Flaechen.untenBelegt + 24 : fenster.haengt && fenster.lage === "oben" ? fenster.kanteOben + 24 : fenster.unten ? Flaechen.obenBelegt + 24 + fenster.kanteUnten : fenster.haengt ? Flaechen.obenBelegt + Flaechen.untenBelegt + 2 * Optik.rundung : fenster.obenFrei + Flaechen.untenBelegt + fenster.abstand))
        x: fenster.rechtsBuendig ? fenster.width - width - fenster.abstand : fenster.linksBuendig ? fenster.abstand : Math.round((fenster.width - width) / 2)
        y: fenster.faellt ? (fenster.haengt ? fenster.kanteOben : fenster.obenFrei) : fenster.haengt && fenster.lage === "oben" ? fenster.kanteOben : fenster.unten ? fenster.height - height - fenster.kanteUnten : fenster.lage === "mitte" ? Math.round((fenster.height - height) / 2) : fenster.haengt ? Math.round((fenster.height + Flaechen.obenBelegt - Flaechen.untenBelegt - height) / 2) : fenster.obenFrei
        opacity: fenster.haengt || fenster.faellt ? 1 : Math.min(1, fenster.auf * 1.4)
        scale: fenster.haengt || fenster.faellt ? 1 : 0.94 + 0.06 * fenster.auf
        transformOrigin: fenster.lage === "untenrechts" ? Item.BottomRight : fenster.rechtsBuendig ? Item.TopRight : fenster.linksBuendig ? Item.TopLeft : fenster.lage === "oben" ? Item.Top : fenster.unten ? Item.Bottom : Item.Center
        transform: Translate {
            x: fenster.haengt || fenster.faellt ? 0 : (fenster.lage === "links" ? -1 : 1) * fenster.einfahrt * (1 - fenster.auf)
            y: fenster.lage === "mitte" || fenster.haengt || fenster.faellt || fenster.einfahrt > 0 ? 0 : (fenster.unten ? 14 : -14) * (1 - fenster.auf)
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

        // Sichtbarer Teil: hängende Flächen wachsen aus ihrem Rand heraus, fallende von oben nach unten.
        Item {
            id: sichtbar
            readonly property bool quer: fenster.lage === "links" || fenster.lage === "rechts"
            readonly property bool waechst: fenster.haengt || fenster.faellt
            width: fenster.haengt && quer ? parent.width * fenster.auf : parent.width
            height: (fenster.haengt && !quer) || fenster.faellt ? parent.height * fenster.auf : parent.height
            x: fenster.haengt && fenster.lage === "rechts" ? parent.width - width : 0
            y: fenster.haengt && fenster.unten ? parent.height - height : 0

            Flaeche {
                anchors.fill: parent
                haftet: !fenster.haengt ? "" : fenster.faellt ? "oben" : fenster.lage
                deckung: fenster.deckung >= 0 ? fenster.deckung : Optik.deckung
                festeDeckung: fenster.deckung >= 0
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
                clip: sichtbar.waechst && fenster.auf < 0.999
                Item {
                    id: halter
                    width: flaeche.width
                    height: flaeche.height
                    // Der Inhalt schiebt sich mit der vorderen Kante herein.
                    x: fenster.haengt && fenster.lage === "links" ? parent.width - width : 0
                    y: (fenster.haengt && fenster.lage === "oben") || fenster.faellt ? parent.height - height : 0
                    opacity: sichtbar.waechst ? Math.max(0, fenster.auf * 1.6 - 0.6) : 1
                }
            }
        }
    }
}
