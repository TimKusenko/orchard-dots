import QtQuick
import qs.dienste
import qs.bausteine

// Kontrollzentrum. Kacheln stehen in Katalog.qml, Unterseiten in Seite<Name>.qml.
Klappe {
    id: fenster

    readonly property string seite: Einstellungen.wert("schnellzugriff.seite", "rechts")
    readonly property int rand: 16
    readonly property var seiten: ({ wlan: "Wlan", bluetooth: "Bluetooth", ton: "Ton", licht: "Licht", energie: "Energie", timer: "Timer", vpn: "Vpn" })
    property string ansicht: "" // "" = Kacheln
    property bool direkt: false // gleich mit einer Unterseite aufgegangen (z. B. aus der Leiste): Esc schließt
    onAnsichtChanged: if (ansicht === "") {
        direkt = false;
        inhaltFokus.forceActiveFocus();
    }
    property string _gezeigt: "" // bleibt stehen, bis die Seite hinausgeglitten ist
    property real weg: ansicht === "" ? 0 : 1

    name: "schnellzugriff"
    // Fällt immer von oben unter der Leiste heraus, nie seitlich vom Rand.
    lage: seite === "links" ? "obenlinks" : seite === "mitte" ? "oben" : "obenrechts"
    haftet: Einstellungen.wert("schnellzugriff.haftet", false)
    // Hintergrund (Einstellungen → Schnellzugriff → Hintergrund): Vorgabe ganz wenig, die Symbole tragen.
    deckung: Math.max(0, Math.min(100, Number(Einstellungen.wert("schnellzugriff.deckkraft", 25)) || 0)) / 100
    breite: Math.max(320, Math.min(560, Einstellungen.wert("schnellzugriff.breite", 384)))
    hoehe: (ansicht !== "" && unter.item ? unter.item.implicitHeight : haupt.item?.implicitHeight ?? 300) + 2 * rand

    // Beim Anordnen und Tippen (WLAN-Passwort) nicht zugehen, nur weil die Maus kurz weg ist.
    readonly property Item tippt: inhaltFokus.Window.activeFocusItem
    haelt: (haupt.item?.bearbeiten ?? false) || (tippt?.cursorPosition !== undefined && tippt.text !== "")

    function zeige(name) {
        if (seiten[name]) {
            _gezeigt = name;
            ansicht = name;
        } else
            ansicht = "";
    }
    onGeoeffnet: {
        // VPN nur nachsehen, wenn die Kachel da ist (oder die Seite verlangt wird) – sonst kein Aufruf
        if (Flaechen.seite === "vpn" || Katalog.gewaehlt.some(k => k.id === "vpn"))
            Vpn.lies();
        zeige(Flaechen.seite);
        direkt = ansicht !== "";
        inhaltFokus.forceActiveFocus();
        if (haupt.item)
            haupt.item.bearbeiten = Flaechen.seite === "bearbeiten";
    }
    Connections {
        target: Flaechen
        // Schon offen und jemand verlangt eine Unterseite.
        function onSeiteChanged() {
            if (fenster.offen && Flaechen.seite !== "")
                fenster.zeige(Flaechen.seite);
        }
    }
    Behavior on weg {
        enabled: fenster.auf > 0.9
        NumberAnimation {
            duration: Bewegung.oeffnen * 0.8
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    component Rolle: Flickable {
        id: rolle
        y: fenster.rand - 8
        width: fenster.breite
        height: parent.height - 2 * y
        contentHeight: (contentItem.children[0]?.height ?? 0) + 16
        boundsBehavior: Flickable.StopAtBounds
        clip: contentHeight > height + 1
    }

    Item {
        id: inhaltFokus
        anchors.fill: parent
        clip: fenster.weg > 0 && fenster.weg < 1
        focus: true
        // Esc führt erst zurück zu den Kacheln, dann hinaus. Kam man direkt zur Unterseite, gleich hinaus.
        Keys.onEscapePressed: e => {
            if (fenster.ansicht !== "" && !fenster.direkt)
                fenster.ansicht = "";
            else if (haupt.item?.bearbeiten)
                haupt.item.bearbeiten = false;
            else
                e.accepted = false;
        }

        Rolle {
            x: -fenster.breite * 0.35 * fenster.weg
            opacity: 1 - fenster.weg
            visible: opacity > 0
            Loader {
                id: haupt
                x: fenster.rand
                y: 8
                width: fenster.breite - 2 * fenster.rand
                active: fenster.visible
                sourceComponent: Hauptseite {
                    bearbeiten: Flaechen.seite === "bearbeiten"
                    onSeiteGewuenscht: name => fenster.zeige(name)
                }
            }
        }
        Rolle {
            x: fenster.breite * (1 - fenster.weg)
            opacity: fenster.weg
            visible: opacity > 0
            Loader {
                id: unter
                x: fenster.rand
                y: 8
                width: fenster.breite - 2 * fenster.rand
                // Ist die Seite zu, gibt es auch keine Liste: kein Suchlauf, kein Speicher.
                active: fenster.visible && fenster._gezeigt !== "" && fenster.weg > 0
                source: fenster._gezeigt !== "" ? Qt.resolvedUrl("Seite" + fenster.seiten[fenster._gezeigt] + ".qml") : ""
                Connections {
                    target: unter.item
                    function onZurueck() {
                        fenster.ansicht = "";
                    }
                }
            }
        }
    }
}
