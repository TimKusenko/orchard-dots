import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D

// Fotos: alle Bilder aus dem Bilderordner nach Tagen, Monaten oder Jahren, Favoriten, eigene Alben,
// Ordner, Bildschirmfotos, Duplikate finden, suchen, umbenennen, groß ansehen, als Kopie bearbeiten. Gelesen wird einmal (bibliothek); die Seiten
// sind nur Filter darüber und wechseln deshalb sofort.
// Argument: eine Bilddatei (dann ihr Ordner, das Bild offen) oder ein Ordner.
Item {
    id: wurzel

    property string argument: ""
    readonly property string heim: Quickshell.env("HOME")
    property string seite: "mediathek" // mediathek | favoriten | bildschirmfotos | duplikate | album:<Name> | ordner:<Name>
    property string suche: "" // Suchbegriffe: Name, Ordner, Datum („august 2025“, „montag“), „favorit“
    signal sucheLeeren
    signal sucheGewuenscht
    property int knopfBreite: 0 // Platz oben links für die Fensterknöpfe, wenn das Bild das ganze Fenster hat
    property alias rasterGroesse: raster.groesse
    readonly property bool betrachtet: ansicht.visible
    readonly property bool menueOffen: menue.visible
    readonly property alias sammlung: sammlung_
    readonly property string gliederung: seite === "duplikate" ? "gruppen" : String(Einstellungen.wert("fotos.gliederung", "monate"))
    // Leer oder die alte Vorgabe ~/Pictures: der Bilderordner des Systems (bin/orchard-ordner, deutsch zuerst).
    readonly property string einstellung: {
        const e = String(Einstellungen.wert("fotos.ordner", "")).trim();
        return e === "" || e === "~/Pictures" ? bilder.pfad : e;
    }
    readonly property string einzeln: /\.[A-Za-z0-9]{2,5}$/.test(argument) ? argument : ""
    readonly property string ordner: {
        const a = einzeln !== "" ? einzeln.slice(0, einzeln.lastIndexOf("/")) : argument;
        let o = a !== "" ? a : einstellung;
        if (o === "")
            return "";
        return o.startsWith("~/") ? heim + o.slice(1) : o;
    }
    readonly property bool vonAussen: argument !== ""
    readonly property string sortierung: String(Einstellungen.wert("fotos.sortierung", "neu"))
    // Wo Bildschirmfotos landen: Einstellungen → Aufnahme, sonst Bilder/Screenshots.
    readonly property string fotoOrdner: {
        let o = String(Einstellungen.wert("aufnahme.ordner", "")).trim();
        if (o === "")
            o = ordner + "/Screenshots";
        else if (o.startsWith("~/"))
            o = heim + o.slice(1);
        return o.replace(/\/+$/, "") + "/";
    }
    function istBildschirmfoto(p) {
        if (p.startsWith(fotoOrdner))
            return true;
        const r = p.startsWith(ordner + "/") ? p.slice(ordner.length) : p.slice(p.lastIndexOf("/"));
        return /\/(screenshots|bildschirmfotos)\//i.test(r) || /\/(bildschirmfoto|screenshot)[^\/]*$/i.test(r);
    }
    // Direkte Unterordner des Bilderordners mit ihrer Bilderzahl: [{ name, anzahl }]
    readonly property var ordnerListe: {
        if (vonAussen || ordner === "")
            return [];
        const n = {}, o = ordner + "/";
        for (const e of bibliothek) {
            if (!e.p.startsWith(o))
                continue;
            const r = e.p.slice(o.length), i = r.indexOf("/");
            if (i > 0) {
                const k = r.slice(0, i);
                n[k] = (n[k] ?? 0) + 1;
            }
        }
        return Object.keys(n).sort((a, b) => a.localeCompare(b, undefined, { numeric: true, sensitivity: "base" })).map(k => ({ name: k, anzahl: n[k] }));
    }
    Standardordner {
        id: bilder
        art: "PICTURES"
    }
    Sammlung {
        id: sammlung_
    }
    property var bibliothek: []
    property var duplikate: [] // Einträge mit g (Gruppe), gt (Kopf) und behalten
    property int duplikatZahl: 0 // so viele Bilder könnten weg
    property bool suchtDuplikate: false
    property string duplikatStand: ""
    property bool _duplikateFrisch: false
    property bool geladen: false
    property var karte: ({}) // Pfad → Vorschaubild
    property int stand: 0
    property string meldung: ""
    property string _oeffnen: "" // nach dem Laden zeigen
    property var auswahl: ({}) // Pfad → true
    property int _anker: -1
    readonly property int gewaehltZahl: Object.keys(auswahl).length
    property bool waehlModus: false // „Auswählen“ gedrückt: ein Klick wählt statt zu öffnen
    readonly property bool waehlt: waehlModus || gewaehltZahl > 0

    // Die Bilder einer Seite; nach Datum geordnete Seiten in der eingestellten Reihenfolge (zaehlen: ohne Umdrehen).
    function filtere(s, zaehlen) {
        if (vonAussen)
            return bibliothek;
        if (s === "duplikate")
            return duplikate;
        let l = null;
        if (s === "favoriten")
            l = bibliothek.filter(e => sammlung.favoriten[e.p] === true);
        else if (s === "bildschirmfotos")
            l = bibliothek.filter(e => istBildschirmfoto(e.p));
        else if (s.startsWith("ordner:")) {
            const o = ordner + "/" + s.slice(7) + "/";
            l = bibliothek.filter(e => e.p.startsWith(o));
        }
        if (s.startsWith("album:")) {
            const a = sammlung.album(s.slice(6));
            if (!a)
                return [];
            const da = {};
            for (const e of bibliothek)
                da[e.p] = e;
            // Im Album in der Reihenfolge des Hinzufügens, neueste zuletzt – wie man es zusammengestellt hat.
            return a.bilder.filter(p => da[p] !== undefined).map(p => da[p]);
        }
        if (l === null)
            l = bibliothek;
        return sortierung === "alt" && !zaehlen ? l.slice().reverse() : l;
    }
    readonly property var alle: treffer(filtere(seite), suche)
    function anzahl(s) {
        return filtere(s, true).length;
    }
    // Suche: jedes Wort muss im Namen, im Ordner oder im Datum vorkommen.
    property var _suchText: ({}) // Pfad → Text, einmal je Bild gebaut
    onBibliothekChanged: _suchText = {}
    function suchText(e) {
        let t = _suchText[e.p];
        if (t === undefined) {
            const d = new Date(e.d * 1000);
            t = (e.p.startsWith(ordner + "/") ? e.p.slice(ordner.length + 1) : e.p.slice(e.p.lastIndexOf("/") + 1)) + " " + d.toLocaleDateString(Sprache.gebiet, "dddd d. MMMM yyyy") + " " + Qt.formatDate(d, "yyyy-MM-dd");
            t = t.toLowerCase();
            _suchText[e.p] = t;
        }
        return t;
    }
    function treffer(l, q) {
        q = q.trim().toLowerCase();
        if (q === "" || seite === "duplikate")
            return l;
        const woerter = q.split(/\s+/), fav = ["favorit", "favoriten", "favourite", "favourites", "herz"];
        return l.filter(e => woerter.every(w => suchText(e).indexOf(w) >= 0 || fav.indexOf(w) >= 0 && sammlung.favoriten[e.p] === true));
    }
    onSeiteChanged: {
        waehleNichts();
        raster.fokus = -1;
        raster.forceActiveFocus(); // Pfeiltasten gehen nach einem Klick in der Seitenleiste ins Raster
        if (seite === "duplikate" && !_duplikateFrisch)
            sucheDuplikate();
    }

    function lies() {
        if (ordner === "")
            return; // der Bilderordner wird noch erfragt
        liste.neu = [];
        liste.rufe(["orchard-fotos", "liste", "-"], JSON.stringify({ ordner: ordner, flach: vonAussen }));
        _duplikateFrisch = false;
        if (seite === "duplikate")
            sucheDuplikate();
    }
    onOrdnerChanged: lies()
    onEinzelnChanged: if (einzeln !== "") {
        _oeffnen = einzeln;
        zeigeOffen();
    }
    Component.onCompleted: {
        _oeffnen = einzeln;
        lies();
    }
    function zeigeOffen() {
        if (_oeffnen === "" || !geladen)
            return;
        const i = alle.findIndex(e => e.p === _oeffnen);
        if (i >= 0) {
            ansicht.stelle = i;
            ansicht.forceActiveFocus();
        }
        _oeffnen = "";
    }
    function vorschau(e) {
        stand; // neu lesen, wenn Vorschaubilder kommen
        return karte[e.p] ?? e.v;
    }
    property string _bitten: ""
    function bitte(p) {
        if (vorschauer.processId) {
            vorschauer.write(p + "\n");
            return;
        }
        _bitten += p + "\n";
        vorschauer.running = true;
    }
    function url(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    function umwandeln(p) {
        wandler.rufe(["orchard-fotos", "zeige", "-"], JSON.stringify({ pfad: p }));
    }
    function bearbeite(auftrag) {
        rufe.rufe(["orchard-fotos", "bearbeite", "-"], JSON.stringify(auftrag));
        melde(Sprache.t("Wird gespeichert …", "Saving …"));
    }

    // --- Auswahl ---
    function waehle(i) {
        const e = alle[i];
        if (!e)
            return;
        const a = Object.assign({}, auswahl);
        if (a[e.p])
            delete a[e.p];
        else
            a[e.p] = true;
        auswahl = a;
        _anker = i;
    }
    function waehleBis(i) {
        if (_anker < 0)
            return waehle(i);
        const a = Object.assign({}, auswahl);
        for (let k = Math.min(_anker, i); k <= Math.max(_anker, i); k++)
            if (alle[k])
                a[alle[k].p] = true;
        auswahl = a;
    }
    function waehleAlle() {
        const a = {};
        for (const e of alle)
            a[e.p] = true;
        auswahl = a;
    }
    function waehleNichts() {
        waehlModus = false;
        auswahl = {};
        _anker = -1;
    }
    function gewaehlte() {
        return alle.filter(e => auswahl[e.p] === true).map(e => e.p);
    }
    // Die Pfade, um die es geht: die Auswahl, wenn das Bild darin liegt, sonst nur das Bild.
    function betroffen(i) {
        const e = alle[i];
        if (!e)
            return [];
        return auswahl[e.p] ? gewaehlte() : [e.p];
    }

    // --- Favoriten und Alben ---
    function favorit(pfade) {
        if (pfade.length === 0)
            return;
        const an = sammlung.umschalten(pfade);
        melde(pfade.length === 1 ? (an ? Sprache.t("Zu den Favoriten", "Added to favourites") : Sprache.t("Aus den Favoriten", "Removed from favourites")) : (an ? Sprache.t("%1 Bilder zu den Favoriten", "%1 pictures added to favourites") : Sprache.t("%1 Bilder aus den Favoriten", "%1 pictures removed from favourites")).arg(pfade.length));
    }
    function albumMenue(pfade, x, y) {
        const l = sammlung.alben.map(a => ({ symbol: "photo_album", text: a.name, aus: seite === "album:" + a.name, tun: () => {
                    sammlung.dazu(a.name, pfade);
                    melde(Sprache.t("Zu „%1“ hinzugefügt", "Added to “%1”").arg(a.name));
                    waehleNichts();
                } }));
        if (l.length > 0)
            l.push(null);
        l.push({ symbol: "add", text: Sprache.t("Neues Album …", "New album …"), tun: () => neuesAlbum(pfade) });
        Qt.callLater(() => menue.zeige(x, y, l, 240));
    }
    function neuesAlbum(pfade) {
        eingabe.frage(Sprache.t("Neues Album", "New album"), sammlung.freierName(Sprache.t("Neues Album", "New album")), Sprache.t("Anlegen", "Create"), n => {
            const name = sammlung.neuesAlbum(n, pfade ?? []);
            if ((pfade ?? []).length > 0) {
                melde(Sprache.t("Album „%1“ angelegt", "Album “%1” created").arg(name));
                waehleNichts();
            } else
                seiteWechseln("album:" + name);
        });
    }
    function albumBearbeiten(name, x, y) {
        menue.zeige(x, y, [
            { symbol: "slideshow", text: Sprache.t("Diashow", "Slideshow"), aus: anzahl("album:" + name) === 0, tun: () => {
                    seiteWechseln("album:" + name);
                    Qt.callLater(() => {
                        ansicht.stelle = 0;
                        ansicht.diashow = true;
                        ansicht.forceActiveFocus();
                    });
                } },
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), tun: () => eingabe.frage(Sprache.t("Album umbenennen", "Rename album"), name, Sprache.t("Umbenennen", "Rename"), (n, gleich) => {
                        if (gleich)
                            return;
                        if (!sammlung.umbenennen(name, n))
                            melde(Sprache.t("Ein Album „%1“ gibt es schon.", "An album “%1” already exists.").arg(n.trim()));
                        else if (seite === "album:" + name)
                            seiteWechseln("album:" + n.trim());
                    }) },
            null,
            { symbol: "delete", text: Sprache.t("Album löschen", "Delete album"), gefahr: true, tun: () => rueckfrage.frage(Sprache.t("Album löschen?", "Delete album?"), Sprache.t("„%1“ verschwindet, die Bilder darin bleiben in der Mediathek.", "“%1” goes away, its pictures stay in the library.").arg(name), Sprache.t("Löschen", "Delete"), true, () => {
                        if (seite === "album:" + name)
                            seiteWechseln("mediathek");
                        sammlung.loeschen(name);
                    }) }
        ], 240);
    }
    signal seiteWechseln(string s)

    // --- Papierkorb ---
    function wegwerfen(pfade) {
        if (pfade.length === 0)
            return;
        rufe.rufe(["orchard-fotos", "papierkorb", "-"], JSON.stringify({ pfade: pfade }));
        const weg = {};
        for (const p of pfade)
            weg[p] = true;
        const bleibt = e => weg[e.p] !== true;
        const vorher = ansicht.e?.p ?? "";
        bibliothek = bibliothek.filter(bleibt);
        if (duplikate.length > 0)
            setzeDuplikate(duplikate.filter(bleibt).map(e => e.p), duplikatGruppen);
        sammlung.vergiss(pfade);
        waehleNichts();
        if (ansicht.stelle >= 0) {
            if (alle.length === 0)
                ansicht.stelle = -1;
            else if (weg[vorher]) {
                ansicht.stelle = Math.min(ansicht.stelle, alle.length - 1);
                ansicht.neu();
            }
        }
        melde(pfade.length === 1 ? Sprache.t("In den Papierkorb gelegt", "Moved to trash") : Sprache.t("%1 Bilder in den Papierkorb gelegt", "%1 pictures moved to trash").arg(pfade.length));
        Klang.spiele("papierkorb");
    }
    // --- Umbenennen ---
    function umbenennen(p) {
        const name = p.slice(p.lastIndexOf("/") + 1), stamm = name.replace(/\.[^.]*$/, "");
        eingabe.frage(Sprache.t("Bild umbenennen", "Rename picture"), stamm, Sprache.t("Umbenennen", "Rename"), (n, gleich) => {
            if (!gleich)
                umbenenner.rufe(["orchard-fotos", "umbenennen", "-"], JSON.stringify({ pfad: p, name: n }));
        });
    }
    function umbenannt(alt, neu) {
        bibliothek = bibliothek.map(e => e.p === alt ? Object.assign({}, e, { p: neu, v: "" }) : e);
        sammlung.umziehen(alt, neu);
        if (duplikatGruppen.length > 0)
            setzeDuplikate(null, duplikatGruppen.map(g => ({ art: g.art, bilder: g.bilder.map(x => x === alt ? neu : x) })));
        melde(Sprache.t("Umbenannt in „%1“", "Renamed to “%1”").arg(neu.slice(neu.lastIndexOf("/") + 1)));
    }
    Ruf {
        id: umbenenner
        onZeile: o => {
            if (o.pfad && o.alt)
                wurzel.umbenannt(o.alt, o.pfad);
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    function hintergrund(p) {
        Einstellungen.setze("bild.datei", p.startsWith(heim + "/") ? "~" + p.slice(heim.length) : p);
        melde(Sprache.t("Ist jetzt der Hintergrund", "Is now the wallpaper"));
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }
    // Ein Bild selbst in die Zwischenablage, damit man es woanders einfügen kann; mehrere als Dateiliste.
    function kopiere(pfade) {
        if (pfade.length > 1) {
            Quickshell.execDetached(["sh", "-c", 'printf "%s\\r\\n" "$@" | wl-copy --type text/uri-list', "sh"].concat(pfade.map(url)));
            melde(Sprache.t("%1 Bilder kopiert", "%1 pictures copied").arg(pfade.length));
            return;
        }
        const p = pfade[0];
        const endung = p.slice(p.lastIndexOf(".") + 1).toLowerCase();
        const art = { jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", gif: "image/gif", webp: "image/webp", bmp: "image/bmp", tif: "image/tiff", tiff: "image/tiff", heic: "image/heic", heif: "image/heif", avif: "image/avif", jxl: "image/jxl" }[endung] ?? "application/octet-stream";
        Quickshell.execDetached(["sh", "-c", "exec wl-copy --type \"$2\" <\"$1\"", "sh", p, art]);
        melde(Sprache.t("Bild kopiert", "Image copied"));
    }
    // Rechtsklick auf eine Kachel oder im Betrachter
    function zeigeMenue(i, x, y, imBetrachter) {
        const e = alle[i];
        if (!e)
            return;
        const p = imBetrachter ? [e.p] : betroffen(i), einer = p.length === 1;
        const alleFav = p.every(x => sammlung.favoriten[x] === true);
        const album = seite.startsWith("album:") ? seite.slice(6) : "";
        menue.zeige(x, y, [
            { symbol: "open_in_full", text: Sprache.t("Öffnen", "Open"), tun: () => {
                    ansicht.stelle = i;
                    ansicht.forceActiveFocus();
                }, aus: imBetrachter || !einer },
            { symbol: "favorite", text: alleFav ? Sprache.t("Aus den Favoriten", "Remove from favourites") : Sprache.t("Zu den Favoriten", "Add to favourites"), taste: einer ? "F" : "", tun: () => favorit(p) },
            { symbol: "photo_album", text: Sprache.t("Zu Album hinzufügen …", "Add to album …"), tun: () => albumMenue(p, x, y) },
            { symbol: "remove_circle_outline", text: Sprache.t("Aus diesem Album entfernen", "Remove from this album"), aus: album === "", tun: () => {
                    sammlung.heraus(album, p);
                    waehleNichts();
                } },
            null,
            { symbol: "tune", text: Sprache.t("Bearbeiten", "Edit"), aus: !einer, tun: () => {
                    ansicht.stelle = i;
                    ansicht.bearbeitet = true;
                    ansicht.forceActiveFocus();
                } },
            { symbol: "slideshow", text: Sprache.t("Diashow ab hier", "Slideshow from here"), aus: !einer, tun: () => {
                    ansicht.stelle = i;
                    ansicht.diashow = true;
                    ansicht.forceActiveFocus();
                } },
            { symbol: "wallpaper", text: Sprache.t("Als Hintergrund", "Set as wallpaper"), aus: !einer, tun: () => hintergrund(e.p) },
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), taste: "F2", aus: !einer, tun: () => umbenennen(e.p) },
            { symbol: "content_copy", text: einer ? Sprache.t("Kopieren", "Copy") : Sprache.t("%1 Bilder kopieren", "Copy %1 pictures").arg(p.length), tun: () => kopiere(p) },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), aus: !einer, tun: () => Quickshell.execDetached(["orchard-app", "dateien", e.p]) },
            null,
            { symbol: "delete", text: einer ? Sprache.t("In den Papierkorb", "Move to trash") : Sprache.t("%1 Bilder in den Papierkorb", "Move %1 pictures to trash").arg(p.length), gefahr: true, tun: () => wegwerfen(p) }
        ], 270);
    }
    function insRaster() {
        if (alle.length === 0)
            return;
        raster.forceActiveFocus();
        raster.fokus = 0;
        raster.tastatur = true;
        raster.zeige(0);
    }
    function ordnerWaehlen() {
        ordnerFrage.auf();
    }

    // --- Duplikate ---
    property var duplikatGruppen: [] // [{ art, bilder }]
    function sucheDuplikate() {
        if (ordner === "" || vonAussen)
            return;
        suchtDuplikate = true;
        duplikatStand = "";
        dupRuf.rufe(["orchard-fotos", "duplikate", "-"], JSON.stringify({ ordner: ordner }));
    }
    // Aus den Gruppen (Pfadlisten) die Einträge für das Raster: je Gruppe ein Kopf, das erste Bild bleibt.
    function setzeDuplikate(nochDa, gruppen) {
        const da = {}, ok = {};
        for (const e of bibliothek)
            da[e.p] = e;
        for (const p of nochDa ?? Object.keys(da))
            ok[p] = true;
        const l = [], rest = [];
        let weg = 0;
        for (const g of gruppen) {
            const b = g.bilder.filter(p => da[p] !== undefined && ok[p]);
            if (b.length < 2)
                continue;
            rest.push({ art: g.art, bilder: b });
            const kopf = g.art === "gleich" ? Sprache.t("%1 gleiche Bilder", "%1 identical pictures").arg(b.length) : Sprache.t("%1 ähnliche Bilder", "%1 similar pictures").arg(b.length);
            b.forEach((p, k) => l.push(Object.assign({}, da[p], { g: rest.length, gt: kopf, behalten: k === 0 })));
            weg += b.length - 1;
        }
        duplikatGruppen = rest;
        duplikate = l;
        duplikatZahl = weg;
    }
    function raeumeGruppe(von, bis) {
        const p = alle.slice(von, bis).filter(e => !e.behalten).map(e => e.p);
        rueckfrage.frage(Sprache.t("Duplikate entfernen?", "Remove duplicates?"), Sprache.t("Das markierte Bild bleibt, %1 weitere kommen in den Papierkorb.", "The marked picture stays, %1 others go to the trash.").arg(p.length), Sprache.t("Entfernen", "Remove"), true, () => wegwerfen(p));
    }
    function raeumeAlle() {
        const p = duplikate.filter(e => !e.behalten).map(e => e.p);
        if (p.length === 0)
            return;
        rueckfrage.frage(Sprache.t("Alle Duplikate entfernen?", "Remove all duplicates?"), Sprache.t("Aus jeder Gruppe bleibt das markierte Bild (größte Auflösung), %1 Bilder kommen in den Papierkorb. Von dort lassen sie sich wiederherstellen.", "One marked picture (highest resolution) stays in each group, %1 pictures go to the trash. They can be restored from there.").arg(p.length), Sprache.t("Entfernen", "Remove"), true, () => wegwerfen(p));
    }
    Ruf {
        id: dupRuf
        onZeile: o => {
            if (o.stand !== undefined)
                wurzel.duplikatStand = Sprache.t("Prüft %1 von %2 …", "Checking %1 of %2 …").arg(o.stand).arg(o.gesamt);
            if (o.gruppen) {
                wurzel.setzeDuplikate(null, o.gruppen);
                wurzel._duplikateFrisch = true;
            }
        }
        onFertig: (code, m) => {
            wurzel.suchtDuplikate = false;
            wurzel.duplikatStand = "";
            if (code !== 0)
                wurzel.melde(m);
        }
    }

    Timer {
        id: weg
        interval: 3000
        onTriggered: wurzel.meldung = ""
    }
    Ruf {
        id: liste
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                const l = neu;
                if (wurzel.vonAussen)
                    l.sort((a, b) => a.p.localeCompare(b.p, undefined, { numeric: true }));
                else
                    l.sort((a, b) => b.d - a.d);
                wurzel.bibliothek = l;
                wurzel.geladen = true;
                if (wurzel.duplikatGruppen.length > 0)
                    wurzel.setzeDuplikate(null, wurzel.duplikatGruppen);
                wurzel.zeigeOffen();
            }
        }
        onFertig: (code, m) => {
            neu = [];
            wurzel.geladen = true;
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: wandler
        onZeile: o => {
            if (o.pfad)
                ansicht.ersatz = o.pfad;
        }
    }
    Ruf {
        id: rufe
        reihe: true
        onZeile: o => {
            if (o.pfad) {
                wurzel._oeffnen = o.pfad;
                wurzel.geladen = false;
                wurzel.lies();
                wurzel.melde(Sprache.t("Als Kopie gespeichert", "Saved as a copy"));
            }
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    // Läuft, solange das Fenster offen ist, und rechnet nur, worum gebeten wird.
    Process {
        id: vorschauer
        command: ["orchard-fotos", "vorschau", "-"]
        stdinEnabled: true
        onStarted: {
            write(wurzel._bitten);
            wurzel._bitten = "";
        }
        stdout: SplitParser {
            onRead: z => {
                try {
                    const o = JSON.parse(z);
                    if (o.v) {
                        wurzel.karte[o.p] = o.v;
                        neuZeichnen.restart();
                    }
                } catch (e) {}
            }
        }
    }
    Timer {
        id: neuZeichnen
        interval: 120
        onTriggered: wurzel.stand++
    }

    // --- Raster --- (Titel und Knöpfe stehen in der Werkzeugleiste des Fensters)
    Raster {
        id: raster
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            // Bündig mit dem Titel der Werkzeugleiste
            leftMargin: Rahmen.rand
            rightMargin: Rahmen.rand
        }
        fotos: wurzel
        gliederung: wurzel.gliederung
        zeitleiste: Einstellungen.wert("fotos.zeitleiste", true) === true
        gruppenKnopf: wurzel.seite === "duplikate" ? Sprache.t("Übrige entfernen", "Remove others") : ""
        focus: true
        onMenue: (i, x, y) => {
            const p = raster.mapToItem(wurzel, x, y);
            wurzel.zeigeMenue(i, p.x, p.y, false);
        }
        onOeffne: i => {
            ansicht.stelle = i;
            ansicht.forceActiveFocus();
        }
        onGruppenAktion: (von, bis) => wurzel.raeumeGruppe(von, bis)
        Keys.onPressed: k => {
            const strg = k.modifiers & Qt.ControlModifier, umschalt = (k.modifiers & Qt.ShiftModifier) !== 0;
            const richtung = ({ [Qt.Key_Left]: "links", [Qt.Key_Right]: "rechts", [Qt.Key_Up]: "hoch", [Qt.Key_Down]: "runter", [Qt.Key_PageUp]: "seiteHoch", [Qt.Key_PageDown]: "seiteRunter", [Qt.Key_Home]: "anfang", [Qt.Key_End]: "ende" })[k.key];
            const f = fokus >= 0 && fokus < wurzel.alle.length ? fokus : -1;
            if (richtung && !strg)
                bewege(richtung, umschalt);
            else if (strg && k.key === Qt.Key_F)
                wurzel.sucheGewuenscht();
            else if ((k.key === Qt.Key_Return || k.key === Qt.Key_Enter) && wurzel.alle.length > 0)
                oeffne(f >= 0 ? f : 0);
            else if (k.key === Qt.Key_Space && f >= 0 && wurzel.waehlt)
                wurzel.waehle(f);
            else if (k.key === Qt.Key_Space && f >= 0)
                oeffne(f);
            else if (k.key === Qt.Key_F2 && wurzel.gewaehltZahl <= 1 && (f >= 0 || wurzel.gewaehltZahl === 1))
                wurzel.umbenennen(wurzel.gewaehltZahl === 1 ? wurzel.gewaehlte()[0] : wurzel.alle[f].p);
            else if (k.key === Qt.Key_Escape && !wurzel.waehlt && wurzel.suche !== "")
                wurzel.sucheLeeren();
            else if (strg && (k.key === Qt.Key_Plus || k.key === Qt.Key_Equal) && groesse < 300)
                groesse += 40;
            else if (strg && k.key === Qt.Key_Minus && groesse > 100)
                groesse -= 40;
            else if (strg && k.key === Qt.Key_A)
                wurzel.waehleAlle();
            else if (k.key === Qt.Key_Escape && wurzel.waehlt)
                wurzel.waehleNichts();
            else if (k.key === Qt.Key_Delete && wurzel.gewaehltZahl > 0)
                wurzel.wegwerfen(wurzel.gewaehlte());
            else if (k.key === Qt.Key_F && !strg && wurzel.gewaehltZahl > 0)
                wurzel.favorit(wurzel.gewaehlte());
            else if (k.key === Qt.Key_F && !strg && f >= 0)
                wurzel.favorit([wurzel.alle[f].p]);
            else if (k.key === Qt.Key_Delete && f >= 0)
                wurzel.wegwerfen([wurzel.alle[f].p]);
            else
                return;
            k.accepted = true;
        }
    }

    // Leer
    Leer {
        anchors.centerIn: parent
        readonly property bool album: wurzel.seite.startsWith("album:")
        readonly property bool sucht: wurzel.suche.trim() !== "" && wurzel.seite !== "duplikate"
        visible: wurzel.geladen && wurzel.alle.length === 0 && !(wurzel.seite === "duplikate" && wurzel.suchtDuplikate)
        symbol: sucht ? "search_off" : wurzel.vonAussen ? "photo_library" : ({ bildschirmfotos: "screenshot_monitor", favoriten: "favorite", duplikate: "verified" })[wurzel.seite] ?? (album ? "photo_album" : wurzel.seite.startsWith("ordner:") ? "folder" : "photo_library")
        titel: sucht ? Sprache.t("Keine Treffer", "No results") : wurzel.vonAussen ? Sprache.t("Keine Bilder in diesem Ordner", "No pictures in this folder") : wurzel.seite === "bildschirmfotos" ? Sprache.t("Noch keine Bildschirmfotos", "No screenshots yet") : wurzel.seite === "favoriten" ? Sprache.t("Noch keine Favoriten", "No favourites yet") : wurzel.seite === "duplikate" ? Sprache.t("Keine Duplikate", "No duplicates") : album ? Sprache.t("Dieses Album ist leer", "This album is empty") : Sprache.t("Noch keine Bilder", "No pictures yet")
        text: sucht ? Sprache.t("Nichts passt zu „%1“. Gesucht wird in Namen, Ordnern und Daten, z. B. „august 2025“ oder „favorit“.", "Nothing matches “%1”. Names, folders and dates are searched, e.g. “august 2025” or “favourite”.").arg(wurzel.suche.trim()) : wurzel.seite === "bildschirmfotos" ? Sprache.t("Bildschirmfotos aus %1 und Bilder, deren Name mit „Bildschirmfoto“ oder „Screenshot“ beginnt, erscheinen hier.", "Screenshots from %1 and pictures whose name starts with “Screenshot” appear here.").arg(wurzel.fotoOrdner.replace(wurzel.heim, "~").replace(/\/$/, "")) : wurzel.seite === "favoriten" ? Sprache.t("Ein Herz im Betrachter oder F markiert ein Bild als Favorit.", "A heart in the viewer or F marks a picture as a favourite.") : wurzel.seite === "duplikate" ? Sprache.t("Kein Bild liegt doppelt oder fast gleich in %1.", "No picture appears twice or nearly the same in %1.").arg(wurzel.ordner.replace(wurzel.heim, "~")) : album ? Sprache.t("In der Mediathek Bilder auswählen (Strg+Klick) und „Zu Album hinzufügen“ wählen.", "Select pictures in the library (Ctrl+click) and choose “Add to album”.") : Sprache.t("Fotos zeigt alle Bilder in %1 und seinen Unterordnern.", "Photos shows every picture in %1 and its subfolders.").arg(wurzel.ordner.replace(wurzel.heim, "~"))
        knopf: sucht ? Sprache.t("Suche leeren", "Clear search") : !wurzel.vonAussen && wurzel.seite === "mediathek" ? Sprache.t("Anderen Ordner wählen …", "Choose another folder …") : wurzel.seite === "duplikate" ? Sprache.t("Noch einmal suchen", "Search again") : ""
        knopfSymbol: sucht ? "close" : wurzel.seite === "duplikate" ? "refresh" : "folder_open"
        onGedrueckt: sucht ? wurzel.sucheLeeren() : wurzel.seite === "duplikate" ? wurzel.sucheDuplikate() : wurzel.ordnerWaehlen()
    }
    // Duplikate werden gesucht
    Column {
        anchors.centerIn: parent
        visible: wurzel.seite === "duplikate" && wurzel.suchtDuplikate && wurzel.duplikate.length === 0
        spacing: 12
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "manage_search"
            groesse: 56
            color: Optik.leise
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Sucht gleiche und ähnliche Bilder …", "Looking for identical and similar pictures …")
            stufe: "ueberschrift"
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: wurzel.duplikatStand
            stufe: "klein"
        }
    }

    Ansicht {
        id: ansicht
        anchors.fill: parent
        fotos: wurzel
        knopfBreite: wurzel.knopfBreite
        onZu: {
            raster.fokus = stelle;
            raster.zeige(stelle);
            stelle = -1;
            diashow = false;
            bearbeitet = false;
            raster.forceActiveFocus();
        }
    }

    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: !ansicht.visible ? 22 : ansicht.film.visible ? 140 : 84
        width: meldungText.implicitWidth + 36
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            text: wurzel.meldung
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
    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Bilderordner", "Pictures folder")
        Ordnerwahl {
            width: parent.width
            titel: Sprache.t("Bilderordner wählen", "Choose the pictures folder")
            pfad: wurzel.einstellung
            onGewaehlt: p => {
                Einstellungen.setze("fotos.ordner", p);
                ordnerFrage.zu();
            }
        }
        Knopf {
            anchors.right: parent.right
            text: Sprache.t("Fertig", "Done")
            onGedrueckt: ordnerFrage.zu()
        }
    }
}
