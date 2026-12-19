import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "Treffer.js" as Treffer

// Suche: Programme, offene Fenster, Rechnen, Befehle (>), Emojis (:), Dateien, Websuche.
Klappe {
    id: fenster

    name: "suche"
    lage: "oben"
    obenFrei: Math.round(height * 0.18)
    breite: 620
    hoehe: 64 + (liste.count > 0 ? Math.min(liste.contentHeight + 14, 460) : 0)

    property string text: feld.text
    property var dateien: []
    property var emojis: []
    readonly property var treffer: {
        const t = text.trim();
        const max = Math.max(3, Math.min(20, Einstellungen.wert("suche.treffer", 8)));
        if (t.startsWith(">")) {
            const b = t.slice(1).trim();
            return b === "" ? [] : [{ art: "befehl", titel: b, zeile: Sprache.t("Befehl ausführen", "Run command"), symbol: "terminal", wert: b }];
        }
        if (t.startsWith(":") && Einstellungen.wert("suche.emojis", true))
            return Treffer.emojis(emojis, t.slice(1), 40).map(e => ({ art: "emoji", titel: e.n, zeile: Sprache.t("In die Zwischenablage", "Copy"), zeichen: e.z, wert: e.z }));
        const l = [];
        if (t !== "") {
            const r = Einstellungen.wert("suche.rechnen", true) ? Treffer.rechne(t) : null;
            if (r !== null) {
                const s = r.toLocaleString(Sprache.gebiet, "f", Treffer.stellen(r));
                l.push({ art: "rechnen", titel: s, zeile: Sprache.t("Ergebnis kopieren", "Copy result"), symbol: "calculate", wert: s.replace(/[.,](?=\d{3}\b)/g, "") });
            }
        }
        for (const p of Treffer.programme(Programme.alle, t, max, Einstellungen.wert("suche.genutzt", {})))
            l.push({ art: "programm", titel: p.name, zeile: p.genericName || p.comment, bild: Programme.symbol(p), wert: p });
        if (t !== "") {
            for (const f of Programme.fenster.filter(f => Treffer.passt(f.title, t)).slice(0, 4))
                l.push({ art: "fenster", titel: f.title, zeile: Sprache.t("Offenes Fenster", "Open window"), bild: Programme.symbol(Programme.eintrag(f.appId), f.appId), wert: f });
            for (const d of dateien)
                l.push({ art: "datei", titel: d.split("/").pop(), zeile: d.replace(Quickshell.env("HOME"), "~"), symbol: "description", wert: d });
            l.push({ art: "web", titel: t, zeile: Sprache.t("Im Internet suchen", "Search the web"), symbol: "travel_explore", wert: t });
        }
        return l;
    }

    // Geleert wird erst, wenn die Suche ganz zu ist; sonst rechnet sie bei jedem Fenstertitel weiter.
    onVisibleChanged: if (!visible)
        feld.text = ""
    onGeoeffnet: {
        feld.text = "";
        dateien = [];
        liste.currentIndex = 0;
        feld.feld.forceActiveFocus();
    }
    // Nach jeder Eingabe steht der beste Treffer oben und ist gewählt. Nachgeladene Dateien
    // ändern die Auswahl nicht, sie kommen weiter unten dazu.
    property bool neuGetippt: false
    onTrefferChanged: if (neuGetippt) {
        neuGetippt = false;
        Qt.callLater(() => {
            liste.currentIndex = 0;
            liste.positionViewAtBeginning();
        });
    }
    property point zuletzt: Qt.point(-1, -1)
    onTextChanged: {
        neuGetippt = true;
        zuletzt = Qt.point(-1, -1);
        dateien = [];
        const t = text.trim();
        if (t.startsWith(":") && emojis.length === 0)
            emojiDatei.path = Quickshell.shellPath("texte/emojis.txt");
        if (Einstellungen.wert("suche.dateien", true) && t.length >= 3 && !/^[>:]/.test(t))
            verzug.restart();
        else
            verzug.stop();
    }

    function nimm(i) {
        const t = treffer[i];
        if (!t)
            return;
        Flaechen.schliesse();
        switch (t.art) {
        case "programm": {
            const g = Object.assign({}, Einstellungen.wert("suche.genutzt", {}));
            g[t.wert.id] = (g[t.wert.id] || 0) + 1;
            Einstellungen.setze("suche.genutzt", g);
            Programme.starte(t.wert);
            break;
        }
        case "fenster":
            t.wert.activate();
            break;
        case "datei":
            Quickshell.execDetached(["xdg-open", t.wert]);
            break;
        case "web":
            Quickshell.execDetached(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(t.wert)]);
            break;
        case "befehl":
            Quickshell.execDetached(["sh", "-c", t.wert]);
            break;
        default:
            Quickshell.execDetached(["wl-copy", "--", t.wert]);
        }
    }

    FileView {
        id: emojiDatei
        printErrors: false
        onLoaded: fenster.emojis = Treffer.liesEmojis(text())
    }
    Timer {
        id: verzug
        interval: 160
        onTriggered: {
            finden.running = false;
            finden.frage = fenster.text.trim();
            finden.running = true;
        }
    }
    Process {
        id: finden
        property string frage: ""
        // Der Suchtext kommt als eigenes Argument, nie in eine Shell-Zeile. Versteckte Ordner bleiben draußen.
        command: ["timeout", "3", "find", Quickshell.env("HOME"), "-maxdepth", "6", "-name", ".*", "-prune", "-o", "-name", "node_modules", "-prune", "-o", "-iname", "*" + frage.replace(/[\\*?\[\]]/g, "\\$&") + "*", "-print"]
        stdout: SplitParser {
            onRead: zeile => {
                if (finden.frage !== fenster.text.trim())
                    return;
                if (fenster.dateien.length < 6)
                    fenster.dateien = fenster.dateien.concat([zeile]);
                else
                    finden.running = false;
            }
        }
    }

    Suchfeld {
        id: feld
        x: 12
        y: 12
        width: parent.width - 24
        height: 40
        groesse: Optik.gross + 5
        hinweis: Sprache.t("Suchen, rechnen, starten …", "Search, calculate, launch …")
        onAngenommen: fenster.nimm(liste.currentIndex)
        feld.Keys.onPressed: e => {
            const ab = e.key === Qt.Key_Down || e.key === Qt.Key_Tab || (e.key === Qt.Key_J && e.modifiers & Qt.ControlModifier);
            const auf = e.key === Qt.Key_Up || e.key === Qt.Key_Backtab || (e.key === Qt.Key_K && e.modifiers & Qt.ControlModifier);
            if (!ab && !auf || liste.count === 0)
                return;
            liste.currentIndex = (liste.currentIndex + (ab ? 1 : -1) + liste.count) % liste.count;
            e.accepted = true;
        }
    }
    ListView {
        id: liste
        anchors {
            top: feld.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 12
            rightMargin: 12
            bottomMargin: 8
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
            values: fenster.treffer
        }
        highlightMoveDuration: Bewegung.effekt
        highlightResizeDuration: 0
        highlight: Rectangle {
            radius: 10
            color: Qt.alpha(Optik.akzent, 0.32)
        }
        delegate: Item {
            id: zeile
            required property var modelData
            required property int index
            width: liste.width
            height: 46
            Accessible.role: Accessible.ListItem
            Accessible.name: modelData.titel
            Item {
                id: vorn
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                width: 32
                height: 32
                Image {
                    anchors.fill: parent
                    visible: !!zeile.modelData.bild
                    source: zeile.modelData.bild ?? ""
                    sourceSize: Qt.size(64, 64)
                    asynchronous: true
                }
                Symbol {
                    anchors.centerIn: parent
                    visible: !!zeile.modelData.symbol
                    name: zeile.modelData.symbol ?? ""
                    groesse: 24
                }
                Text {
                    anchors.centerIn: parent
                    visible: !!zeile.modelData.zeichen
                    text: zeile.modelData.zeichen ?? ""
                    font.pixelSize: 24
                }
            }
            Column {
                anchors {
                    left: vorn.right
                    right: parent.right
                    leftMargin: 11
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                Schrift {
                    width: parent.width
                    text: zeile.modelData.titel
                    groesse: Optik.gross + 1
                }
                Schrift {
                    width: parent.width
                    visible: text !== ""
                    text: zeile.modelData.zeile ?? ""
                    leise: true
                    groesse: Optik.klein
                    elide: Text.ElideMiddle
                }
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                // Nur echte Bewegung wählt aus, nicht eine Liste, die unter der ruhenden Maus aufgeht.
                onPositionChanged: e => {
                    const p = mapToItem(null, e.x, e.y);
                    const z = fenster.zuletzt;
                    if (z.x >= 0 && (z.x !== p.x || z.y !== p.y))
                        liste.currentIndex = zeile.index;
                    fenster.zuletzt = p;
                }
                onClicked: fenster.nimm(zeile.index)
            }
        }
    }
}
