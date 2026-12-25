//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.module.hintergrund
import qs.module.leiste
import qs.module.dock
import qs.module.schnellzugriff
import qs.module.suche
import qs.module.bilder
import qs.module.ausschalten
import qs.module.anzeige
import qs.module.mitteilungen
import qs.module.sperre
import qs.module.polkit
import qs.module.einstellungen
import qs.module.uebersicht
import qs.module.widgets
import qs.module.programme
import qs.module.terminal
import qs.module.raender
import qs.module.assistent
import qs.module.musik

// Jede Fläche hängt an ihrem Schalter: aus heißt, sie wird gar nicht geladen.
ShellRoot {
    // Diese Dienste arbeiten nur im Hintergrund; hier werden sie geladen.
    readonly property var hypr: Hypr
    readonly property var login: Login
    readonly property var akku: Akku // warnt auch ohne Leiste
    readonly property bool klangregler: Klangregler.an // lädt den Dienst; ist er an, startet er den Filter
    readonly property var aktualisierung: Aktualisierung // sucht auch ohne Leiste
    readonly property var ki: Ki // schaltet den Wächter, nimmt Timer des Assistenten an; der Helfer startet erst beim Öffnen

    Variants {
        model: Quickshell.screens
        Hintergrund {}
    }
    Variants {
        model: Einstellungen.wert("leiste.an", true) ? Quickshell.screens : []
        Leiste {}
    }
    Variants {
        model: Einstellungen.wert("dock.an", true) ? Quickshell.screens : []
        Dock {}
    }
    // Lichtband im Takt der Musik am unteren Rand: nur geladen, solange Musik spielt (Einstellung bewegung.musikWelle).
    LazyLoader {
        active: Einstellungen.wert("bewegung.musikWelle", true) === true && Spektrum.spielt
        RandWelle {}
    }
    component Teil: LazyLoader {
        property string name
        property bool an: true
        // Beim ersten Öffnen laden, danach behalten: öffnet sofort und kostet vorher nichts.
        property bool gebraucht: false
        active: an && gebraucht
    }
    Connections {
        target: Flaechen
        function onOffenChanged() {
            for (const t of [suche, schnell, bilder, aus, uebersicht, programme, links, rechts, assistent, zentrale])
                if (t.name === Flaechen.offen)
                    t.gebraucht = true;
        }
    }
    Teil {
        id: suche
        name: "suche"
        an: Einstellungen.wert("suche.an", true)
        Suche {}
    }
    Teil {
        id: schnell
        name: "schnellzugriff"
        an: Einstellungen.wert("schnellzugriff.an", true)
        Schnellzugriff {}
    }
    Teil {
        id: bilder
        name: "bilder"
        Bilder {}
    }
    Teil {
        id: aus
        name: "ausschalten"
        Ausschalten {}
    }
    Teil {
        id: uebersicht
        name: "uebersicht"
        an: Einstellungen.wert("uebersicht.an", true)
        Uebersicht {}
    }
    Teil {
        id: programme
        name: "programme"
        an: Einstellungen.wert("programme.an", true)
        AlleProgramme {}
    }
    Teil {
        id: links
        name: "randlinks"
        Randflaeche {
            rand: "links"
        }
    }
    Teil {
        id: rechts
        name: "randrechts"
        Randflaeche {
            rand: "rechts"
        }
    }
    Teil {
        id: assistent
        name: "assistent"
        an: Einstellungen.wert("assistent.an", true)
        Assistent {}
    }
    Teil {
        id: zentrale
        name: "mitteilungen"
        Zentrale {}
    }
    // Ränder: Maus hinfahren genügt, kein Klick.
    Variants {
        model: Einstellungen.wert("raender.oben", true) && Einstellungen.wert("uebersicht.an", true) ? Quickshell.screens : []
        Fuehler {
            rand: "oben"
            name: "uebersicht"
        }
    }
    Variants {
        model: Einstellungen.wert("raender.links", true) ? Quickshell.screens : []
        Fuehler {
            rand: "links"
            name: "randlinks"
        }
    }
    Variants {
        model: Einstellungen.wert("raender.rechts", true) ? Quickshell.screens : []
        Fuehler {
            rand: "rechts"
            name: "randrechts"
        }
    }
    Variants {
        model: Einstellungen.wert("raender.ecke", true) && Einstellungen.wert("schnellzugriff.an", true) ? Quickshell.screens : []
        Fuehler {
            rand: Einstellungen.wert("schnellzugriff.seite", "rechts") === "links" ? "obenlinks" : "obenrechts"
            name: "schnellzugriff"
        }
    }
    // Heiße Ecken unten links/rechts (und wahlweise oben links), dazu die Fensterübersicht.
    Ecken {}
    LazyLoader {
        active: Einstellungen.wert("widgets.an", true) && Einstellungen.wert("widgets.liste", []).length > 0
        Widgets {}
    }
    LazyLoader {
        active: Flaechen.offen === "einstellungen"
        Einstellungsfenster {}
    }
    LazyLoader {
        active: Einstellungen.wert("anzeige.an", true)
        Anzeige {}
    }
    Einblendungen {}
    Sperre {}
    Polkit {}
    Terminal {}
}
