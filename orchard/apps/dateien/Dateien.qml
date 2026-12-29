import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Das ganze Fenster: verbindet Orte, Kopfleiste, Ansicht und Aufträge.
// Jede Aktion merkt sich ihre Pfade sofort; was danach im Ordner passiert, ändert den Auftrag nicht mehr.
FocusScope {
    id: wurzel

    property bool sichtbar: true
    property string argument: ""
    property int knopfTiefe: 0 // Platz oben links für die Fensterknöpfe (AppFenster.knoepfeTiefe)
    property var geschnitten: ({})
    readonly property var pfade: ordner.gewaehlt.map(e => ordner.ganz(e))
    readonly property bool hierRein: ordner.schreibbar && !ordner.sucht && !ordner.papierkorb && !ordner.archiv
    // Rückgängig (Strg+Z): die letzten Verschiebungen, Umbenennungen und Papierkorb-Aufträge, neueste hinten.
    property var rueck: []
    readonly property var offenerOrdner: ordner // für Bausteine im Loader („ordner: ordner“ fände dort sich selbst)
    // In den Spalten zeigt die letzte Spalte schon die Vorschau – dort bleibt der Infobereich zu.
    readonly property bool infoAn: Einstellungen.wert("dateien.infobereich", false) && rechts.width > 640 && !ansicht.inSpalten
    focus: true

    Component.onCompleted: {
        ordner.gehe(argument !== "" ? argument : Quickshell.env("HOME"));
        ansicht.forceActiveFocus();
    }
    function oeffneOrt(p) {
        ordner.reiterAuf(p);
        ansicht.forceActiveFocus();
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (Qt.application.state === Qt.ApplicationActive)
                orte.liesWennAlt(); // ein neuer Stick taucht auf, ohne dass ständig gesucht wird
        }
    }

    Ordner {
        id: ordner
        sichtbar: wurzel.sichtbar
    }

    // --- Aktionen ---
    function anzahl(n) {
        return n === 1 ? Sprache.t("1 Eintrag", "1 item") : Sprache.t("%1 Einträge", "%1 items").arg(n);
    }
    readonly property var lesbar: /\.(zip|jar|tar|tar\.gz|tgz|tar\.bz2|tbz2|tar\.xz|txz)$/i
    function oeffne(e) {
        if (ordner.papierkorb)
            return;
        const p = ordner.ganz(e);
        if (e.art === "ordner")
            ordner.gehe(p);
        else if (p.startsWith("archiv:"))
            holen.rufe(["orchard-dateien", "archiv-hole", "-"], Pfad.json({ pfade: [p] })); // erst herausholen, dann öffnen
        else if (e.art === "archiv" && lesbar.test(e.name) && Einstellungen.wert("dateien.archivAlsOrdner", true))
            ordner.gehe("archiv:" + p + "!"); // ein Archiv öffnet sich wie ein Ordner
        else
            starten(["orchard-dateien", "oeffne", "-"], { pfade: [p] });
        ansicht.forceActiveFocus();
    }
    function entpackeArchiv(datei) {
        anlegen("entpacke", { pfad: datei });
    }
    function starten(befehl, auftrag) {
        start.rufe(befehl, Pfad.json(auftrag));
    }
    function kopieren(schneiden) {
        const p = pfade;
        if (p.length === 0 || ordner.papierkorb || ordner.archiv)
            return;
        ablage.weiter = null;
        const g = {};
        if (schneiden)
            for (const x of p)
                g[x] = true;
        geschnitten = g;
        ablage.rufe(["orchard-dateien", "ablage-setze", "-"], Pfad.json({ pfade: p }));
    }
    function einfuegen() {
        if (!hierRein)
            return;
        const ziel = ordner.pfad;
        ablage.weiter = o => {
            if (o.pfade.length === 0) {
                melde(Sprache.t("In der Zwischenablage sind keine Dateien.", "There are no files on the clipboard."), false);
                return;
            }
            const eigene = Object.keys(geschnitten);
            const schneiden = o.schneiden || eigene.length > 0 && eigene.length === o.pfade.length && o.pfade.every(p => geschnitten[p]);
            geschnitten = {};
            uebertrage(schneiden ? "verschiebe" : "kopiere", { pfade: o.pfade, ziel: ziel });
        };
        ablage.rufe(["orchard-dateien", "ablage-lies", "-"], "{}");
    }
    function uebertrage(befehl, auftrag) {
        const n = (auftrag.pfade ?? auftrag.uris).length;
        auftraege.neu({
            befehl: befehl,
            auftrag: auftrag,
            text: { kopiere: Sprache.t("%1 kopieren", "Copying %1"), verschiebe: Sprache.t("%1 verschieben", "Moving %1"), wiederherstelle: Sprache.t("%1 wiederherstellen", "Restoring %1") }[befehl].arg(anzahl(n)),
            danach: e => {
                if (e.length > 0 && befehl === "verschiebe")
                    merke({ art: "verschiebe", paare: e.map(x => ({ quelle: x.quelle, ziel: x.ziel })) }, Sprache.t("%1 verschoben", "Moved %1").arg(anzahl(e.length)));
                else if (e.length > 0 && befehl === "kopiere")
                    merke({ art: "kopiere", ziele: e.map(x => x.ziel) }, "");
                if (e.length > 0 && auftrag.ziel === ordner.pfad)
                    ordner._markiere = Pfad.name(e[0].ziel);
            }
        });
    }
    // --- Rückgängig ---
    function merke(schritt, meldung) {
        rueck = rueck.concat([schritt]).slice(-20);
        if (meldung !== "")
            melde(meldung, false, true);
    }
    function rueckgaengig() {
        if (rueck.length === 0) {
            melde(Sprache.t("Es gibt nichts rückgängig zu machen.", "There is nothing to undo."), false);
            return;
        }
        const s = rueck[rueck.length - 1];
        rueck = rueck.slice(0, -1);
        weg.stop();
        meldung.visible = false;
        if (s.art === "benenne")
            auftraege.neu({ befehl: "benenne", auftrag: { pfad: s.nach, name: Pfad.name(s.von) }, text: "", danach: e => e.length > 0 ? ordner._markiere = e[0].name : null });
        else if (s.art === "papierkorb")
            auftraege.neu({ befehl: "aus-papierkorb", auftrag: { pfade: s.pfade }, text: Sprache.t("Aus dem Papierkorb zurückholen", "Restoring from the trash") });
        else if (s.art === "kopiere")
            auftraege.neu({ befehl: "papierkorb", auftrag: { pfade: s.ziele }, text: Sprache.t("Kopie in den Papierkorb legen", "Moving the copy to the trash") });
        else if (s.art === "verschiebe") {
            // nach Herkunftsordnern sortiert zurück
            const nach = {};
            for (const x of s.paare)
                (nach[Pfad.eltern(x.quelle)] = nach[Pfad.eltern(x.quelle)] ?? []).push(x.ziel);
            for (const ziel in nach)
                auftraege.neu({ befehl: "verschiebe", auftrag: { pfade: nach[ziel], ziel: ziel }, text: Sprache.t("Zurückverschieben", "Moving back") });
        }
    }
    function abgelegt(uris, ziel, x, y) {
        // Im eigenen Ordner oder auf sich selbst losgelassen: nur ein zittriger Klick.
        const hier = ziel === "papierkorb:" ? "" : Pfad.url(ziel);
        uris = uris.filter(u => u !== hier && u.slice(0, Math.max(8, u.lastIndexOf("/"))) !== hier);
        if (uris.length === 0)
            return;
        if (ziel === "papierkorb:") {
            auftraege.neu({ befehl: "papierkorb", auftrag: { pfade: uris }, text: Sprache.t("In den Papierkorb legen", "Moving to the trash") });
            return;
        }
        // Verschoben wird nie aus Versehen: nach dem Ablegen fragt ein kleines Menü.
        const wohin = Pfad.zeige(Pfad.name(ziel));
        menue.zeige(x, y, [
            { symbol: "drive_file_move", text: Sprache.t("Nach „%1“ verschieben", "Move to “%1”").arg(wohin), tun: () => uebertrage("verschiebe", { uris: uris, ziel: ziel }) },
            { symbol: "content_copy", text: Sprache.t("Nach „%1“ kopieren", "Copy to “%1”").arg(wohin), tun: () => uebertrage("kopiere", { uris: uris, ziel: ziel }) },
            null,
            { symbol: "close", text: Sprache.t("Abbrechen", "Cancel"), tun: () => {} }
        ], 340);
    }
    function wegwerfen(endgueltig) {
        const p = pfade, erster = ordner.gewaehlt[0];
        if (p.length === 0)
            return;
        if (ordner.archiv)
            return;
        if (!endgueltig && !ordner.papierkorb) {
            auftraege.neu({ befehl: "papierkorb", auftrag: { pfade: p }, text: Sprache.t("%1 in den Papierkorb legen", "Moving %1 to the trash").arg(anzahl(p.length)), danach: (e, gut) => {
                    if (gut)
                        merke({ art: "papierkorb", pfade: p }, p.length === 1 ? Sprache.t("„%1“ liegt im Papierkorb", "“%1” is in the trash").arg(Pfad.zeige(Pfad.name(p[0]))) : Sprache.t("%1 im Papierkorb", "%1 in the trash").arg(anzahl(p.length)));
                } });
            return;
        }
        rueckfrage.frage(Sprache.t("Endgültig löschen?", "Delete permanently?"), (p.length === 1 ? "„" + Pfad.zeige(erster.name) + "“" : anzahl(p.length) + ":\n" + ordner.gewaehlt.slice(0, 8).map(e => Pfad.zeige(e.name)).join("\n") + (p.length > 8 ? "\n…" : "")) + "\n\n" + Sprache.t("Das lässt sich nicht rückgängig machen.", "This cannot be undone."), Sprache.t("Löschen", "Delete"), true, () => auftraege.neu({ befehl: "loesche", auftrag: { pfade: p }, text: Sprache.t("%1 löschen", "Deleting %1").arg(anzahl(p.length)) }));
    }
    function leeren() {
        rueckfrage.frage(Sprache.t("Papierkorb leeren?", "Empty the trash?"), Sprache.t("Alles darin wird endgültig gelöscht. Das lässt sich nicht rückgängig machen.", "Everything in it is deleted permanently. This cannot be undone."), Sprache.t("Leeren", "Empty"), true, () => auftraege.neu({ befehl: "leere", auftrag: {}, text: Sprache.t("Papierkorb leeren", "Emptying the trash") }));
    }
    function umbenennen() {
        if (ordner.gewaehlt.length !== 1 || ordner.papierkorb || ordner.archiv)
            return;
        const e = ordner.gewaehlt[0], p = ordner.ganz(e);
        eingabe.frage(Sprache.t("Umbenennen", "Rename"), e.name, Sprache.t("Umbenennen", "Rename"), (n, gleich) => {
            if (!gleich)
                auftraege.neu({ befehl: "benenne", auftrag: { pfad: p, name: n }, text: "", danach: (r, gut) => {
                        if (r.length > 0) {
                            ordner._markiere = r[0].name;
                            merke({ art: "benenne", von: p, nach: r[0].ziel }, "");
                        }
                    } });
        }, e.art === "ordner" ? e.name.length : Pfad.stamm(e.name));
    }
    function neuerEintrag(datei) {
        if (!hierRein)
            return;
        const ziel = ordner.pfad;
        eingabe.frage(datei ? Sprache.t("Neue Datei", "New file") : Sprache.t("Neuer Ordner", "New folder"), datei ? Sprache.t("Neue Datei.txt", "New file.txt") : Sprache.t("Neuer Ordner", "New folder"), Sprache.t("Anlegen", "Create"), n => anlegen("neu", { ordner: ziel, name: n, datei: datei }));
    }
    function anlegen(befehl, auftrag) {
        auftraege.neu({ befehl: befehl, auftrag: auftrag, text: "", danach: e => e.length > 0 ? ordner._markiere = e[0].name : null });
    }
    function packen() {
        const p = pfade, hier = ordner.sucht ? Pfad.eltern(p[0]) : ordner.pfad;
        const name = p.length === 1 ? Pfad.name(p[0]) : Pfad.name(hier) === "/" ? "Archiv" : Pfad.name(hier);
        eingabe.frage(Sprache.t("Packen (.zip, .tar.gz, .tar.xz, .7z)", "Compress (.zip, .tar.gz, .tar.xz, .7z)"), name + ".zip", Sprache.t("Packen", "Compress"), n => anlegen("packe", { pfade: p, name: /\.(zip|7z|tar|tar\.gz|tar\.xz|tar\.zst)$/i.test(n) ? n : n + ".zip", ziel: hier }), name.length);
    }
    function melde(text, schlimm, mitRueck) {
        meldung.text = text;
        meldung.schlimm = schlimm;
        meldung.rueck = mitRueck === true;
        meldung.visible = true;
        weg.interval = schlimm ? 12000 : mitRueck ? 6000 : 4000;
        weg.restart();
    }

    // --- Menüs ---
    function menueEintrag(x, y) {
        const g = ordner.gewaehlt, p = pfade, einer = g.length === 1, e = g[0];
        if (g.length === 0)
            return;
        if (ordner.archiv) {
            const hier = Pfad.eltern(ordner.archivDatei);
            menue.zeige(x, y, [
                { symbol: "open_in_new", text: Sprache.t("Öffnen", "Open"), taste: "↵", aus: !einer, tun: () => oeffne(e) },
                { symbol: "visibility", text: Sprache.t("Vorschau", "Preview"), taste: Sprache.t("Leer", "Space"), aus: !einer || e.art === "ordner", tun: () => vorschau.zeige(e, p[0]) },
                null,
                { symbol: "unarchive", text: Sprache.t("Nach „%1“ herausholen", "Extract to “%1”").arg(Pfad.zeige(Pfad.name(hier))), tun: () => auftraege.neu({ befehl: "archiv-hole", auftrag: { pfade: p, ziel: hier }, text: Sprache.t("%1 herausholen", "Extracting %1").arg(anzahl(p.length)) }) }
            ]);
            return;
        }
        if (ordner.papierkorb) {
            menue.zeige(x, y, [
                { symbol: "restore_from_trash", text: Sprache.t("Wiederherstellen", "Restore"), tun: () => uebertrage("wiederherstelle", { pfade: p }) },
                null,
                { symbol: "delete_forever", text: Sprache.t("Endgültig löschen", "Delete permanently"), gefahr: true, tun: () => wegwerfen(true) }
            ]);
            return;
        }
        const istOrdner = e.art === "ordner", selberOrdner = p.every(x => Pfad.eltern(x) === Pfad.eltern(p[0]));
        menue.zeige(x, y, [
            { symbol: "open_in_new", text: Sprache.t("Öffnen", "Open"), taste: "↵", aus: !einer, tun: () => oeffne(e) },
            { symbol: "tab", text: Sprache.t("In neuem Reiter öffnen", "Open in new tab"), aus: !einer || !istOrdner, tun: () => oeffneOrt(p[0]) },
            { symbol: "apps", text: Sprache.t("Öffnen mit …", "Open with …"), aus: istOrdner, tun: () => spaeter(oeffnenMitL).frage(p[0], id => starten(["orchard-dateien", "oeffne", "-"], { pfade: p, mit: id })) },
            { symbol: "visibility", text: Sprache.t("Vorschau", "Preview"), taste: Sprache.t("Leer", "Space"), aus: !einer || istOrdner, tun: () => vorschau.zeige(e, p[0]) },
            { symbol: "folder_open", text: Sprache.t("Im Ordner zeigen", "Show in folder"), aus: !einer || !(ordner.sucht || ordner.sammlung), tun: () => ordner.gehe(Pfad.eltern(p[0]), Pfad.name(p[0])) },
            { symbol: "terminal", text: Sprache.t("Terminal hier", "Terminal here"), aus: !einer || !istOrdner, tun: () => starten(["orchard-dateien", "terminal", "-"], { pfad: p[0] }) },
            null,
            { symbol: "content_cut", text: Sprache.t("Ausschneiden", "Cut"), taste: Sprache.t("Strg+X", "Ctrl+X"), tun: () => kopieren(true) },
            { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), taste: Sprache.t("Strg+C", "Ctrl+C"), tun: () => kopieren(false) },
            { symbol: "edit", text: Sprache.t("Umbenennen", "Rename"), taste: "F2", aus: !einer, tun: () => umbenennen() },
            { symbol: "bookmark_add", text: Sprache.t("Zu Favoriten", "Add to favourites"), aus: !einer || !istOrdner, tun: () => orte.lesezeichen({ dazu: p[0] }) },
            { symbol: "palette", text: Sprache.t("Ordner anpassen …", "Customize folder …"), aus: !einer || !istOrdner || ordner.sucht || ordner.sammlung, tun: () => spaeter(anpassenL).zeige(p[0], e) },
            null,
            farbzeile(g, p),
            { symbol: "label_off", text: Sprache.t("Markierungen entfernen", "Remove tags"), aus: !g.some(x => (x.tags ?? []).length > 0), tun: () => markiere(p, "", false) },
            null,
            { symbol: "folder_zip", text: Sprache.t("Packen …", "Compress …"), aus: !selberOrdner, tun: () => packen() },
            { symbol: "folder_zip", text: Sprache.t("Inhalt ansehen", "Browse contents"), aus: !einer || e.art !== "archiv" || !lesbar.test(e.name), tun: () => ordner.gehe("archiv:" + p[0] + "!") },
            { symbol: "unarchive", text: Sprache.t("Hier entpacken", "Extract here"), aus: !einer || e.art !== "archiv", tun: () => anlegen("entpacke", { pfad: p[0] }) },
            { symbol: "info", text: Sprache.t("Eigenschaften", "Properties"), tun: () => spaeter(eigenschaftenL).zeige(p) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), taste: Sprache.t("Entf", "Del"), gefahr: true, tun: () => wegwerfen(false) }
        ]);
    }
    // --- Farbmarkierungen ---
    readonly property var tagFarben: ["rot", "orange", "gelb", "gruen", "blau", "lila", "grau"]
    function farbzeile(g, p) {
        // Haken nur, wenn alle Gewählten die Farbe tragen; ein Klick setzt sie dann bei allen oder nimmt sie weg.
        return { farben: tagFarben.map(f => ({ name: f, an: g.every(x => (x.tags ?? []).indexOf(f) >= 0) })), waehle: (f, an) => markiere(p, f, an) };
    }
    function markiere(p, farbe, an) {
        // Gleich zeigen, dann speichern – der Ordner liest danach neu (der Wächter sieht keine Attribute).
        ordner.alle = ordner.alle.map(e => {
            if (p.indexOf(ordner.ganz(e)) < 0)
                return e;
            const t = (e.tags ?? []).filter(x => x !== farbe);
            return Object.assign({}, e, { tags: farbe === "" ? [] : an ? tagFarben.filter(x => x === farbe || t.indexOf(x) >= 0) : t });
        });
        markieren.rufe(["orchard-dateien", "markiere", "-"], Pfad.json({ pfade: p, farbe: farbe, an: an }));
    }
    Ruf {
        id: markieren
        reihe: true
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.melde(meldung, true);
            orte.lies();
            if (ordner.sammlung)
                ordner.neuLaden();
        }
    }
    function menueFlaeche(x, y) {
        if (ordner.archiv) {
            menue.zeige(x, y, [{ symbol: "unarchive", text: Sprache.t("Alles entpacken", "Extract all"), tun: () => entpackeArchiv(ordner.archivDatei) }, { symbol: "close", text: Sprache.t("Archiv schließen", "Close archive"), tun: () => ordner.gehe(Pfad.eltern(ordner.archivDatei), Pfad.name(ordner.archivDatei)) }]);
            return;
        }
        if (ordner.papierkorb) {
            menue.zeige(x, y, [{ symbol: "delete_forever", text: Sprache.t("Papierkorb leeren", "Empty trash"), gefahr: true, aus: ordner.alle.length === 0, tun: () => leeren() }, { symbol: "refresh", text: Sprache.t("Neu laden", "Reload"), taste: "F5", tun: () => ordner.neuLaden() }]);
            return;
        }
        const sortiere = (nach, de, en) => ({ symbol: ordner.sortierung === nach ? (ordner.absteigend ? "arrow_downward" : "arrow_upward") : "sort", text: Sprache.t("Nach %1", "By %1").arg(Sprache.t(de, en)), tun: () => {
                if (ordner.sortierung === nach)
                    Einstellungen.setze("dateien.absteigend", !ordner.absteigend);
                else {
                    Einstellungen.setze("dateien.sortierung", nach);
                    Einstellungen.setze("dateien.absteigend", nach === "groesse" || nach === "zeit");
                }
            } });
        menue.zeige(x, y, [
            { symbol: "create_new_folder", text: Sprache.t("Neuer Ordner", "New folder"), taste: Sprache.t("Strg+Umsch+N", "Ctrl+Shift+N"), aus: !hierRein, tun: () => neuerEintrag(false) },
            { symbol: "note_add", text: Sprache.t("Neue Datei", "New file"), aus: !hierRein, tun: () => neuerEintrag(true) },
            { symbol: "content_paste", text: Sprache.t("Einfügen", "Paste"), taste: Sprache.t("Strg+V", "Ctrl+V"), aus: !hierRein, tun: () => einfuegen() },
            { symbol: "terminal", text: Sprache.t("Terminal hier", "Terminal here"), tun: () => starten(["orchard-dateien", "terminal", "-"], { pfad: ordner.pfad }) },
            null,
            sortiere("name", "Name", "name"),
            sortiere("groesse", "Größe", "size"),
            sortiere("zeit", "Datum", "date"),
            sortiere("art", "Art", "kind"),
            null,
            { symbol: ordner.zeigeVersteckte ? "visibility_off" : "visibility", text: ordner.zeigeVersteckte ? Sprache.t("Versteckte ausblenden", "Hide hidden files") : Sprache.t("Versteckte zeigen", "Show hidden files"), taste: Sprache.t("Strg+H", "Ctrl+H"), tun: () => Einstellungen.setze("dateien.versteckt", !ordner.zeigeVersteckte) },
            { symbol: "tab", text: Sprache.t("Neuer Reiter", "New tab"), taste: Sprache.t("Strg+T", "Ctrl+T"), tun: () => oeffneOrt(ordner.pfad) },
            { symbol: "bookmark_add", text: Sprache.t("Zu Favoriten", "Add to favourites"), tun: () => orte.lesezeichen({ dazu: ordner.pfad }) },
            { symbol: "palette", text: Sprache.t("Diesen Ordner anpassen …", "Customize this folder …"), aus: ordner.sucht, tun: () => spaeter(anpassenL).zeige(ordner.pfad, {}) },
            { symbol: "info", text: Sprache.t("Eigenschaften", "Properties"), tun: () => spaeter(eigenschaftenL).zeige([ordner.pfad]) }
        ]);
    }
    function menueOrt(o, x, y) {
        menue.zeige(x, y, [
            { symbol: "tab", text: Sprache.t("In neuem Reiter öffnen", "Open in new tab"), aus: !o.pfad, tun: () => oeffneOrt(o.pfad) },
            { symbol: "bookmark_remove", text: Sprache.t("Aus Favoriten entfernen", "Remove from favourites"), aus: o.art !== "lesezeichen", tun: () => orte.lesezeichen({ weg: o.pfad }) },
            { symbol: "hard_drive", text: Sprache.t("Einhängen", "Mount"), aus: o.art !== "geraet" || o.pfad !== "", tun: () => orte.geraet(o, true) },
            { symbol: "eject", text: Sprache.t("Aushängen", "Unmount"), aus: o.art !== "geraet" || o.pfad === "", tun: () => orte.geraet(o, false) },
            { symbol: "add_link", text: Sprache.t("Verbinden …", "Connect …"), aus: !(o.art === "gefunden" || o.art === "server" && !o.verbunden), tun: () => o.art === "server" ? spaeter(verbindenL).versuche(o) : spaeter(verbindenL).oeffne({ url: o.url, name: o.name }) },
            { symbol: "eject", text: Sprache.t("Trennen", "Disconnect"), aus: !((o.art === "server" || o.art === "wolke") && o.verbunden), tun: () => orte.trenne(o) },
            { symbol: "bookmark_remove", text: Sprache.t("Server vergessen", "Forget server"), aus: !(o.art === "server" && o.gemerkt), tun: () => orte.vergiss(o) },
            { symbol: "logout", text: Sprache.t("Abmelden und entfernen …", "Sign out and remove …"), gefahr: true, aus: o.art !== "wolke", tun: () => rueckfrage.frage(Sprache.t("%1 entfernen?", "Remove %1?").arg(o.name), Sprache.t("Die Anmeldung wird gelöscht. Dateien in der Cloud bleiben, wie sie sind.", "The sign-in is deleted. Files in the cloud stay as they are."), Sprache.t("Entfernen", "Remove"), true, () => orte.vergiss(o)) },
            { symbol: "delete_forever", text: Sprache.t("Papierkorb leeren", "Empty trash"), gefahr: true, aus: o.art !== "papierkorb", tun: () => leeren() }
        ]);
    }

    // --- Tastatur ---
    Keys.onPressed: e => {
        const strg = !!(e.modifiers & Qt.ControlModifier), umschalt = !!(e.modifiers & Qt.ShiftModifier), alt = !!(e.modifiers & Qt.AltModifier);
        e.accepted = true;
        if (strg && !alt) {
            switch (e.key) {
            case Qt.Key_C:
                return kopieren(false);
            case Qt.Key_X:
                return kopieren(true);
            case Qt.Key_V:
                return einfuegen();
            case Qt.Key_A:
                return ordner.waehleAlle();
            case Qt.Key_T:
                return oeffneOrt(ordner.pfad);
            case Qt.Key_W:
                if (!ordner.reiterZu(ordner.offen))
                    schliessen();
                return;
            case Qt.Key_Tab:
            case Qt.Key_Backtab:
                return ordner.reiterWahl((ordner.offen + (umschalt ? -1 : 1) + ordner.reiter.length) % ordner.reiter.length);
            case Qt.Key_H:
                return Einstellungen.setze("dateien.versteckt", !ordner.zeigeVersteckte);
            case Qt.Key_L:
                return kopf.tippe();
            case Qt.Key_F:
                return kopf.suchfeld.feld.forceActiveFocus();
            case Qt.Key_N:
                if (umschalt)
                    neuerEintrag(false);
                return;
            case Qt.Key_R:
                return ordner.neuLaden();
            case Qt.Key_Z:
                return rueckgaengig();
            case Qt.Key_K:
                return spaeter(verbindenL).oeffne(null);
            case Qt.Key_I:
                return Einstellungen.setze("dateien.infobereich", !Einstellungen.wert("dateien.infobereich", false));
            case Qt.Key_1:
            case Qt.Key_2:
            case Qt.Key_3:
                return kopf.ansicht(["symbole", "liste", "spalten"][e.key - Qt.Key_1]);
            case Qt.Key_Plus:
            case Qt.Key_Equal:
                return ansicht.zoom(1);
            case Qt.Key_Minus:
                return ansicht.zoom(-1);
            case Qt.Key_0:
                return ansicht.zoom(0);
            }
        } else if (alt) {
            if (e.key === Qt.Key_Left)
                return ordner.springe(-1);
            if (e.key === Qt.Key_Right)
                return ordner.springe(1);
            if (e.key === Qt.Key_Up)
                return ordner.hoch();
        } else {
            switch (e.key) {
            case Qt.Key_F2:
                return umbenennen();
            case Qt.Key_F5:
                return ordner.neuLaden();
            case Qt.Key_Delete:
                return wegwerfen(umschalt);
            case Qt.Key_Backspace:
                return ordner.hoch();
            case Qt.Key_Escape:
                if (ordner.sucht || ordner.filter !== "")
                    ordner.filter = "";
                return ordner.waehleNichts();
            case Qt.Key_Return:
            case Qt.Key_Enter:
                if (ordner.gewaehlt.length === 1)
                    oeffne(ordner.gewaehlt[0]);
                return;
            case Qt.Key_Space:
                if (ordner.gewaehlt.length !== 1)
                    return;
                // Einstellung „Leertaste“: Schnellansicht im Fenster (Vorgabe) oder gleich die Vorschau-App
                if (Einstellungen.wert("dateien.leertaste", "schnell") === "vorschau" && ["bild", "pdf"].indexOf(ordner.gewaehlt[0].art) >= 0 && !pfade[0].startsWith("archiv:"))
                    vorschau.inVorschau(pfade[0]);
                else
                    vorschau.zeige(ordner.gewaehlt[0], pfade[0]);
                return;
            }
        }
        e.accepted = ansicht.activeFocus && ansicht.taste(e);
    }
    function schliessen() {
        if (auftraege.warten.length > 0) // was schon läuft, läuft auch ohne Fenster sicher zu Ende
            rueckfrage.frage(Sprache.t("Fenster schließen?", "Close the window?"), Sprache.t("Der laufende Auftrag wird fertig, die wartenden fallen weg.", "The running task will finish, the waiting ones are dropped."), Sprache.t("Schließen", "Close"), true, () => Qt.quit());
        else
            Qt.quit();
    }

    // --- Aufbau ---
    Orte {
        id: orte
        x: 8
        y: 8
        width: Math.max(180, Math.min(Rahmen.leiste_, wurzel.width * 0.24))
        height: parent.height - 16
        schirmB: wurzel.width
        schirmH: wurzel.height
        tiefe: wurzel.knopfTiefe
        pfad: ordner.pfad
        onGehe: p => {
            ordner.gehe(p);
            ansicht.forceActiveFocus();
        }
        onMenue: (o, x, y) => wurzel.menueOrt(o, x + orte.x, y + orte.y)
        onAbgelegt: (u, z, x, y) => wurzel.abgelegt(u, z, x + orte.x, y + orte.y)
        onMeldung: (t, s) => wurzel.melde(t, s)
        onVerbinde: o => o && o.id ? spaeter(verbindenL).versuche(o) : spaeter(verbindenL).oeffne(o)
        onWolke: spaeter(wolkeL).oeffne()
    }
    Item {
        id: rechts
        anchors {
            left: orte.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        ListView {
            id: reiterleiste
            visible: ordner.reiter.length > 1
            width: parent.width
            height: visible ? 38 : 0
            orientation: ListView.Horizontal
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            leftMargin: 12
            spacing: 4
            model: ordner.reiter
            currentIndex: ordner.offen
            delegate: Rectangle {
                id: tab
                required property var modelData
                required property int index
                readonly property bool an: index === ordner.offen
                y: 6
                width: Math.min(200, Math.max(110, (reiterleiste.width - 24) / ordner.reiter.length - 4))
                height: 32
                radius: 10
                color: an ? Optik.erhoben : ueber.containsMouse ? Optik.beruehrt : "transparent"
                Accessible.role: Accessible.PageTab
                Accessible.name: titel.text
                Schrift {
                    id: titel
                    anchors {
                        left: parent.left
                        right: parent.right
                        leftMargin: 12
                        rightMargin: 30
                        verticalCenter: parent.verticalCenter
                    }
                    leise: !tab.an
                    text: tab.modelData.pfad === "papierkorb:" ? Sprache.t("Papierkorb", "Trash") : Pfad.zeige(Pfad.name(tab.modelData.pfad))
                }
                MouseArea {
                    id: ueber
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                    onClicked: m => {
                        if (m.button === Qt.MiddleButton)
                            ordner.reiterZu(tab.index);
                        else
                            ordner.reiterWahl(tab.index);
                        ansicht.forceActiveFocus();
                    }
                }
                Knopf {
                    anchors {
                        right: parent.right
                        rightMargin: 3
                        verticalCenter: parent.verticalCenter
                    }
                    width: 26
                    height: 26
                    flach: true
                    symbol: "close"
                    symbolGroesse: 14
                    Accessible.name: Sprache.t("Reiter schließen", "Close tab")
                    onGedrueckt: {
                        ordner.reiterZu(tab.index);
                        ansicht.forceActiveFocus();
                    }
                }
            }
        }
        Kopfleiste {
            id: kopf
            anchors.top: reiterleiste.bottom
            width: parent.width
            ordner: ordner
            onFertig: ansicht.forceActiveFocus()
            onMenue: (x, y) => {
                const p = kopf.mapToItem(wurzel, x, y);
                wurzel.menueFlaeche(p.x, p.y);
            }
            onAbgelegt: (u, z, x, y) => {
                const p = kopf.mapToItem(wurzel, x, y);
                wurzel.abgelegt(u, z, p.x, p.y);
            }
        }
        Ansicht {
            id: ansicht
            anchors {
                top: kopf.bottom
                left: parent.left
                right: info.visible ? info.left : parent.right
                bottom: fuss.top
            }
            focus: true
            ordner: ordner
            geschnitten: wurzel.geschnitten
            onOeffne: e => wurzel.oeffne(e)
            onNeuerOrdner: wurzel.neuerEintrag(false)
            onEinfuegen: wurzel.einfuegen()
            onMenue: (x, y, auf) => {
                const p = ansicht.mapToItem(wurzel, x, y);
                if (auf)
                    wurzel.menueEintrag(p.x, p.y);
                else
                    wurzel.menueFlaeche(p.x, p.y);
            }
            onAbgelegt: (u, z, x, y) => {
                const p = ansicht.mapToItem(wurzel, x, y);
                wurzel.abgelegt(u, z, p.x, p.y);
            }
        }
        Loader {
            // Infobereich (Strg+I): nur geladen, solange er offen ist – geschlossen kostet er nichts.
            id: info
            visible: active
            active: wurzel.infoAn
            anchors {
                top: kopf.bottom
                right: parent.right
                bottom: fuss.top
            }
            width: Math.round(Math.max(240, Math.min(300, rechts.width * 0.26)))
            sourceComponent: Info {
                ordner: wurzel.offenerOrdner
                onOeffne: e => wurzel.oeffne(e)
                onZeigeVorschau: if (ordner.gewaehlt.length === 1)
                    vorschau.zeige(ordner.gewaehlt[0], wurzel.pfade[0])
                onZeigeEigenschaften: spaeter(eigenschaftenL).zeige(wurzel.pfade)
            }
        }
        Item {
            id: fuss
            width: parent.width
            height: 40
            anchors.bottom: parent.bottom
            Rectangle {
                // feine Linie über der Fußleiste
                width: parent.width
                height: 1
                color: Optik.linie
                opacity: 0.6
            }
            Schrift {
                anchors {
                    left: parent.left
                    right: zoom.visible ? zoom.left : knoepfe.left
                    leftMargin: 18
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                stufe: "klein"
                text: {
                    const g = ordner.gewaehlt, teile = [];
                    if (g.length > 0) {
                        const b = g.reduce((s, e) => s + e.groesse, 0);
                        teile.push(Sprache.t("%1 ausgewählt", "%1 selected").arg(wurzel.anzahl(g.length)) + (b > 0 ? " (" + Pfad.groesse(b, Sprache.gebiet) + ")" : ""));
                    } else
                        teile.push((ordner.sucht ? Sprache.t("Treffer: ", "Results: ") : "") + wurzel.anzahl(ordner.liste.length) + (ordner.sucht && ordner.unvollstaendig ? Sprache.t(", es gibt mehr", ", there are more") : ""));
                    if (ordner.laedt && ordner.sucht)
                        teile.push(Sprache.t("sucht …", "searching …"));
                    if (!ordner.sucht && !ordner.papierkorb && ordner.frei > 0)
                        teile.push(Sprache.t("%1 frei", "%1 free").arg(Pfad.groesse(ordner.frei, Sprache.gebiet)));
                    if (ordner.archiv)
                        teile.push(Sprache.t("Archiv, nur lesen", "archive, read-only"));
                    else if (!ordner.schreibbar && !ordner.papierkorb && ordner.fehler === "" && !ordner.laedt)
                        teile.push(Sprache.t("nur lesen", "read-only"));
                    return teile.join("  ·  ");
                }
            }
            // Größe der Symbole, gleich hier unten (Einstellung „Größenregler in der Fußleiste“)
            Item {
                id: zoom
                readonly property real anteil: (ansicht.groesse - 48) / 144
                visible: ansicht.symbole && Einstellungen.wert("dateien.zoomRegler", true) && rechts.width > 520
                anchors {
                    right: knoepfe.left
                    rightMargin: knoepfe.width > 0 ? 12 : 0
                    verticalCenter: parent.verticalCenter
                }
                width: 156
                height: 28
                Accessible.role: Accessible.Slider
                Accessible.name: Sprache.t("Größe der Symbole", "Icon size")
                Symbol {
                    id: kleinZeichen
                    anchors.verticalCenter: parent.verticalCenter
                    name: "grid_view"
                    groesse: 13
                    color: Optik.leise
                }
                Item {
                    id: bahn
                    anchors {
                        left: kleinZeichen.right
                        right: grossZeichen.left
                        leftMargin: 8
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    height: 16
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width
                        height: 4
                        radius: 2
                        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.12)
                        Rectangle {
                            width: zoom.anteil * parent.width
                            height: parent.height
                            radius: 2
                            color: Optik.akzent
                        }
                    }
                    Rectangle {
                        x: zoom.anteil * (parent.width - width)
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        radius: 7
                        color: zoomMaus.pressed ? Qt.lighter(Optik.akzent, 1.15) : Optik.dunkel ? "#f2f2f4" : "#ffffff"
                        border.width: 1
                        border.color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.4) : Qt.rgba(0, 0, 0, 0.2)
                    }
                    MouseArea {
                        id: zoomMaus
                        anchors.fill: parent
                        anchors.margins: -6
                        function setze(x) {
                            const a = Math.max(0, Math.min(1, (x - 6) / bahn.width));
                            Einstellungen.setze("dateien.symbolGroesse", 48 + Math.round(a * 18) * 8);
                        }
                        onPressed: m => setze(m.x)
                        onPositionChanged: m => {
                            if (pressed)
                                setze(m.x);
                        }
                        onWheel: r => ansicht.zoom(r.angleDelta.y > 0 ? 1 : -1)
                    }
                }
                Symbol {
                    id: grossZeichen
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    name: "grid_view"
                    groesse: 19
                    color: Optik.leise
                }
            }
            Row {
                id: knoepfe
                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6
                Knopf {
                    visible: ordner.archiv
                    height: 30
                    symbol: "unarchive"
                    text: Sprache.t("Alles entpacken", "Extract all")
                    onGedrueckt: wurzel.entpackeArchiv(ordner.archivDatei)
                }
                Knopf {
                    visible: ordner.papierkorb && ordner.gewaehlt.length > 0
                    height: 30
                    symbol: "restore_from_trash"
                    text: Sprache.t("Wiederherstellen", "Restore")
                    onGedrueckt: wurzel.uebertrage("wiederherstelle", { pfade: wurzel.pfade })
                }
                Knopf {
                    visible: ordner.papierkorb && ordner.alle.length > 0
                    height: 30
                    symbol: "delete_forever"
                    text: Sprache.t("Papierkorb leeren", "Empty trash")
                    onGedrueckt: wurzel.leeren()
                }
            }
        }
        Auftraege {
            id: auftraege
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 12
                bottomMargin: 46
            }
            z: 10
            onMeldung: (t, s) => wurzel.melde(t, s)
            onKonflikte: (a, l) => {
                const k = spaeter(konfliktL);
                k.auftrag = a;
                k.frage(l);
            }
            onErledigt: {
                ordner.neuLaden();
                orte.lies(); // Papierkorb-Zahl, Markierungen
            }
        }
        Rectangle {
            id: meldung
            property alias text: meldungstext.text
            property bool schlimm: false
            property bool rueck: false
            visible: false
            z: 11
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 46
            }
            width: Math.min(parent.width - 40, meldungstext.implicitWidth + 80 + (rueck ? rueckKnopf.implicitWidth + 12 : 0))
            height: Math.max(meldungstext.height + 22, rueck ? 46 : 0)
            radius: Math.min(16, Optik.rundung)
            color: Optik.dunkel ? "#24262c" : "#ffffff"
            border.width: 1
            border.color: schlimm ? Optik.warnung : Optik.linie
            Symbol {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                name: meldung.schlimm ? "error" : "info"
                color: meldung.schlimm ? Optik.warnung : Optik.akzent
            }
            Schrift {
                id: meldungstext
                x: 40
                width: parent.width - 56 - (meldung.rueck ? rueckKnopf.width + 12 : 0)
                anchors.verticalCenter: parent.verticalCenter
                wrapMode: Text.Wrap
            }
            MouseArea {
                anchors.fill: parent
                onClicked: meldung.visible = false
            }
            Knopf {
                id: rueckKnopf
                visible: meldung.rueck
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                flach: true
                symbol: "undo"
                text: Sprache.t("Rückgängig", "Undo")
                Accessible.name: Sprache.t("Rückgängig (Strg+Z)", "Undo (Ctrl+Z)")
                onGedrueckt: wurzel.rueckgaengig()
            }
            Timer {
                id: weg
                onTriggered: meldung.visible = false
            }
        }
    }

    Ruf {
        id: start
        onFertig: (code, meldung) => {
            if (code !== 0 && meldung !== "")
                wurzel.melde(meldung, true);
        }
    }
    Ruf {
        id: holen
        onZeile: o => {
            if (o.ergebnis?.ziel)
                wurzel.starten(["orchard-dateien", "oeffne", "-"], { pfade: [o.ergebnis.ziel] });
        }
        onFertig: (code, meldung) => {
            if (code !== 0 && meldung !== "")
                wurzel.melde(meldung, true);
        }
    }
    // Selten gebrauchte Blätter entstehen erst beim ersten Aufruf (spart beim Start Speicher) und bleiben dann.
    function spaeter(l) {
        l.active = true;
        return l.item;
    }
    component Spaeter: Loader {
        anchors.fill: parent
        z: 90
        active: false
    }
    Spaeter {
        id: anpassenL
        sourceComponent: Anpassen {
            onGeaendert: ordner.neuLaden()
        }
    }
    Ruf {
        id: ablage
        property var weiter: null
        onZeile: o => {
            if (o.pfade && weiter) {
                const f = weiter;
                weiter = null;
                f(o);
            }
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.melde(meldung || Sprache.t("Die Zwischenablage antwortet nicht.", "The clipboard does not respond."), true);
        }
    }

    Vorschau {
        id: vorschau
        nr: ordner.stelle + 1
        anzahl: ordner.liste.length
        onWeiter: um => {
            const i = Math.max(0, Math.min(ordner.liste.length - 1, ordner.stelle + um));
            ordner.waehle(i);
            ansicht.zeigeStelle(i);
            zeige(ordner.liste[i], ordner.ganz(ordner.liste[i]));
        }
        onOeffne: if (ordner.gewaehlt.length === 1)
            wurzel.oeffne(ordner.gewaehlt[0])
        onGeschlossen: ansicht.forceActiveFocus()
    }
    Menue {
        id: menue
    }
    Eingabe {
        id: eingabe
    }
    Spaeter {
        id: eigenschaftenL
        sourceComponent: Eigenschaften {}
    }
    Spaeter {
        id: oeffnenMitL
        sourceComponent: OeffnenMit {}
    }
    Spaeter {
        id: konfliktL
        sourceComponent: Konflikt {
            property var auftrag: null
            onFertig: w => {
                for (const bei of ["ersetzen", "beide"])
                    if (w[bei].length > 0)
                        wurzel.uebertrage(auftrag.befehl, { pfade: w[bei], ziel: auftrag.auftrag.ziel, bei: bei });
            }
        }
    }
    Rueckfrage {
        id: rueckfrage
    }
    Spaeter {
        id: wolkeL
        sourceComponent: Wolke {
            onVerbunden: p => {
                orte.lies();
                ordner.gehe(p);
                ansicht.forceActiveFocus();
            }
        }
    }
    Spaeter {
        id: verbindenL
        sourceComponent: Verbinden {
            onVerbunden: p => {
                orte.lies();
                ordner.gehe(p);
                ansicht.forceActiveFocus();
            }
        }
    }
}
