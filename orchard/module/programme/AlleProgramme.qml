import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.dock
import "../suche/Treffer.js" as Treffer

// Alle Programme als großes Gitter, zum Scrollen oder seitenweise. Rechtsklick: ans Dock heften oder ausblenden.
Klappe {
    id: fenster

    readonly property int kachel: Math.max(84, Math.min(160, Einstellungen.wert("programme.groesse", 112)))
    readonly property var gruppen: [
        { id: "", de: "Alle", en: "All", k: [] },
        { id: "netz", de: "Internet", en: "Internet", k: ["Network", "WebBrowser", "Email", "Chat"] },
        { id: "buero", de: "Büro", en: "Office", k: ["Office"] },
        { id: "medien", de: "Medien", en: "Media", k: ["AudioVideo", "Audio", "Video"] },
        { id: "grafik", de: "Grafik", en: "Graphics", k: ["Graphics"] },
        { id: "code", de: "Entwicklung", en: "Development", k: ["Development"] },
        { id: "spiele", de: "Spiele", en: "Games", k: ["Game"] },
        { id: "system", de: "System", en: "System", k: ["System", "Settings", "Utility"] }
    ]
    readonly property var versteckt: Einstellungen.wert("programme.versteckt", [])
    readonly property var sichtbareGruppen: gruppen.filter(g => g.id === "" || Programme.alle.some(p => passt(p, g)))
    property string gruppe: ""
    readonly property var liste: {
        const frage = feld.text.trim();
        if (frage !== "")
            return Treffer.programme(Programme.alle, frage, 60, Einstellungen.wert("suche.genutzt", {}));
        const g = gruppen.find(x => x.id === gruppe);
        return Programme.alle.filter(p => p.id !== "orchard-programme" && versteckt.indexOf(p.id) < 0 && (gruppe === "" || passt(p, g)));
    }

    name: "programme"
    lage: "mitte"
    schleier: true
    readonly property bool seitenweise: Einstellungen.wert("programme.ansicht", "scrollen") === "seiten"
    readonly property int proReihe: Math.max(1, Math.floor((Math.min(1160, width * 0.82) - 40) / kachel))
    breite: proReihe * kachel + 40
    // So hoch wie nötig; beim Tippen bleibt die Höhe stehen, damit nichts springt.
    hoehe: {
        const oben = 146 + (seitenweise ? 26 : 0);
        const reihen = Math.max(2, Math.ceil(Programme.alle.length / proReihe));
        const platz = Math.min(780, height * 0.8) - oben;
        // Seiten zeigen nur ganze Reihen.
        return oben + (seitenweise ? Math.min(reihen, Math.max(1, Math.floor(platz / kachel))) * kachel : Math.min(reihen * kachel, platz));
    }

    function passt(p, g) {
        return (p.categories ?? []).some(k => g.k.indexOf(k) >= 0);
    }
    function nimm(p) {
        if (!p)
            return;
        Flaechen.schliesse();
        Programme.starteGezaehlt(p);
    }
    onGeoeffnet: {
        feld.text = "";
        gruppe = "";
        menue.programm = null;
        gitter.nachVorn();
        feld.feld.forceActiveFocus();
    }
    onListeChanged: gitter.nachVorn()

    Suchfeld {
        id: feld
        anchors.horizontalCenter: parent.horizontalCenter
        y: 20
        width: Math.min(460, parent.width - 40)
        height: 44
        groesse: Optik.gross + 2
        hinweis: Sprache.t("Programme suchen", "Search apps")
        onAngenommen: fenster.nimm(fenster.liste[gitter.auswahl])
        feld.Keys.onPressed: e => {
            if (e.key === Qt.Key_Down)
                gitter.gehe(gitter.spalten);
            else if (e.key === Qt.Key_Up)
                gitter.gehe(-gitter.spalten);
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right && feld.text === "")
                gitter.gehe(1);
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left && feld.text === "")
                gitter.gehe(-1);
            else if (e.key === Qt.Key_PageDown)
                gitter.blaettere(1);
            else if (e.key === Qt.Key_PageUp)
                gitter.blaettere(-1);
            else
                return;
            e.accepted = true;
        }
    }
    Row {
        id: reihe
        anchors {
            top: feld.bottom
            topMargin: 14
            horizontalCenter: parent.horizontalCenter
        }
        visible: feld.text === ""
        height: visible ? 32 : 0
        spacing: 6
        Repeater {
            model: fenster.sichtbareGruppen
            Knopf {
                required property var modelData
                height: 32
                radius: 16
                flach: true
                text: Sprache.t(modelData.de, modelData.en)
                aktiv: fenster.gruppe === modelData.id
                onGedrueckt: fenster.gruppe = modelData.id
            }
        }
    }
    Programmgitter {
        id: gitter
        anchors {
            top: reihe.bottom
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            topMargin: 12
            bottomMargin: 12
            leftMargin: 20
            rightMargin: 20
        }
        liste: fenster.liste
        kachel: fenster.kachel
        symbol: Math.max(28, Math.min(fenster.kachel - 44, Einstellungen.wert("programme.symbolGroesse", 60)))
        seitenweise: fenster.seitenweise
        auf: fenster.offen ? fenster.auf : 1
        onGewaehlt: p => fenster.nimm(p)
        onMenueGewuenscht: (p, x, y) => menue.zeige(p, mapToItem(menue.parent, x, y))
    }
    Schrift {
        anchors.centerIn: gitter
        visible: fenster.liste.length === 0
        leise: true
        text: Sprache.t("Nichts gefunden.", "Nothing found.")
    }
    MouseArea {
        anchors.fill: parent
        visible: menue.visible
        acceptedButtons: Qt.AllButtons
        onPressed: menue.programm = null
    }
    Item {
        id: menue
        property var programm: null
        readonly property bool fest: programm !== null && Einstellungen.wert("dock.angeheftet", []).indexOf(programm.id) >= 0
        readonly property bool weg: programm !== null && fenster.versteckt.indexOf(programm.id) >= 0
        visible: programm !== null
        width: 220
        height: eintraege.implicitHeight + 16
        function zeige(p, ort) {
            programm = p;
            x = Math.max(10, Math.min(ort.x, parent.width - width - 10));
            y = Math.max(10, Math.min(ort.y, parent.height - height - 10));
        }
        function schalte(pfad) {
            const id = programm.id, l = Einstellungen.wert(pfad, []);
            Einstellungen.setze(pfad, l.indexOf(id) >= 0 ? l.filter(x => x !== id) : l.concat([id]));
            programm = null;
        }
        Flaeche {
            anchors.fill: parent
            radius: Math.min(Optik.rundung, 22)
            // Glas auf Glas: etwas dichter, damit die Kacheln darunter nicht stören.
            deckung: Math.max(0.82, Optik.deckung)
            ortX: (fenster.width - fenster.breite) / 2 + menue.x
            ortY: (fenster.height - fenster.hoehe) / 2 + menue.y
            schirmB: fenster.width
            schirmH: fenster.height
        }
        Column {
            id: eintraege
            x: 8
            y: 8
            spacing: 2
            width: parent.width - 16
            MenueZeile {
                width: parent.width
                symbol: "open_in_new"
                text: Sprache.t("Öffnen", "Open")
                onGedrueckt: {
                    const p = menue.programm;
                    menue.programm = null;
                    fenster.nimm(p);
                }
            }
            MenueZeile {
                width: parent.width
                symbol: "keep"
                text: menue.fest ? Sprache.t("Vom Dock lösen", "Remove from dock") : Sprache.t("Ans Dock heften", "Pin to dock")
                onGedrueckt: menue.schalte("dock.angeheftet")
            }
            MenueZeile {
                width: parent.width
                symbol: menue.weg ? "visibility" : "visibility_off"
                text: menue.weg ? Sprache.t("Wieder zeigen", "Show again") : Sprache.t("Ausblenden", "Hide")
                onGedrueckt: menue.schalte("programme.versteckt")
            }
        }
    }
}
