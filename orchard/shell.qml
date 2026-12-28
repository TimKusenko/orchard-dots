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
import qs.module.eingabe
import qs.module.kreis
import qs.module.musik
import qs.module.uhr

// Jede Fläche hängt an ihrem Schalter: aus heißt, sie wird gar nicht geladen.
ShellRoot {
    // Diese Dienste arbeiten nur im Hintergrund; hier werden sie geladen.
    readonly property var hypr: Hypr
    readonly property var login: Login
    readonly property var akku: Akku // warnt auch ohne Leiste
    readonly property bool klangregler: Klangregler.an // lädt den Dienst; ist er an, startet er den Filter
    readonly property var aktualisierung: Aktualisierung // sucht auch ohne Leiste
    readonly property var wecker: Wecker // Wecker, Timer und Kalender-Erinnerungen klingeln auch ohne offene Uhr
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
    // Wellen am Bildschirmrand im Takt der Musik: nur geladen, solange Musik spielt (Einstellung bewegung.musikWelle).
    LazyLoader {
        active: Einstellungen.wert("bewegung.musikWelle", true) === true && Spektrum.spielt
        RandWelle {}
    }
    component Teil: LazyLoader {
        id: teil
        property string name
        property bool an: true
        // Beim Öffnen laden; nach dem Schließen bleibt die Fläche noch kurz (schnelles Wiederöffnen),
        // dann wird sie mit ihrem Fenster freigegeben (Einstellung leistung.freigeben, 0 = behalten).
        property bool gebraucht: false
        active: an && gebraucht
        readonly property int freigeben: Einstellungen.wert("leistung.freigeben", 30)
        property Timer frei: Timer {
            interval: Math.max(1, teil.freigeben) * 1000
            running: teil.gebraucht && teil.freigeben > 0 && Flaechen.offen !== teil.name && !(teil.item?.beschaeftigt ?? false)
            onTriggered: teil.gebraucht = false
        }
    }
    Connections {
        target: Flaechen
        function onOffenChanged() {
            for (const t of [suche, schnell, bilder, aus, uebersicht, programme, links, rechts, assistent, eingabe, kreis, zentrale])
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
        id: eingabe
        name: "eingabe"
        an: Einstellungen.wert("assistent.an", true) && Einstellungen.wert("eingabe.an", true)
        Eingabe {}
    }
    Teil {
        id: kreis
        name: "kreis"
        an: Einstellungen.wert("assistent.an", true) && Einstellungen.wert("kreis.an", true)
        Kreis {}
    }
    Teil {
        id: zentrale
        name: "mitteilungen"
        Zentrale {}
    }
    // Ränder und heiße Ecken: Maus hinfahren genügt, kein Klick. Ein Fenster je Bildschirm für alle Fühler.
    Ecken {
        id: heisseEcken
    }
    Variants {
        model: Quickshell.screens
        Raender {
            ecken: heisseEcken
        }
    }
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
    // Klingelt ein Wecker oder Timer: großer Hinweis über allem (in der Sperre zeigt ihn die Sperre selbst).
    LazyLoader {
        active: Wecker.klingelt.length > 0 && !Flaechen.gesperrt
        KlingelFenster {}
    }
    Sperre {}
    Polkit {}
    Terminal {}
}
