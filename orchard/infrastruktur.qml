//@ pragma UseQApplication
//@ pragma AppId orchard-infrastruktur
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.infrastruktur

// Geräte, Netzwerk, Netzordner, Fernzugriff. Argument: eine Seite oder die Kennung eines Geräts.
ShellRoot {
    AppFenster {
        id: fenster

        function gehe(arg) {
            if (arg === "")
                return;
            if (seiten.some(s => s.id === arg))
                seite = arg;
            else if (Infra.an) {
                seite = "geraete";
                // Beim Start ist die Liste noch unterwegs.
                gesucht = arg;
            }
        }
        property string gesucht: ""
        readonly property bool nurAus: !Infra.an && seite !== "netzwerk"

        titel: Sprache.t("Infrastruktur", "Infrastructure")
        // Während der Einrichtung: ohne Leiste und Werkzeugleiste, nur die Karte.
        readonly property bool richtetEin: nurAus || seite === "geraete" && Infra.an && geraete.richtetEin
        leisteAus: richtetEin
        werkzeugleiste: !richtetEin
        seiten: [
            { id: "geraete", symbol: "dns", de: "Geräte", en: "Devices" },
            { id: "netzwerk", symbol: "lan", de: "Netzwerk", en: "Network" },
            { id: "ordner", symbol: "folder_shared", de: "Netzordner", en: "Network folders" },
            { id: "fernzugriff", symbol: "cast", de: "Fernzugriff", en: "Remote access" },
            { id: "dauerbetrieb", symbol: "schedule", de: "Dauerbetrieb", en: "Always on" }]
        onGerufen: arg => gehe(arg)
        Component.onCompleted: {
            Infra.rueckfrage = rueckfrage;
            gehe(argument);
            if (Infra.an)
                beginne();
        }
        function beginne() {
            Infra.lade();
            // Falls der Schalter in den Einstellungen umgelegt wurde: Dienste nachziehen.
            Infra.gleicheAb(true, Einstellungen.wert("infrastruktur.waechter", true), Einstellungen.wert("infrastruktur.minuten", 5));
        }
        Connections {
            target: Infra
            function onAnChanged() {
                if (Infra.an)
                    fenster.beginne();
            }
            property bool geprueft: false
            function onEingerichtetChanged() {
                if (!geprueft && Infra.eingerichtet.length > 0) {
                    geprueft = true;
                    Infra.pruefe();
                }
                if (fenster.gesucht !== "") {
                    const g = fenster.gesucht;
                    fenster.gesucht = "";
                    Qt.callLater(() => geraete.zeige(g));
                }
            }
        }

        Aus {
            anchors.fill: parent
            visible: fenster.nurAus
            onNebenGewaehlt: fenster.seite = "netzwerk"
        }
        Uebersicht {
            id: geraete
            anchors.fill: parent
            visible: Infra.an && fenster.seite === "geraete"
        }
        Repeater {
            model: [["netzwerk", netzwerk], ["ordner", ordner], ["fernzugriff", fernzugriff], ["dauerbetrieb", dauerbetrieb]]
            // Seiten entstehen beim ersten Besuch und behalten danach ihren Stand.
            Loader {
                required property var modelData
                readonly property bool dran: fenster.seite === modelData[0] && !fenster.nurAus
                property bool war: false
                anchors.fill: parent
                visible: dran
                active: dran || war
                sourceComponent: modelData[1]
                onLoaded: war = true
            }
        }
        Component {
            id: netzwerk
            Netzwerk {}
        }
        Component {
            id: ordner
            Netzordner {}
        }
        Component {
            id: fernzugriff
            Fernzugriff {}
        }
        Component {
            id: dauerbetrieb
            Dauerbetrieb {}
        }
        Meldung {}
        Rueckfrage {
            id: rueckfrage
        }
    }
}
