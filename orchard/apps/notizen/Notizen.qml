import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "Zeilen.js" as Zeilen
import "Schreiben.js" as Schreiben

// Notizen wie ein Notizbuch: links Ordner und Schlagwörter, daneben die Liste, rechts die Notiz.
// Geschrieben wird immer; Markdown-Zeichen sind nur leise gefärbt, Kästchen lassen sich direkt abhaken.
// Die erste Zeile einer neuen Notiz wird ihr Name. Speichert von selbst, kurz nach dem Tippen.
FocusScope {
    id: wurzel

    property string argument: ""
    // Leer oder die alte Vorgabe heißt: „Notizen" im Dokumente-Ordner (bin/orchard-ordner, deutsch zuerst);
    // welcher Ordner das ist, sagt orchard-notizen beim Lesen (wurzelPfad).
    readonly property string ordner: {
        const o = String(Einstellungen.wert("notizen.ordner", "")).trim();
        if (o === "" || o === "~/Documents/Notizen")
            return "";
        return o.startsWith("~/") ? Quickshell.env("HOME") + o.slice(1) : o;
    }
    property string wurzelPfad: ordner
    readonly property string kurzPfad: wurzelPfad.replace(Quickshell.env("HOME") || "\u0000", "~")
    readonly property var angeheftet: Einstellungen.wert("notizen.angeheftet", [])
    property var alle: []
    property var ordnerListe: []
    property bool geladen: false
    property bool fehlt: false
    property string filter: "" // Unterordner
    property string schlagwort: ""
    property var treffer: null // Volltextsuche: pfad → Stelle
    property string offen: "" // relativer Pfad der offenen Notiz
    property bool lesemodus: false // Strg+E: nur gesetzt lesen
    readonly property bool schreibt: offen !== "" && !lesemodus && !datei.nurLesen
    readonly property bool breit: width >= 980 // Platz für die Ordnerleiste
    property bool geaendert: false
    property string meldung: ""
    readonly property var gezeigt: {
        const f = suche.text.trim().toLowerCase();
        const l = alle.filter(n => (filter === "" || n.ordner === filter || n.ordner.startsWith(filter + "/")) && (schlagwort === "" || (n.tags ?? []).indexOf(schlagwort) >= 0) && (f === "" || n.titel.toLowerCase().includes(f) || treffer !== null && treffer[n.pfad] !== undefined));
        return l.map(n => Object.assign({ gruppe: angeheftet.indexOf(n.pfad) >= 0 ? "a" : "b" }, n)).sort((a, b) => a.gruppe.localeCompare(b.gruppe) || b.zeit - a.zeit);
    }
    readonly property var notiz: alle.find(n => n.pfad === offen) ?? null
    // Neue Notizen heißen, wie ihre erste Zeile – schon beim Tippen, umbenannt wird beim Verlassen.
    function titelVon(n) {
        if (n && n.pfad === offen && Schreiben.autoName(n.titel))
            return Schreiben.titelAus(flaeche.text) || n.titel;
        return n?.titel ?? "";
    }
    readonly property string titelText: notiz ? titelVon(notiz) : ""
    readonly property bool titelLeer: notiz !== null && Schreiben.autoName(notiz.titel) && Schreiben.titelAus(flaeche.text) === ""
    readonly property string filterName: schlagwort !== "" ? "#" + schlagwort : filter !== "" ? filter.split("/").pop() : Sprache.t("Notizen", "Notes")

    focus: true
    Component.onCompleted: lies()
    onOrdnerChanged: {
        schliesse();
        lies();
    }

    function ganz(rel) {
        return wurzelPfad.replace(/\/$/, "") + "/" + rel;
    }
    function lies() {
        liste.rufe(["orchard-notizen", "liste", "-"], JSON.stringify({ ordner: ordner }));
    }
    function oeffne(rel) {
        if (rel === offen)
            return;
        verlasse();
        offen = rel;
        lesemodus = false;
        geaendert = false;
        const t = datei.oeffne(ganz(rel));
        flaeche.text = t;
        geaendert = false;
        if (t.trim() === "")
            Qt.callLater(() => flaeche.forceActiveFocus());
    }
    // Vor jedem Wechsel: speichern; eine neue Notiz bekommt den Namen ihrer ersten Zeile,
    // eine leer gebliebene neue Notiz kommt in den Papierkorb.
    function verlasse() {
        if (offen === "")
            return;
        const n = notiz, t = flaeche.text, rel = offen;
        sofort();
        if (!n || !Schreiben.autoName(n.titel) || datei.nurLesen || geaendert)
            return;
        const name = Schreiben.titelAus(t);
        if (t.trim() === "") {
            still.warte = still.warte.concat([rel]);
            still.rufe(["orchard-notizen", "papierkorb", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        } else if (name !== "" && name !== n.titel) {
            still.warte = still.warte.concat([rel]);
            still.rufe(["orchard-notizen", "benenne", "-"], JSON.stringify({ ordner: ordner, pfad: rel, titel: name }));
        }
    }
    function schliesse() {
        verlasse();
        offen = "";
        datei.schliesse();
        flaeche.text = "";
        geaendert = false;
    }
    // Ausstehendes sofort speichern (Wechsel, Schließen).
    // Beim Tippen: speichern, außer bei einem Konflikt (dann entscheidet der Banner).
    function speichereJetzt() {
        if (geaendert && offen !== "" && datei.speichere(flaeche.text, false)) {
            geaendert = false;
            merkeStand();
        }
    }
    // Beim Verlassen der Notiz (Wechsel, neu, umbenennen, schließen): nie etwas verwerfen.
    function sofort() {
        speichern.stop();
        if (!geaendert || offen === "")
            return;
        speichereJetzt();
        if (geaendert && (datei.konflikt || datei.nurLesen)) {
            // Wechsel, neue Notiz, Umbenennen oder Schließen mitten im Konflikt: die eigene Fassung
            // nicht verwerfen, sondern als Kopie daneben legen.
            const p = datei.sichereKopie(flaeche.text, Sprache.t("Konflikt", "conflict"));
            if (p !== "") {
                geaendert = false;
                melde(Sprache.t("Deine Fassung liegt als Kopie daneben", "Your version was saved as a copy next to it"));
                lies();
            }
        }
    }
    function merkeStand() {
        // Liste ohne neues Einlesen auffrischen: Zeit und Anfang der offenen Notiz
        const i = alle.findIndex(n => n.pfad === offen);
        if (i < 0)
            return;
        const l = alle.slice(), t = flaeche.text;
        l[i] = Object.assign({}, l[i], { zeit: Math.floor(Date.now() / 1000), anfang: Schreiben.vorschau(t, titelVon(l[i])), offen: (t.match(/^\s*[-*+]\s+\[ \]/gm) || []).length, fertig: (t.match(/^\s*[-*+]\s+\[[xX]\]/gm) || []).length });
        alle = l;
    }
    // Neue Notiz: der Cursor steht gleich im Text, die erste Zeile wird der Name (wie im Notizbuch).
    function neu() {
        verlasse();
        schlagwort = "";
        rufe.weiter = o => {
            wurzel.offen = "";
            wurzel.alle = wurzel.alle.concat([{ pfad: o.pfad, titel: o.pfad.split("/").pop().replace(/\.md$/, ""), ordner: o.pfad.indexOf("/") >= 0 ? o.pfad.slice(0, o.pfad.lastIndexOf("/")) : "", anfang: "", zeit: Math.floor(Date.now() / 1000), offen: 0, fertig: 0, tags: [] }]);
            wurzel.oeffne(o.pfad);
            flaeche.forceActiveFocus();
            lies();
        };
        rufe.rufe(["orchard-notizen", "neu", "-"], JSON.stringify({ ordner: ordner, unter: filter }));
    }
    function umbenennen(name) {
        umbenenneDatei(offen, name);
    }
    // Pfad in Anheften und offener Notiz nachziehen, wenn eine Datei umzieht
    function umgezogen(alt, neu) {
        if (angeheftet.indexOf(alt) >= 0)
            Einstellungen.setze("notizen.angeheftet", angeheftet.map(x => x === alt ? neu : x));
        if (offen === alt) {
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(neu));
        } else
            lies();
    }
    function umbenenneDatei(rel, name) {
        const n = alle.find(x => x.pfad === rel);
        if (rel === "" || name.trim() === "" || !n || name === n.titel)
            return;
        if (rel === offen)
            sofort();
        rufe.weiter = o => wurzel.umgezogen(rel, o.pfad);
        rufe.rufe(["orchard-notizen", "benenne", "-"], JSON.stringify({ ordner: ordner, pfad: rel, titel: name }));
    }
    function fragUmbenennen(rel) {
        const n = alle.find(x => x.pfad === rel);
        if (n)
            eingabe.frage(Sprache.t("Notiz umbenennen", "Rename note"), titelVon(n), Sprache.t("Umbenennen", "Rename"), name => wurzel.umbenenneDatei(rel, name));
    }
    function dupliziere(rel) {
        if (rel === offen)
            sofort();
        rufe.weiter = o => {
            lies();
            Qt.callLater(() => wurzel.oeffne(o.pfad));
        };
        rufe.rufe(["orchard-notizen", "dupliziere", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
    }
    function verschiebe(rel, nach) {
        if (rel === offen)
            sofort();
        rufe.weiter = o => {
            wurzel.umgezogen(rel, o.pfad);
            wurzel.melde(Sprache.t("Verschoben nach „%1“", "Moved to “%1”").arg(nach === "" ? Sprache.t("Notizen", "Notes") : nach));
        };
        rufe.rufe(["orchard-notizen", "verschiebe", "-"], JSON.stringify({ ordner: ordner, pfad: rel, nach: nach }));
    }
    function neuerOrdner(dann) {
        eingabe.frage(Sprache.t("Neuer Ordner", "New folder"), "", Sprache.t("Anlegen", "Create"), name => {
            rufe.weiter = o => {
                lies();
                if (dann)
                    dann(o.ordner);
                else {
                    wurzel.schlagwort = "";
                    wurzel.filter = o.ordner;
                }
            };
            rufe.rufe(["orchard-notizen", "neuer_ordner", "-"], JSON.stringify({ ordner: ordner, name: name }));
        });
    }
    function kopiereText(rel) {
        if (rel === offen)
            sofort();
        Quickshell.execDetached(["sh", "-c", 'exec wl-copy --type text/plain <"$1"', "sh", ganz(rel)]);
        melde(Sprache.t("Text kopiert", "Text copied"));
    }
    // Menü „In Ordner verschieben“: an derselben Stelle wie das Menü davor
    function ordnerMenue(n, x, y) {
        const l = [{ symbol: "home", text: Sprache.t("Oberste Ebene", "Top level"), aus: n.ordner === "", tun: () => wurzel.verschiebe(n.pfad, "") }];
        for (const o of ordnerListe)
            l.push({ symbol: "folder", text: o, aus: n.ordner === o, tun: () => wurzel.verschiebe(n.pfad, o) });
        l.push(null, { symbol: "create_new_folder", text: Sprache.t("Neuer Ordner …", "New folder …"), tun: () => wurzel.neuerOrdner(o => wurzel.verschiebe(n.pfad, o)) });
        Qt.callLater(() => menue.zeige(x, y, l, 260));
    }
    function notizMenue(n, x, y) {
        menue.zeige(x, y, [
            { symbol: "push_pin", text: angeheftet.indexOf(n.pfad) >= 0 ? Sprache.t("Loslösen", "Unpin") : Sprache.t("Anheften", "Pin"), tun: () => wurzel.anheften(n.pfad) },
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), aus: datei.nurLesen && n.pfad === offen, tun: () => wurzel.fragUmbenennen(n.pfad) },
            { symbol: "content_copy", text: Sprache.t("Duplizieren", "Duplicate"), tun: () => wurzel.dupliziere(n.pfad) },
            { symbol: "drive_file_move", text: Sprache.t("In Ordner verschieben …", "Move to folder …"), tun: () => wurzel.ordnerMenue(n, x, y) },
            null,
            { symbol: "assignment", text: Sprache.t("Text kopieren", "Copy text"), tun: () => wurzel.kopiereText(n.pfad) },
            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(n.pfad)]) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(n.pfad) }
        ], 260);
    }
    // Formatknöpfe: ändern nur die betroffene Stelle, damit Rückgängig (Strg+Z) erhalten bleibt
    function ersetze(von, bis, neu) {
        if (bis > von)
            flaeche.remove(von, bis);
        if (neu !== "")
            flaeche.insert(von, neu);
    }
    function formatZeile(art) {
        if (!schreibt)
            return;
        const r = Schreiben.zeilenArt(flaeche.text, flaeche.cursorPosition, art);
        ersetze(r.von, r.bis, r.neu);
        flaeche.forceActiveFocus();
        flaeche.cursorPosition = r.von + r.neu.length;
    }
    function formatFett() {
        if (!schreibt)
            return;
        const r = Schreiben.fett(flaeche.text, flaeche.selectionStart, flaeche.selectionEnd);
        ersetze(r.von, r.bis, r.neu);
        flaeche.forceActiveFocus();
        flaeche.select(r.auswahlVon, r.auswahlBis);
    }
    function haken(stelle, an) {
        if (!schreibt)
            return;
        Klang.spiele(an ? "aus" : "an");
        ersetze(stelle, stelle + 1, an ? " " : "x");
    }
    function folge(z) {
        if (z.startsWith("notiz:")) {
            const name = decodeURIComponent(z.slice(6)).toLowerCase();
            const n = alle.find(x => x.titel.toLowerCase() === name || x.pfad.toLowerCase() === name || x.pfad.toLowerCase() === name + ".md");
            if (n)
                oeffne(n.pfad);
            else
                melde(Sprache.t("Keine Notiz „%1“", "No note “%1”").arg(decodeURIComponent(z.slice(6))));
        } else {
            const u = decodeURIComponent(z);
            if (/^https?:\/\//i.test(u))
                Qt.openUrlExternally(u);
        }
    }
    function anheften(rel) {
        Einstellungen.setze("notizen.angeheftet", angeheftet.indexOf(rel) >= 0 ? angeheftet.filter(x => x !== rel) : angeheftet.concat([rel]));
    }
    function wegwerfen(rel) {
        const n = alle.find(x => x.pfad === rel);
        rueckfrage.frage(Sprache.t("In den Papierkorb?", "Move to trash?"), "„" + (n?.titel ?? rel) + "“", Sprache.t("Papierkorb", "Trash"), true, () => {
            if (rel === offen) {
                sofort();
                offen = "";
                datei.schliesse();
                flaeche.text = "";
            }
            rufe.weiter = () => {
                Einstellungen.setze("notizen.angeheftet", angeheftet.filter(x => x !== rel));
                lies();
            };
            rufe.rufe(["orchard-notizen", "papierkorb", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        });
    }
    // Konflikt: keine Fassung geht verloren, die jeweils andere landet als Kopie daneben.
    function behalteMeine() {
        const draussen = datei.aufPlatte();
        rufe.weiter = () => {
            if (datei.speichere(flaeche.text, true))
                geaendert = false;
            lies();
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: offen, text: draussen }));
    }
    function nimmDraussen() {
        const meine = flaeche.text, rel = offen;
        rufe.weiter = () => {
            geaendert = false;
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(rel));
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: rel, text: meine }));
    }
    function ordnerWaehlen() {
        ordnerFrage.auf();
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }

    Timer {
        id: weg
        interval: 6000
        onTriggered: wurzel.meldung = ""
    }
    Timer {
        id: speichern
        interval: 700
        onTriggered: wurzel.speichereJetzt()
    }
    Timer {
        id: volltext
        interval: 250
        onTriggered: {
            if (suche.text.trim() === "")
                wurzel.treffer = null;
            else
                sucher.rufe(["orchard-notizen", "suche", "-"], JSON.stringify({ ordner: wurzel.ordner, text: suche.text }));
        }
    }
    Datei {
        id: datei
        onVonAussen: t => {
            if (wurzel.geaendert)
                datei.konflikt = true;
            else {
                datei.basis = datei.draussen;
                datei.konflikt = false;
                const c = flaeche.cursorPosition;
                flaeche.text = t;
                flaeche.cursorPosition = Math.min(c, t.length);
                wurzel.geaendert = false;
            }
        }
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive)
                wurzel.lies(); // draußen angelegte Notizen tauchen auf, ohne ständiges Nachsehen
            else
                wurzel.speichereJetzt();
        }
    }
    Ruf {
        id: liste
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                wurzel.alle = neu;
                wurzel.ordnerListe = o.ordner ?? [];
                wurzel.fehlt = o.fehlt === true;
                if (o.wurzel)
                    wurzel.wurzelPfad = o.wurzel;
                wurzel.geladen = true;
                neu = [];
                if (wurzel.argument !== "") {
                    const a = wurzel.argument;
                    wurzel.argument = "";
                    const n = wurzel.alle.find(x => wurzel.ganz(x.pfad) === a || x.pfad === a);
                    if (n)
                        wurzel.oeffne(n.pfad);
                } else if (wurzel.offen === "" && wurzel.gezeigt.length > 0 && !wurzel.schreibt)
                    wurzel.oeffne(wurzel.gezeigt[0].pfad);
            }
        }
        onFertig: (code, m) => {
            neu = [];
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: sucher
        onZeile: o => {
            const t = {};
            for (const x of o.treffer ?? [])
                t[x.pfad] = x.stelle;
            wurzel.treffer = t;
        }
    }
    // Stilles Umbenennen/Wegräumen neuer Notizen beim Verlassen (eigener Ruf, damit nichts durcheinanderkommt)
    Ruf {
        id: still
        reihe: true
        property var warte: []
        onZeile: o => {
            const alt = warte[0];
            warte = warte.slice(1);
            if (o.pfad && alt && wurzel.angeheftet.indexOf(alt) >= 0)
                Einstellungen.setze("notizen.angeheftet", wurzel.angeheftet.map(x => x === alt ? o.pfad : x));
            if (o.ok && alt)
                Einstellungen.setze("notizen.angeheftet", wurzel.angeheftet.filter(x => x !== alt));
        }
        onFertig: code => {
            if (code !== 0)
                warte = warte.slice(1);
            Qt.callLater(wurzel.lies);
        }
    }
    Ruf {
        id: rufe
        reihe: true
        property var weiter: null
        onZeile: o => {
            const w = weiter;
            weiter = null;
            if (w)
                w(o);
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                weiter = null;
                wurzel.melde(m);
            }
        }
    }

    Keys.onPressed: e => {
        const strg = e.modifiers & Qt.ControlModifier;
        if (strg && e.key === Qt.Key_N)
            neu();
        else if (strg && e.key === Qt.Key_F)
            suche.feld.forceActiveFocus();
        else if (strg && e.key === Qt.Key_E && offen !== "")
            lesemodus = !lesemodus;
        else if (strg && e.key === Qt.Key_S)
            speichereJetzt();
        else if (strg && e.key === Qt.Key_B)
            formatFett();
        else if (strg && (e.modifiers & Qt.ShiftModifier) && e.key === Qt.Key_L)
            formatZeile("aufgabe");
        else
            return;
        e.accepted = true;
    }

    // --- Ganz links: Ordner und Schlagwörter (nur, wenn das Fenster breit genug ist) ---
    Item {
        id: leiste
        visible: wurzel.breit
        x: 8
        y: 8
        width: visible ? Rahmen.leiste_ : 0
        height: parent.height - 16
        LeistenGrund {
            anchors.fill: parent
            ortX: leiste.x
            ortY: leiste.y
            schirmB: wurzel.width
            schirmH: wurzel.height
        }
        Schrift {
            id: leistenKopf
            x: 20
            y: 16
            height: 28
            text: Sprache.t("Notizen", "Notes")
            groesse: Optik.gross + 7
            font.weight: Font.Bold
        }
        Ordnerleiste {
            anchors {
                top: leistenKopf.bottom
                topMargin: 10
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                bottomMargin: 8
            }
            alle: wurzel.alle
            ordnerListe: wurzel.ordnerListe
            filter: wurzel.filter
            schlagwort: wurzel.schlagwort
            onWaehleOrdner: o => {
                wurzel.schlagwort = "";
                wurzel.filter = o;
            }
            onWaehleSchlagwort: t => {
                wurzel.filter = "";
                wurzel.schlagwort = t;
            }
            onNeuerOrdner: wurzel.neuerOrdner(null)
            onOrdnerMenue: (o, x, y) => {
                const p = mapToItem(wurzel, x, y);
                menue.zeige(p.x, p.y, [
                    { symbol: "edit_square", text: Sprache.t("Neue Notiz hier", "New note here"), tun: () => {
                            wurzel.schlagwort = "";
                            wurzel.filter = o;
                            wurzel.neu();
                        } },
                    { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(o)]) }
                ], 240);
            }
        }
    }

    // --- Daneben: die Liste ---
    // Ist das Fenster schmal, übernimmt sie die Seitenleiste (Ordner dann als Knöpfe über der Liste).
    Item {
        id: seite
        x: wurzel.breit ? leiste.x + leiste.width : 8
        y: 8
        width: wurzel.breit ? 290 : Math.max(230, Math.min(280, wurzel.width * 0.3))
        height: parent.height - 16
        LeistenGrund {
            visible: !wurzel.breit
            anchors.fill: parent
            ortX: seite.x
            ortY: seite.y
            schirmB: wurzel.width
            schirmH: wurzel.height
        }
        Rectangle {
            visible: wurzel.breit
            anchors.right: parent.right
            y: 8
            width: 1
            height: parent.height - 16
            color: Optik.linie
        }
        Schrift {
            id: kopf
            x: 20
            y: 16
            width: parent.width - 80
            height: 28
            text: wurzel.breit ? wurzel.filterName : Sprache.t("Notizen", "Notes")
            groesse: Optik.gross + (wurzel.breit ? 3 : 7)
            font.weight: Font.Bold
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: kopf.verticalCenter
            flach: true
            symbol: "edit_square"
            Accessible.name: Sprache.t("Neue Notiz (Strg+N)", "New note (Ctrl+N)")
            onGedrueckt: wurzel.neu()
        }
        Suchfeld {
            id: suche
            x: 10
            anchors.top: kopf.bottom
            anchors.topMargin: 12
            width: parent.width - 20
            height: 32
            hinweis: Sprache.t("Suchen", "Search")
            onTextChanged: volltext.restart()
            Keys.onEscapePressed: text = ""
            Keys.onDownPressed: if (wurzel.gezeigt.length > 0)
                wurzel.oeffne(wurzel.gezeigt[0].pfad)
            onAngenommen: if (wurzel.gezeigt.length > 0)
                wurzel.oeffne(wurzel.gezeigt[0].pfad)
        }
        Flow {
            id: ordnerWahl
            visible: !wurzel.breit && wurzel.ordnerListe.length > 0
            x: 10
            anchors.top: suche.bottom
            anchors.topMargin: 8
            width: parent.width - 20
            spacing: 4
            Repeater {
                model: ordnerWahl.visible ? [""].concat(wurzel.ordnerListe.filter(o => o.indexOf("/") < 0)) : []
                Knopf {
                    required property string modelData
                    height: 28
                    flach: wurzel.filter !== modelData
                    aktiv: wurzel.filter === modelData
                    symbol: modelData === "" ? "" : "folder"
                    symbolGroesse: 15
                    text: modelData === "" ? Sprache.t("Alle", "All") : modelData
                    onGedrueckt: {
                        wurzel.schlagwort = "";
                        wurzel.filter = modelData;
                    }
                }
            }
        }
        Liste {
            id: ansicht
            anchors {
                top: ordnerWahl.visible ? ordnerWahl.bottom : suche.bottom
                topMargin: 8
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 6
            }
            model: wurzel.gezeigt
            gewaehlt: wurzel.offen
            angeheftet: wurzel.angeheftet
            stellen: wurzel.treffer ?? {}
            titelVon: n => wurzel.titelVon(n)
            onOeffne: p => wurzel.oeffne(p)
            onMenue: (n, x, y) => {
                const p = ansicht.mapToItem(wurzel, x, y);
                wurzel.notizMenue(n, p.x, p.y);
            }
        }
        Schrift {
            anchors.centerIn: ansicht
            visible: wurzel.geladen && wurzel.gezeigt.length === 0 && wurzel.alle.length > 0
            text: suche.text.trim() !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Hier ist noch keine Notiz", "No notes here yet")
            leise: true
        }
    }

    // --- Rechts: die Notiz ---
    Item {
        id: rechts
        anchors {
            left: seite.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
            leftMargin: 10
        }
        readonly property real spalte: Math.min(width - 56, 760) // lesbare Zeilenlänge

        // Leer
        Leer {
            anchors.centerIn: parent
            visible: wurzel.offen === "" && wurzel.geladen
            symbol: "sticky_note_2"
            titel: wurzel.alle.length === 0 ? Sprache.t("Noch keine Notizen", "No notes yet") : Sprache.t("Wähle links eine Notiz", "Pick a note on the left")
            text: Sprache.t("Jede Notiz ist eine Datei in %1", "Every note is a file in %1").arg(wurzel.kurzPfad)
            knopf: Sprache.t("Neue Notiz", "New note")
            knopfSymbol: "edit_square"
            onGedrueckt: wurzel.neu()
            Knopf {
                implicitHeight: 36
                symbol: "folder_open"
                text: Sprache.t("Ordner …", "Folder …")
                onGedrueckt: wurzel.ordnerWaehlen()
            }
        }

        // Kopf der Notiz: Name, Formatknöpfe, Mehr
        Item {
            id: notizKopf
            visible: wurzel.offen !== ""
            x: (parent.width - rechts.spalte) / 2
            y: 14
            width: rechts.spalte
            height: 56
            TextInput {
                id: titel
                anchors.left: parent.left
                anchors.right: knoepfe.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.titelText
                color: wurzel.titelLeer && !activeFocus ? Optik.leise : Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                font.family: Optik.schrift
                font.pixelSize: 26
                font.weight: Font.Bold
                clip: true
                selectByMouse: true
                readOnly: datei.nurLesen
                Accessible.name: Sprache.t("Name der Notiz", "Note name")
                onAccepted: {
                    wurzel.umbenennen(text);
                    flaeche.forceActiveFocus();
                }
                onActiveFocusChanged: if (!activeFocus && text !== (wurzel.notiz?.titel ?? "") && text !== wurzel.titelText)
                    wurzel.umbenennen(text)
                Keys.onEscapePressed: {
                    text = Qt.binding(() => wurzel.titelText);
                    flaeche.forceActiveFocus();
                }
                Keys.onDownPressed: flaeche.forceActiveFocus()
            }
            Row {
                id: knoepfe
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 8
                    text: datei.nurLesen ? Sprache.t("Nur lesen", "Read-only") : wurzel.geaendert ? "…" : Sprache.t("Gespeichert", "Saved")
                    leise: true
                    groesse: Optik.klein
                }
                Repeater {
                    model: wurzel.schreibt ? [
                        ["title", Sprache.t("Überschrift", "Heading"), () => wurzel.formatZeile("titel")],
                        ["format_list_bulleted", Sprache.t("Liste", "List"), () => wurzel.formatZeile("liste")],
                        ["checklist", Sprache.t("Checkliste (Strg+Umschalt+L)", "Checklist (Ctrl+Shift+L)"), () => wurzel.formatZeile("aufgabe")],
                        ["format_bold", Sprache.t("Fett (Strg+B)", "Bold (Ctrl+B)"), () => wurzel.formatFett()]
                    ] : []
                    Knopf {
                        required property var modelData
                        flach: true
                        symbol: modelData[0]
                        Accessible.name: modelData[1]
                        onGedrueckt: modelData[2]()
                    }
                }
                Rectangle {
                    visible: wurzel.schreibt
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1
                    height: 20
                    color: Optik.linie
                }
                Knopf {
                    flach: true
                    symbol: "push_pin"
                    aktiv: wurzel.angeheftet.indexOf(wurzel.offen) >= 0
                    Accessible.name: Sprache.t("Anheften", "Pin")
                    onGedrueckt: wurzel.anheften(wurzel.offen)
                }
                Knopf {
                    id: mehr
                    flach: true
                    symbol: "more_horiz"
                    Accessible.name: Sprache.t("Mehr", "More")
                    onGedrueckt: {
                        const p = mehr.mapToItem(wurzel, 0, mehr.height + 4);
                        const n = wurzel.notiz;
                        menue.zeige(p.x - 230, p.y, [
                            { symbol: wurzel.lesemodus ? "edit" : "chrome_reader_mode", text: wurzel.lesemodus ? Sprache.t("Schreiben (Strg+E)", "Write (Ctrl+E)") : Sprache.t("Nur lesen (Strg+E)", "Read only (Ctrl+E)"), aus: datei.nurLesen, tun: () => wurzel.lesemodus = !wurzel.lesemodus },
                            { symbol: "content_copy", text: Sprache.t("Duplizieren", "Duplicate"), aus: !n, tun: () => wurzel.dupliziere(n.pfad) },
                            { symbol: "drive_file_move", text: Sprache.t("In Ordner verschieben …", "Move to folder …"), aus: !n, tun: () => wurzel.ordnerMenue(n, p.x - 230, p.y) },
                            { symbol: "assignment", text: Sprache.t("Text kopieren", "Copy text"), tun: () => wurzel.kopiereText(wurzel.offen) },
                            null,
                            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(wurzel.offen)]) },
                            { symbol: "drive_folder_upload", text: Sprache.t("Notizordner wählen …", "Choose notes folder …"), tun: () => wurzel.ordnerWaehlen() },
                            null,
                            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(wurzel.offen) }
                        ], 270);
                    }
                }
            }
        }
        // Konflikt
        Rectangle {
            id: konflikt
            visible: datei.konflikt
            x: notizKopf.x
            anchors.top: notizKopf.bottom
            width: rechts.spalte
            height: visible ? 92 : 0
            radius: Optik.kartenRundung
            color: Qt.alpha(Optik.warnung, 0.18)
            border.width: 1
            border.color: Qt.alpha(Optik.warnung, 0.5)
            Schrift {
                x: 16
                y: 12
                width: parent.width - 32
                text: Sprache.t("Die Notiz wurde woanders geändert.", "The note was changed elsewhere.")
                font.weight: Font.DemiBold
            }
            Schrift {
                x: 16
                y: 32
                width: parent.width - 32
                text: Sprache.t("Nichts geht verloren: die andere Fassung kommt als Kopie daneben.", "Nothing is lost: the other version is kept as a copy next to it.")
                leise: true
                groesse: Optik.klein
            }
            Row {
                x: 12
                y: 52
                spacing: 6
                Knopf {
                    height: 30
                    aktiv: true
                    text: Sprache.t("Meine behalten", "Keep mine")
                    onGedrueckt: wurzel.behalteMeine()
                }
                Knopf {
                    height: 30
                    text: Sprache.t("Die andere laden", "Load the other")
                    onGedrueckt: wurzel.nimmDraussen()
                }
            }
        }

        Flickable {
            id: blatt
            visible: wurzel.offen !== ""
            anchors {
                top: konflikt.bottom
                topMargin: 8
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            contentHeight: (wurzel.schreibt ? papier.height : lesen.height) + 80
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            function zeige(r) {
                if (r.y < contentY)
                    contentY = Math.max(0, r.y - 20);
                else if (r.y + r.height > contentY + height - 30)
                    contentY = r.y + r.height - height + 60;
            }
            // Schreibfläche mit Färbung darunter. Die Färbung ändert keine Breiten, deshalb liegt sie
            // genau unter dem unsichtbaren Text der Schreibfläche; Cursor und Auswahl kommen von ihr.
            Item {
                id: papier
                visible: wurzel.schreibt
                x: (blatt.width - rechts.spalte) / 2
                width: rechts.spalte
                height: Math.max(flaeche.implicitHeight, blatt.height - 60)
                readonly property bool faerbt: flaeche.text.length < 60000 // sehr lange Notizen bleiben schlicht
                readonly property var farben: ({
                        text: String(Optik.text),
                        leise: String(Optik.leise),
                        akzent: String(Optik.akzent),
                        stark: String(Optik.akzent),
                        code: String(Optik.beruehrt),
                        mark: String(Qt.alpha(Optik.akzent, 0.25)),
                        unsichtbar: "transparent"
                    })
                Text {
                    id: faerbung
                    visible: papier.faerbt
                    width: parent.width
                    textFormat: Text.RichText
                    wrapMode: Text.Wrap
                    renderType: Text.QtRendering
                    font: flaeche.font
                    color: Optik.text
                    text: papier.faerbt && wurzel.schreibt ? Schreiben.markiere(flaeche.text, papier.farben) : ""
                }
                TextEdit {
                    id: flaeche
                    width: parent.width
                    height: parent.height
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    renderType: TextEdit.QtRendering
                    color: papier.faerbt ? "transparent" : Optik.text
                    selectionColor: Optik.akzent
                    selectedTextColor: Optik.aufAkzent
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross + 2
                    selectByMouse: true
                    persistentSelection: false
                    readOnly: datei.nurLesen
                    Accessible.name: Sprache.t("Notiz", "Note")
                    cursorDelegate: Rectangle {
                        width: 2
                        color: Optik.akzent
                    }
                    onTextChanged: if (activeFocus || wurzel.schreibt) {
                        if (!wurzel.geaendert && text !== Zeilen.zumZeigen(datei.basis))
                            wurzel.geaendert = true;
                        if (wurzel.geaendert)
                            speichern.restart();
                    }
                    onCursorRectangleChanged: if (activeFocus)
                        blatt.zeige(cursorRectangle)
                    Keys.onReturnPressed: e => {
                        const vor = text.slice(0, cursorPosition), anfang = vor.lastIndexOf("\n") + 1;
                        const w = (e.modifiers & Qt.ShiftModifier) ? null : Zeilen.weiterListe(text.slice(anfang, text.indexOf("\n", anfang) < 0 ? text.length : text.indexOf("\n", anfang)));
                        if (!w || cursorPosition < (text.indexOf("\n", anfang) < 0 ? text.length : text.indexOf("\n", anfang))) {
                            e.accepted = false;
                            return;
                        }
                        if (w.weg > 0)
                            remove(cursorPosition - w.weg, cursorPosition);
                        else
                            insert(cursorPosition, w.neu);
                    }
                    // Einrücken mit Leerzeichen: Tabulatoren hätten in der Färbung andere Breiten.
                    Keys.onTabPressed: {
                        const anfang = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                        if (/^\s*([-*+]|\d+[.)])\s/.test(text.slice(anfang)))
                            insert(anfang, "  ");
                        else
                            insert(cursorPosition, "    ");
                    }
                    Keys.onBacktabPressed: {
                        const anfang = text.lastIndexOf("\n", cursorPosition - 1) + 1;
                        if (text.slice(anfang, anfang + 2) === "  ")
                            remove(anfang, anfang + 2);
                    }
                    // Strg+Klick folgt einem Verweis oder einer Adresse
                    TapHandler {
                        acceptedModifiers: Qt.ControlModifier
                        onTapped: (ereignis, knopf) => {
                            const z = Schreiben.verweisBei(flaeche.text, flaeche.positionAt(ereignis.position.x, ereignis.position.y));
                            if (z !== "")
                                wurzel.folge(z);
                        }
                    }
                    Schrift {
                        visible: flaeche.text === ""
                        text: Sprache.t("Die erste Zeile wird der Name. Einfach losschreiben …", "The first line becomes the name. Just start writing …")
                        leise: true
                        groesse: Optik.gross + 2
                    }
                }
                // Kästchen zum Abhaken, genau über „- [ ]“
                Repeater {
                    model: papier.faerbt && wurzel.schreibt ? Schreiben.aufgaben(flaeche.text) : []
                    Item {
                        id: kasten
                        required property var modelData
                        // Beim Tippen kann das Modell kurz hinter dem Text herhinken: dann nichts abfragen.
                        readonly property bool gilt: modelData.bis <= flaeche.length
                        readonly property rect a: {
                            flaeche.width;
                            flaeche.contentHeight;
                            return gilt ? flaeche.positionToRectangle(modelData.von) : Qt.rect(0, 0, 0, 0);
                        }
                        readonly property real ende: {
                            flaeche.width;
                            flaeche.contentHeight;
                            return gilt ? flaeche.positionToRectangle(modelData.bis).x : 0;
                        }
                        visible: gilt
                        x: a.x
                        y: a.y
                        width: Math.max(18, ende - a.x)
                        height: a.height
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 18
                            height: 18
                            radius: 6
                            color: kasten.modelData.an ? Optik.akzent : "transparent"
                            border.width: kasten.modelData.an ? 0 : 2
                            border.color: kastenMaus.containsMouse ? Optik.akzent : Optik.leise
                            Symbol {
                                anchors.centerIn: parent
                                visible: kasten.modelData.an
                                name: "check"
                                groesse: 15
                                color: Optik.aufAkzent
                            }
                        }
                        MouseArea {
                            id: kastenMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !datei.nurLesen
                            onClicked: wurzel.haken(kasten.modelData.stelle, kasten.modelData.an)
                        }
                    }
                }
            }
            Lesen {
                id: lesen
                visible: !wurzel.schreibt
                x: (blatt.width - rechts.spalte) / 2
                width: rechts.spalte
                text: flaeche.text
                onBearbeite: z => {
                    if (datei.nurLesen)
                        return;
                    const zeilen = flaeche.text.split("\n");
                    let pos = 0;
                    for (let i = 0; i < z && i < zeilen.length; i++)
                        pos += zeilen[i].length + 1;
                    wurzel.lesemodus = false;
                    flaeche.forceActiveFocus();
                    flaeche.cursorPosition = Math.min(flaeche.text.length, pos + (zeilen[z]?.length ?? 0));
                }
                onHaken: z => {
                    if (datei.nurLesen)
                        return;
                    flaeche.text = Zeilen.haken(flaeche.text, z);
                    wurzel.geaendert = true;
                    wurzel.speichereJetzt();
                }
                onVerweis: z => wurzel.folge(z)
            }
        }
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: rechts.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: Math.min(rechts.width - 40, meldungText.implicitWidth + 36)
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            width: parent.width - 36
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.meldung
        }
    }

    // Notizordner wählen
    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Notizordner", "Notes folder")
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: Sprache.t("Ein Ordner mit .md-Dateien, auch ein Obsidian-Ordner. Es wird nichts umgeschrieben.", "A folder with .md files, an Obsidian vault works too. Nothing gets rewritten.")
            leise: true
        }
        Ordnerwahl {
            width: parent.width
            titel: Sprache.t("Notizordner wählen", "Choose the notes folder")
            pfad: wurzel.kurzPfad
            onGewaehlt: p => {
                Einstellungen.setze("notizen.ordner", p);
                ordnerFrage.zu();
            }
        }
        Knopf {
            anchors.right: parent.right
            text: Sprache.t("Fertig", "Done")
            onGedrueckt: ordnerFrage.zu()
        }
    }
    D.Menue {
        id: menue
    }
    D.Eingabe {
        id: eingabe
    }
    Rueckfrage {
        id: rueckfrage
    }
}
