//@ pragma UseQApplication
//@ pragma AppId orchard-geschaeft
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.geschaeft

// Kunden, Zeit und Aufgaben, Angebote, Rechnungen mit Mahnungen, Ausgaben und Wartung. Argument: <seite> oder <seite>:<nummer>.
ShellRoot {
    AppFenster {
        id: fenster
        einstellungsSeite: "geschaeft" // „Einstellungen …“ im Programmmenü

        titel: Sprache.t("Geschäft", "Business")
        // Während der ersten Einrichtung ohne Seitenleiste: ein Schritt nach dem anderen.
        seiten: Geschaeft.an && !einrichtung.zeigt ? [
            { id: "ueberblick", symbol: "space_dashboard", de: "Überblick", en: "Overview" },
            { id: "kunden", symbol: "group", de: "Kunden", en: "Customers" },
            { id: "arbeit", symbol: "timer", de: "Zeit & Aufgaben", en: "Time & tasks" },
            { id: "angebote", symbol: "request_quote", de: "Angebote", en: "Quotes" },
            { id: "rechnungen", symbol: "receipt_long", de: "Rechnungen", en: "Invoices" },
            { id: "wiederkehrend", symbol: "event_repeat", de: "Wiederkehrend", en: "Recurring" },
            { id: "ausgaben", symbol: "shopping_bag", de: "Ausgaben", en: "Expenses" },
            { id: "systeme", symbol: "dns", de: "Systeme", en: "Systems" },
            { id: "dashboards", symbol: "dashboard", de: "Dashboards", en: "Dashboards" },
            { id: "firma", symbol: "badge", de: "Firmendaten", en: "Company" }] : []
        leisteAus: !Geschaeft.an || einrichtung.zeigt
        // Suche oben rechts wie in allen Programmen; sie durchsucht alles.
        suche: Geschaeft.an && !einrichtung.zeigt
        suchHinweis: Sprache.t("Überall suchen", "Search everything")
        werkzeugleiste: Geschaeft.an && !einrichtung.zeigt
        seitenTitel: suchText.trim() !== "" ? Sprache.t("Suche", "Search") : seiten.find(s => s.id === seite) ? Sprache.t(seiten.find(s => s.id === seite).de, seiten.find(s => s.id === seite).en) : ""

        function gehe(arg) {
            const [s, nr] = arg.split(":");
            if (s === "lauf" || seiten.some(x => x.id === s))
                zeige(s, parseInt(nr) || 0);
        }
        // Seiten entstehen beim ersten Besuch und behalten danach ihren Stand.
        function zeige(s, nr) {
            suchText = "";
            const ziel = s === "lauf" ? "systeme" : s;
            seite = ziel;
            const p = ansichten.fuer(ziel);
            if (s === "lauf")
                p.zeigeLauf(nr);
            else if (p && p.zeige)
                p.zeige(nr);
        }
        onGerufen: arg => gehe(arg)
        onSeiteChanged: suchText = ""

        Connections {
            target: Geschaeft
            function onOeffne(seite, id) {
                fenster.zeige(seite, id);
            }
            function onNeu(seite, kunde) {
                fenster.seite = seite;
                ansichten.fuer(seite).neu(kunde);
            }
        }

        Einrichtung {
            id: einrichtung
            anchors.fill: parent
        }
        Item {
            id: ansichten
            anchors.fill: parent
            visible: Geschaeft.an && !einrichtung.zeigt && fenster.suchText.trim() === ""

            function fuer(id) {
                for (let i = 0; i < lader.count; i++)
                    if (lader.itemAt(i).modelData[0] === id)
                        return lader.itemAt(i).item;
                return null;
            }
            Repeater {
                id: lader
                model: Geschaeft.an ? [["ueberblick", ueberblick], ["kunden", kunden], ["arbeit", arbeit], ["angebote", angebote], ["rechnungen", rechnungen], ["wiederkehrend", vertraege], ["ausgaben", ausgaben], ["systeme", systeme], ["dashboards", dashboards], ["firma", firma]] : []
                Loader {
                    required property var modelData
                    readonly property bool dran: fenster.seite === modelData[0]
                    anchors.fill: parent
                    visible: dran
                    active: false
                    sourceComponent: modelData[1]
                    onDranChanged: if (dran)
                        active = true
                    Component.onCompleted: if (dran)
                        active = true
                }
            }
        }
        Component {
            id: ueberblick
            Ueberblick {}
        }
        Component {
            id: kunden
            Kunden {}
        }
        Component {
            id: arbeit
            Arbeit {}
        }
        Component {
            id: angebote
            Belege {
                art: "angebot"
            }
        }
        Component {
            id: rechnungen
            Belege {
                art: "rechnung"
            }
        }
        Component {
            id: vertraege
            Vertraege {}
        }
        Component {
            id: ausgaben
            Ausgaben {}
        }
        Component {
            id: systeme
            Systeme {}
        }
        Component {
            id: dashboards
            DashboardSeite {}
        }
        Component {
            id: firma
            Firma {}
        }
        Loader {
            anchors.fill: parent
            active: Geschaeft.an && fenster.suchText.trim() !== ""
            sourceComponent: Suchergebnis {
                text: fenster.suchText
            }
        }

        Meldung {}
        Rueckfrage {
            id: rueckfrage
            Component.onCompleted: Geschaeft.rueckfrage = rueckfrage
        }

        // Beim Öffnen und Einschalten: fällige Verträge als Entwurf anlegen, dann die gewünschte Seite.
        function beginne() {
            if (!Geschaeft.an)
                return;
            seite = "ueberblick";
            Geschaeft.hole("vertraege-entwerfen", {}, o => {
                if (o.neu > 0) {
                    Geschaeft.stand++;
                    Geschaeft.melde(o.neu === 1 ? Sprache.t("1 Entwurf aus deinen Verträgen angelegt.", "1 draft created from your contracts.") : Sprache.t("%1 Entwürfe aus deinen Verträgen angelegt.", "%1 drafts created from your contracts.").arg(o.neu), true);
                }
            });
        }
        Connections {
            target: Geschaeft
            function onAnChanged() {
                Qt.callLater(fenster.beginne);
            }
        }
        Component.onCompleted: Qt.callLater(() => {
            beginne();
            if (Geschaeft.an && argument !== "")
                gehe(argument);
        })
    }
}
