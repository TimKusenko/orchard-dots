//@ pragma UseQApplication
//@ pragma AppId orchard-infrastruktur
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.infrastruktur
import qs.apps.geschaeft as G

// Geräte, Netzwerk, Netzordner, Fernzugriff. Argument: eine Seite oder die Kennung eines Geräts.
ShellRoot {
    AppFenster {
        id: fenster
        einstellungsSeite: "infrastruktur" // „Einstellungen …“ im Programmmenü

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
        // Netzwerk, ssh-Verbindungen und Bildschirm teilen gehen auch ohne die Überwachung.
        readonly property bool nurAus: !Infra.an && seite !== "netzwerk" && seite !== "dashboards" && seite !== "fernzugriff"

        titel: Sprache.t("Infrastruktur", "Infrastructure")
        // Während der Einrichtung: ohne Leiste und Werkzeugleiste, nur die Karte.
        readonly property bool richtetEin: nurAus || seite === "geraete" && Infra.an && geraete.richtetEin
        leisteAus: richtetEin
        werkzeugleiste: !richtetEin
        // Suche nach Name, Adresse, Gruppe oder Art – nur auf „Geräte“.
        suche: seite === "geraete" && Infra.an && Infra.eingerichtet.length > 0
        suchHinweis: Sprache.t("Geräte suchen", "Search devices")
        seiten: [
            { id: "geraete", symbol: "dns", de: "Geräte", en: "Devices" },
            { id: "netzwerk", symbol: "lan", de: "Netzwerk", en: "Network" },
            { id: "ordner", symbol: "folder_shared", de: "Netzordner", en: "Network folders" },
            { id: "fernzugriff", symbol: "cast", de: "Fernzugriff", en: "Remote access" },
            { id: "dauerbetrieb", symbol: "schedule", de: "Dauerbetrieb", en: "Always on" },
            { id: "dashboards", symbol: "dashboard", de: "Dashboards", en: "Dashboards" }]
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
            function onNeuesGeraet(art, vorlage) {
                fenster.seite = "geraete";
                geraete.neu(art, vorlage);
            }
            function onZeigeGeraet(id) {
                fenster.seite = "geraete";
                geraete.zeige(id);
            }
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
            suchText: fenster.suche ? fenster.suchText : ""
            visible: Infra.an && fenster.seite === "geraete"
        }
        Repeater {
            model: [["netzwerk", netzwerk], ["ordner", ordner], ["fernzugriff", fernzugriff], ["dauerbetrieb", dauerbetrieb], ["dashboards", dashboards]]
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
        // Grafana, Statusseiten und Web-Dashboards; dieselben Einträge wie im Geschäft.
        Component {
            id: dashboards
            G.DashboardSeite {
                dienst: Infra
                arten: ["grafana", "uptime", "web"]
            }
        }
        Meldung {}
        Rueckfrage {
            id: rueckfrage
        }
    }
}
