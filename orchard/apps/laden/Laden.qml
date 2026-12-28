import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "katalog.js" as K

// Programme holen wie ein Laden. Der ganze Katalog (AppStream aus Arch + Flathub, orchard-laden index) liegt als
// eine Datei im Zwischenspeicher, wird im Hintergrund aktuell gehalten und hier einmal gelesen; Kategorien, Listen
// und Bereiche (Treiber, Schriften, Themes, Erweiterungen) zeigen ihn als Raster, das nur Sichtbares baut.
// Fehlt der Katalog, bleibt die kuratierte Auswahl: Entdecken mit Kategorien und Karten, je Kategorie eine Seite,
// „Dienste & Erweiterungen“ (VPN, Drucker, Schriften, Hintergründe, Bausteine der Oberfläche),
// Suche über Arch, AUR und Flathub mit „Programmen“ vorn und eingeklappten „Weiteren Paketen“, Installiert und Updates.
// Arch-Pakete installieren sich hier mit Fortschritt (eine Passwortfrage über pkexec, feste Argumente);
// AUR, Flatpak und jedes Entfernen laufen sichtbar im Terminal, dort fragt pacman bzw. yay selbst nach.
Item {
    id: wurzel

    property string seite: "entdecken" // entdecken | k:<Kategorie> | liste:<beliebt|top|neu|passt> | b:<Bereich> | kat:<Thema> | dienste | installiert | updates
    signal seiteWunsch(string id) // laden.qml stellt die Seite in der Seitenleiste um
    property var katalog: ({ kategorien: {}, apps: {}, erweiterungen: [] })
    property var themen: []
    property var dienste: []
    property string drucker: "fehlt" // an | aus | fehlt
    property var bildpakete: [] // installierte Hintergrund-Pakete
    property string aur: ""
    property bool flatpak: false
    property bool geladen: false
    property bool ohneListe: false
    property var treffer: null // null = keine Suche
    property bool sucht: false
    property bool weitereAuf: false
    property var installiert: []
    property bool installiertGeladen: false
    property var updates: null
    property bool updatesSucht: false
    property bool updatesLos: false
    property var offen: null
    property string wartet: "" // Paket, für das gerade ein Terminal läuft
    property string holt: "" // Paket, das gerade über pkexec kommt
    property int prozent: -1
    property var holEintrag: null
    property bool holImTerminal: false // keine Passwortabfrage möglich → Terminal
    property string suchtext: "" // aus der Werkzeugleiste
    property string meldung: ""
    readonly property bool beschaeftigt: holt !== "" || wartet !== ""
    readonly property string frage: suchtext.trim()
    readonly property string kategorie: seite.startsWith("kat:") ? seite.slice(4) : ""
    readonly property bool imRaster: katalogDa && (seite.startsWith("k:") || seite.startsWith("liste:") || seite.startsWith("b:"))
    readonly property bool imLaden: seite === "entdecken" || kategorie !== "" || seite === "dienste" || imRaster
    readonly property bool sucheAktiv: imLaden && frage.length >= 2

    // --- Katalog ---
    property var kat: null // {fakten, kategorien, apps, bereiche, gruppen, quellen}
    property var p: ({}) // Spaltennummern der Zeilen
    property var heu: [] // Suchtext je Zeile
    property var nachPaket: ({}) // "quelle:paket" → Zeile, für Karten aus der Vorschlagsliste
    property var paketeDa: ({})
    property var flatpakMenge: ({})
    property var lokal: [] // Suchtreffer aus dem Katalog (sofort, ohne Helfer)
    property bool indexLaeuft: false
    property string sortierung: "beliebt"
    property bool nurGut: false // Raster: nur, was bei dir gut läuft (grüne Ampel)
    // Der Rechner in einer Zeile: „Intel Core i3-6006U · 7,6 GB Arbeitsspeicher · Intel-Grafik · 58 GB frei“
    readonly property string geraet: {
        const f = kat?.fakten;
        if (!f)
            return "";
        const gb = mb => (Math.round(mb / 1024 * 10) / 10).toLocaleString(Sprache.gebiet, "f", mb >= 10240 ? 0 : 1).replace(/[,.]0$/, "") + " GB";
        const teile = [];
        const cpu = String(f.cpu ?? "").replace(/\(R\)|\(TM\)|CPU|Processor|@.*$/g, "").replace(/\s+/g, " ").trim();
        if (cpu !== "")
            teile.push(cpu);
        if (f.ram)
            teile.push(Sprache.t("%1 Arbeitsspeicher", "%1 memory").arg(gb(f.ram)));
        const g = ({
                intel: Sprache.t("Intel-Grafik", "Intel graphics"),
                amd: Sprache.t("AMD-Grafik", "AMD graphics"),
                nvidia: Sprache.t("NVIDIA-Grafik", "NVIDIA graphics")
            })[f.gpu ?? ""];
        if (g)
            teile.push(g);
        if (f.frei)
            teile.push(Sprache.t("%1 frei", "%1 free").arg(gb(f.frei)));
        return teile.join(" · ");
    }
    property string pille: ""
    readonly property bool katalogDa: kat !== null && (kat.apps?.length ?? 0) > 0
    readonly property bool ampelAn: Einstellungen.wert("laden.ampel", true)
    readonly property bool mitFlathub: Einstellungen.wert("laden.flathub", true)
    readonly property bool mitNetz: Einstellungen.wert("laden.netz", true)
    readonly property string katalogDatei: (Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache") + "/orchard/laden-katalog.json"
    readonly property real _anfang: Date.now()
    onMitFlathubChanged: indexStarten(false)
    onMitNetzChanged: indexStarten(false)
    // Bereiche in Seitenleiste und auf „Entdecken“
    readonly property var bereichSeiten: !katalogDa ? [] : [
        { id: "b:treiber", symbol: "memory", de: "Treiber", en: "Drivers", anzahl: kat.bereiche?.treiber?.length ?? 0, einheit_de: "%1 Treiber", einheit_en: "%1 drivers" },
        { id: "b:schriften", symbol: "font_download", de: "Schriften", en: "Fonts", anzahl: kat.bereiche?.schriften?.length ?? 0, einheit_de: "%1 Schriften", einheit_en: "%1 fonts" },
        { id: "b:themes", symbol: "palette", de: "Themes", en: "Themes", anzahl: kat.bereiche?.themes?.length ?? 0, einheit_de: "%1 Themes", einheit_en: "%1 themes" },
        { id: "b:erweiterungen", symbol: "extension", de: "Erweiterungen", en: "Extensions", anzahl: kat.bereiche?.erweiterungen?.length ?? 0, einheit_de: "%1 Erweiterungen", einheit_en: "%1 extensions" },
        { id: "dienste", symbol: "hub", de: "Dienste & Extras", en: "Services & add-ons", unter_de: "VPN, Drucker, Bluetooth …", unter_en: "VPN, printers, Bluetooth …" }
    ].filter(b => b.id === "dienste" ? dienste.length > 0 : b.anzahl > 0)
    // Was die Rasterseite zeigt (Zeilen, Kopf, Pillen)
    readonly property var raster: {
        if (!imRaster)
            return null;
        if (seite.startsWith("k:")) {
            const k = (kat.kategorien ?? []).find(x => x.id === seite.slice(2));
            if (!k)
                return null;
            const ohne = k.anzahl - k.unter.reduce((s, u) => s + u.anzahl, 0);
            return {
                symbol: k.symbol, titel: Sprache.t(k.de, k.en), zeile: "", sortierbar: true,
                pillen: [["", "Alle", "All", k.anzahl]].concat(k.unter.map(u => [u.id, u.de, u.en, u.anzahl])).concat(ohne > 0 && k.unter.length > 0 ? [["-", "Weitere", "More", ohne]] : []),
                zeilen: K.nurGruen(K.sortiere(K.filtere(kat.apps, p, k.id, pille), p, sortierung), p, nurGut)
            };
        }
        if (seite.startsWith("liste:")) {
            const art = seite.slice(6);
            const kopf = ({
                    beliebt: ["local_fire_department", "Beliebt", "Popular", "Was die meisten installieren – aus Arch und Flathub.", "What most people install – from Arch and Flathub."],
                    top: ["star", "Top bewertet", "Top rated", "Die meisten Sterne bei vielen Stimmen (odrs.gnome.org).", "Most stars with many votes (odrs.gnome.org)."],
                    neu: ["new_releases", "Neu", "New", "Gerade auf Flathub erschienen.", "Just arrived on Flathub."],
                    passt: ["laptop_chromebook", "Passt gut zu deinem Laptop", "A good fit for your laptop", "Leicht, flüssig, unter Wayland zu Hause – geschätzt für deinen Rechner.", "Light, smooth, at home on Wayland – estimated for your computer."]
                })[art] ?? ["apps", art, art, "", ""];
            return { symbol: kopf[0], titel: Sprache.t(kopf[1], kopf[2]), zeile: Sprache.t(kopf[3], kopf[4]), sortierbar: false, pillen: [], zeilen: K.nurGruen(wurzel.liste(art), p, nurGut && art !== "passt") };
        }
        const b = seite.slice(2);
        const alle = kat.bereiche?.[b] ?? [];
        const gruppen = kat.gruppen?.[b] ?? [];
        const zaehle = id => alle.filter(z => z[p.unter] === id).length;
        let pillen = [["", "Alle", "All", alle.length]];
        let zeilen = alle;
        if (b === "treiber") {
            const empf = alle.filter(z => String(z[p.merk]).indexOf("r") >= 0);
            pillen = (empf.length > 0 ? [["r", "Für dein Gerät", "For your device", empf.length]] : []).concat(pillen);
            const wahl = pille === "" && empf.length > 0 && !_pilleGesetzt ? "r" : pille;
            zeilen = wahl === "r" ? empf : alle;
        }
        if (b === "erweiterungen") {
            // Die Programme mit den meisten Erweiterungen als Pillen
            const n = {};
            alle.forEach(z => n[z[p.unter]] = (n[z[p.unter]] ?? 0) + 1);
            const namen = {};
            alle.forEach(z => namen[z[p.unter]] = String(z[p.grund]).replace(/^(Für|For) /, ""));
            pillen = pillen.concat(Object.keys(n).sort((a, c) => n[c] - n[a]).slice(0, 8).map(id => [id, namen[id], namen[id], n[id]]));
        } else
            pillen = pillen.concat(gruppen.map(g => [g.id, g.de, g.en, zaehle(g.id)]).filter(x => x[3] > 0));
        if (pille !== "" && pille !== "r")
            zeilen = alle.filter(z => z[p.unter] === pille);
        const kopf = ({
                treiber: ["memory", "Treiber", "Drivers", "Grafik, Ton, WLAN, Akku und Drucker – oben, was zu deinem Gerät passt.", "Graphics, sound, Wi-Fi, battery and printers – first what fits your device."],
                schriften: ["font_download", "Schriften", "Fonts", "Neue Schriften stehen danach überall zur Wahl, auch unter Einstellungen → Schrift.", "New fonts can then be chosen everywhere, also under Settings → Fonts."],
                themes: ["palette", "Themes", "Themes", "Symbole, Mauszeiger und Fensterfarben für Programme aus GTK und Qt.", "Icons, cursors and window colours for GTK and Qt programs."],
                erweiterungen: ["extension", "Erweiterungen", "Extensions", "Zusätze für Programme, die du schon kennst. Bausteine der Oberfläche schaltest du unter Dienste & Extras.", "Add-ons for programs you know. Switch parts of the interface under Services & add-ons."]
            })[b] ?? ["apps", b, b, "", ""];
        const f = kat.fakten ?? {};
        const erkannt = [f.cpu_hersteller === "intel" ? Sprache.t("Intel-Prozessor", "Intel processor") : f.cpu_hersteller === "amd" ? Sprache.t("AMD-Prozessor", "AMD processor") : "", ({
                    intel: Sprache.t("Intel-Grafik", "Intel graphics"),
                    amd: Sprache.t("AMD-Grafik", "AMD graphics"),
                    nvidia: Sprache.t("NVIDIA-Grafik", "NVIDIA graphics")
                })[f.gpu ?? ""] ?? "", f.akku ? Sprache.t("Akku", "battery") : "", f.bluetooth ? "Bluetooth" : ""].filter(x => x !== "");
        const hinweis = ({
                treiber: erkannt.length > 0 ? [Sprache.t("Erkannt: ", "Detected: ") + erkannt.join(" · ") + Sprache.t(". „Für dein Gerät“ zeigt, was dazu passt – installiert wird mit einer Passwortfrage.", ". “For your device” shows what fits – it installs with one password prompt."), "developer_board"] : null,
                themes: [Sprache.t("Noch mehr Themes gibt es im AUR – such oben einfach nach „theme“.", "Even more themes are in the AUR – just search for “theme” above."), "search"],
                schriften: [Sprache.t("Wähle danach unter Einstellungen → Schrift, welche Schrift Orchard nimmt.", "Then choose under Settings → Fonts which font Orchard uses."), "text_fields"]
            })[b] ?? null;
        return { symbol: kopf[0], titel: Sprache.t(kopf[1], kopf[2]), zeile: Sprache.t(kopf[3], kopf[4]), sortierbar: false, pillen: pillen, zeilen: zeilen, pille: b === "treiber" && pille === "" && !_pilleGesetzt && pillen[0][0] === "r" ? "r" : pille, hinweis: hinweis };
    }
    property bool _pilleGesetzt: false
    // Suchtreffer: erst der Katalog (sofort), dann was der Helfer zusätzlich findet (AUR, weitere Arch-Pakete)
    readonly property var suchProgramme: {
        if (!sucheAktiv)
            return [];
        const l = lokal.map(z => eintrag(z));
        const schon = {};
        l.forEach(e => {
            schon[e.quelle + ":" + e.paket] = true;
            if (e.fp)
                schon["flatpak:" + e.fp] = true;
        });
        return l.concat((treffer ?? []).filter(t => t.programm !== false && !schon[t.quelle + ":" + t.paket]));
    }
    readonly property bool bewertungen: Einstellungen.wert("laden.bewertungen", true)
    // Für die Seitenleiste: eine Seite je Kategorie, in der Reihenfolge der Vorschlagsliste
    readonly property var kategorieSeiten: themen.map(t => ({
                id: "kat:" + t.name,
                symbol: katalog.kategorien?.[t.name]?.symbol ?? "apps",
                de: katalog.kategorien?.[t.name]?.de ?? t.name,
                en: katalog.kategorien?.[t.name]?.en ?? t.name
            }))
    readonly property var installiertGezeigt: frage.length < 2 ? installiert : installiert.filter(t => (t.name + " " + t.paket + " " + (t.text ?? "")).toLowerCase().includes(frage.toLowerCase()))
    readonly property int updateZahl: updates ? (updates.arch?.pakete?.length ?? 0) + (updates.aur?.pakete?.length ?? 0) + (updates.flatpak?.pakete?.length ?? 0) : 0
    onSuchtextChanged: {
        tipper.restart();
        lokalSucher.restart();
    }

    // --- Katalog lesen und rechnen ---
    function eintrag(z) {
        const e = K.eintrag(z, p, paketeDa, flatpakMenge);
        if (K.istBereich(e))
            e.symbol = K.bereichSymbol(e.kat, e.unter, kat?.gruppen?.treiber);
        return e;
    }
    function liste(art) {
        return katalogDa ? K.sortiere(kat.apps, p, art) : [];
    }
    // Katalogangaben zu einem Eintrag aus der Vorschlagsliste (Sterne, Ampel), sonst null
    function ausKatalog(e) {
        if (!katalogDa || !e)
            return null;
        const z = nachPaket[e.quelle + ":" + e.paket];
        return z ? eintrag(z) : null;
    }
    function waehleSeite(id) {
        seiteWunsch(id);
    }
    function indexStarten(neu) {
        indexLaeuft = true;
        indexRuf.rufe(["orchard-laden", "index", "-"], JSON.stringify({ flathub: mitFlathub, netz: mitNetz, neu: neu === true }));
    }
    function katalogLesen(roh) {
        const t0 = Date.now();
        const nl = roh.indexOf("\n");
        let k;
        try {
            k = JSON.parse(nl >= 0 ? roh.slice(nl + 1) : roh);
        } catch (e) {
            console.warn("laden: Katalog nicht lesbar");
            return;
        }
        if (!k || !Array.isArray(k.apps) || !Array.isArray(k.felder))
            return;
        const sp = K.spalten(k.felder);
        const np = {};
        for (const z of k.apps)
            np[z[sp.quelle] + ":" + z[sp.paket]] = z;
        for (const b of Object.values(k.bereiche ?? {}))
            for (const z of b)
                np[z[sp.quelle] + ":" + z[sp.paket]] = np[z[sp.quelle] + ":" + z[sp.paket]] ?? z;
        p = sp;
        heu = K.heuhaufen(k.apps, sp);
        nachPaket = np;
        kat = k;
        console.info("laden: Katalog mit " + k.apps.length + " Programmen, gelesen in " + (Date.now() - t0) + " ms, bereit " + (Date.now() - _anfang) + " ms nach dem Start");
        if (sucheAktiv)
            lokalSucher.restart();
        Qt.callLater(gc); // Reste des Einlesens (Text, Zwischenlisten) gleich freigeben
    }

    // --- Was die Karten und Zeilen brauchen ---
    function beschreibung(e) {
        const k = katalog.apps?.[e.id];
        return k ? Sprache.t(k.de, k.en) : e.text ?? "";
    }
    function kategorieName(k) {
        const x = katalog.kategorien?.[k];
        return x ? Sprache.t(x.de, x.en) : k;
    }
    function eintragFuer(e) {
        return DesktopEntries.heuristicLookup(e.id || e.paket) ?? DesktopEntries.heuristicLookup(e.paket);
    }
    // Die Starter laden nach dem Fenster; über die Anzahl rechnen die Knöpfe neu, sobald sie da sind.
    readonly property int _starter: DesktopEntries.applications.values.length
    function kannOeffnen(e) {
        return _starter >= 0 && eintragFuer(e) !== null;
    }
    // Installierte Programme heißen wie ihr Starter („Kitty“ statt „kitty“).
    function anzeigeName(e) {
        const d = _starter >= 0 && e.da && e.programm !== false ? eintragFuer(e) : null;
        return d?.name || e.name;
    }
    function programmOeffnen(e) {
        const d = eintragFuer(e);
        if (d)
            d.execute();
    }
    function start() {
        anfang.rufe(["orchard-laden", "start", "-"], "{}");
    }
    function oeffne(e) {
        offen = e;
        detail.d = null;
        info.rufe(["orchard-laden", "details", "-"], JSON.stringify({ quelle: e.quelle, paket: e.paket, bewertung: bewertungen }));
    }
    // Arch-Pakete direkt mit Fortschritt, alles andere im Terminal.
    function hole(e) {
        if (beschaeftigt)
            return;
        if (e.quelle === "repo") {
            holt = e.paket;
            holEintrag = e;
            holImTerminal = false;
            prozent = 0;
            holer.rufe(["orchard-laden", "hole", "-"], JSON.stringify({ paket: e.paket }));
        } else
            terminal_(e, "installiere");
    }
    // Entfernen nur nach Rückfrage hier – und im Terminal fragt pacman bzw. yay noch einmal (nie --noconfirm).
    function entferne(e) {
        rueckfrage.frage(Sprache.t("%1 entfernen?", "Remove %1?").arg(anzeigeName(e)), Sprache.t("Das Programm und Pakete, die nur es brauchte, kommen weg. Deine eigenen Dateien bleiben. Im Terminal fragt die Paketverwaltung noch einmal nach.", "The program and packages only it needed are removed. Your own files stay. The package manager asks once more in the terminal."), Sprache.t("Entfernen", "Remove"), true, () => terminal_(e, "entferne"));
    }
    function terminal_(e, was) {
        if (beschaeftigt)
            return;
        wartet = e.paket;
        // setsid: das Terminal läuft weiter, auch wenn dieses Fenster vorher geschlossen wird.
        terminal.command = ["setsid", "-w", "kitty", "--class", "orchard-laden-terminal", "--title", (was === "installiere" ? Sprache.t("Installieren: ", "Installing: ") : Sprache.t("Entfernen: ", "Removing: ")) + e.paket, "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-laden", "tun", was, e.quelle, e.paket];
        terminal.running = true;
    }
    function frisch() {
        start();
        if (offen)
            info.rufe(["orchard-laden", "details", "-"], JSON.stringify({ quelle: offen.quelle, paket: offen.paket, bewertung: bewertungen }));
        if (seite === "installiert" || installiertGeladen)
            liste.rufe(["orchard-laden", "installiert", "-"], "{}");
        if (treffer !== null)
            tipper.restart();
    }
    function sucheUpdates() {
        updatesSucht = true;
        neues.rufe(["orchard-aktualisieren", "suche"], "");
    }
    function alleAktualisieren() {
        Quickshell.execDetached(["env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-aktualisieren", "los"]);
        updatesLos = true;
    }
    // Hintergrund-Pakete erscheinen im Bilder-Wähler, sobald ihr Ordner im Bilderordner verlinkt ist.
    function bilderEinbinden() {
        bildRuf.rufe(["orchard-laden", "bilder", "-"], JSON.stringify({ ordner: Bild.pfad(Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers")) }));
    }
    function druckerEinschalten() {
        druckRuf.rufe(["orchard-laden", "drucker", "-"], "{}");
    }
    function sichtbar(liste) {
        // Auf „Entdecken“ je Kategorie zwei Reihen, „Alle zeigen“ führt zur ganzen Seite.
        return kategorie === "" ? liste.slice(0, spalte.spalten * 2) : liste;
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }
    Component.onCompleted: {
        start();
        indexStarten(false);
    }
    onSeiteChanged: {
        offen = null;
        weitereAuf = false;
        pille = "";
        _pilleGesetzt = false;
        sortierung = "beliebt";
        nurGut = false;
        if (seite === "installiert")
            liste.rufe(["orchard-laden", "installiert", "-"], "{}");
        if (seite === "updates" && updates === null && !updatesSucht)
            sucheUpdates();
    }

    FileView {
        path: Qt.resolvedUrl("katalog.json").toString().replace("file://", "")
        onLoaded: {
            try {
                wurzel.katalog = JSON.parse(text());
            } catch (e) {
                console.warn("katalog.json ist kein gültiges JSON");
            }
        }
    }
    // Der Katalog: sofort aus dem Zwischenspeicher, nach einem neuen Index noch einmal
    FileView {
        id: katalogLeser
        path: wurzel.katalogDatei
        onLoaded: wurzel.katalogLesen(text())
    }
    Ruf {
        id: indexRuf
        onZeile: o => {
            if (o.fertig && (o.neu || !wurzel.katalogDa))
                katalogLeser.reload();
        }
        onFertig: wurzel.indexLaeuft = false
    }
    Timer {
        id: lokalSucher
        interval: 90
        onTriggered: wurzel.lokal = wurzel.sucheAktiv && wurzel.katalogDa ? K.suche(wurzel.kat.apps, wurzel.heu, wurzel.p, wurzel.frage, 60) : []
    }
    Timer {
        id: weg
        interval: 5000
        onTriggered: wurzel.meldung = ""
    }
    // Skelett-Karten erst, wenn die Antwort länger als 2 s braucht
    Timer {
        id: skelett
        interval: 2000
        running: !wurzel.geladen
    }
    Ruf {
        id: anfang
        onZeile: o => {
            wurzel.themen = o.themen ?? [];
            wurzel.dienste = o.dienste ?? [];
            wurzel.drucker = o.drucker ?? "fehlt";
            wurzel.bildpakete = o.bilder ?? [];
            wurzel.aur = o.aur ?? "";
            wurzel.flatpak = o.flatpak === true;
            wurzel.ohneListe = o.ohneListe === true;
            wurzel.paketeDa = K.menge(o.pakete);
            wurzel.flatpakMenge = K.menge(o.flatpaksDa);
            wurzel.geladen = true;
        }
        onFertig: wurzel.geladen = true
    }
    Ruf {
        id: sucher
        onZeile: o => {
            if (o.fertig) {
                wurzel.treffer = o.treffer;
                wurzel.sucht = false;
            }
        }
        onFertig: wurzel.sucht = false
    }
    Ruf {
        id: liste
        onZeile: o => {
            if (o.fertig) {
                wurzel.installiert = o.treffer;
                wurzel.installiertGeladen = true;
            }
        }
    }
    Ruf {
        id: info
        onZeile: o => {
            if (wurzel.offen && o.paket === wurzel.offen.paket)
                detail.d = o;
        }
    }
    Ruf {
        id: holer
        onZeile: o => {
            if (o.terminal === true)
                wurzel.holImTerminal = true;
            else if (o.prozent !== undefined)
                wurzel.prozent = o.prozent;
        }
        onFertig: (code, m) => {
            const name = wurzel.holt;
            wurzel.holt = "";
            wurzel.prozent = -1;
            if (code === 0) {
                Klang.spiele("mitteilung");
                if (wurzel.dienste.some(d => d.name === "Hintergründe" && d.apps.some(a => a.paket === name)))
                    wurzel.bilderEinbinden();
                wurzel.melde(Sprache.t("%1 ist installiert", "%1 is installed").arg(wurzel.holEintrag?.name ?? name));
            } else if (m !== "")
                wurzel.melde(m);
            if (code !== 0 && wurzel.holImTerminal && wurzel.holEintrag)
                wurzel.terminal_(wurzel.holEintrag, "installiere");
            else
                wurzel.frisch();
        }
    }
    Ruf {
        id: bildRuf
        onZeile: o => {
            if (o.fertig && (o.neu ?? []).length > 0)
                wurzel.melde(Sprache.t("Neu im Bilder-Wähler: %1", "New in the wallpaper picker: %1").arg(o.neu.join(", ")));
            else if (o.fertig)
                wurzel.melde(Sprache.t("Die Bilder sind schon im Bilder-Wähler.", "The pictures are already in the wallpaper picker."));
        }
        onFertig: (code, m) => {
            if (code !== 0 && m !== "")
                wurzel.melde(m);
        }
    }
    Ruf {
        id: druckRuf
        onZeile: o => {
            if (o.drucker)
                wurzel.drucker = o.drucker;
        }
        onFertig: (code, m) => {
            if (code === 0)
                wurzel.melde(Sprache.t("Der Druckdienst ist an.", "The printing service is on."));
            else if (m !== "")
                wurzel.melde(m);
        }
    }
    Ruf {
        id: neues
        onZeile: o => {
            if (o.ausgelassen === undefined)
                wurzel.updates = o;
            wurzel.updatesSucht = false;
        }
        onFertig: wurzel.updatesSucht = false
    }
    Timer {
        id: tipper
        interval: 350
        onTriggered: {
            if (!wurzel.imLaden)
                return;
            if (wurzel.frage.length < 2) {
                wurzel.treffer = null;
                wurzel.weitereAuf = false;
                return;
            }
            wurzel.sucht = true;
            sucher.rufe(["orchard-laden", "suche", "-"], JSON.stringify({ text: wurzel.frage }));
        }
    }
    Process {
        id: terminal
        onExited: {
            wurzel.wartet = "";
            wurzel.frisch();
        }
    }

    // --- Raster: ganze Kategorie, Liste oder Bereich (virtualisiert) ---
    KatalogSeite {
        id: rasterSeite
        anchors.fill: parent
        visible: wurzel.offen === null && wurzel.raster !== null && !wurzel.sucheAktiv
        laden: wurzel
        zeilen: wurzel.raster?.zeilen ?? []
        symbol: wurzel.raster?.symbol ?? "apps"
        titel: wurzel.raster?.titel ?? ""
        zeile: wurzel.raster?.zeile ?? ""
        pillen: wurzel.raster?.pillen ?? []
        pille: wurzel.raster?.pille ?? wurzel.pille
        sortierbar: wurzel.raster?.sortierbar ?? false
        hinweis: wurzel.raster?.hinweis?.[0] ?? ""
        hinweisSymbol: wurzel.raster?.hinweis?.[1] ?? "info"
        sortierung: wurzel.sortierung
        filterbar: wurzel.ampelAn && !wurzel.seite.startsWith("b:") && wurzel.seite !== "liste:passt"
        nurGut: wurzel.nurGut
        onNurGutUmgeschaltet: wurzel.nurGut = !wurzel.nurGut
        onPilleGewaehlt: id => {
            wurzel._pilleGesetzt = true;
            wurzel.pille = id;
        }
        onSortiert: art => wurzel.sortierung = art
    }
    Leer {
        anchors.centerIn: rasterSeite
        visible: rasterSeite.visible && rasterSeite.zeilen.length === 0
        symbol: "inventory_2"
        titel: Sprache.t("Hier ist nichts", "Nothing here")
        text: wurzel.sortierung === "neu" ? Sprache.t("„Neu“ kennt nur Programme von Flathub – stell oben eine andere Sortierung ein.", "“New” only knows programs from Flathub – pick another order above.") : wurzel.sortierung === "top" ? Sprache.t("Noch zu wenige Bewertungen – stell oben eine andere Sortierung ein.", "Not enough ratings yet – pick another order above.") : Sprache.t("Für diese Auswahl gibt es nichts.", "There is nothing for this selection.")
    }
    // Seite aus dem Katalog, der (noch) fehlt
    Leer {
        anchors.centerIn: parent
        visible: wurzel.offen === null && !wurzel.katalogDa && (wurzel.seite.startsWith("k:") || wurzel.seite.startsWith("liste:") || wurzel.seite.startsWith("b:"))
        symbol: wurzel.indexLaeuft ? "hourglass_top" : "cloud_off"
        titel: wurzel.indexLaeuft ? Sprache.t("Der Katalog wird gebaut …", "Building the catalogue …") : Sprache.t("Kein Katalog", "No catalogue")
        text: wurzel.indexLaeuft ? Sprache.t("Beim ersten Mal dauert das etwa eine halbe Minute.", "The first time takes about half a minute.") : Sprache.t("Es fehlen AppStream-Daten (Paket archlinux-appstream-data) und Netz für Flathub.", "AppStream data (package archlinux-appstream-data) and network for Flathub are missing.")
        knopf: wurzel.indexLaeuft ? "" : Sprache.t("Noch einmal", "Try again")
        knopfSymbol: "refresh"
        onGedrueckt: wurzel.indexStarten(true)
    }

    // --- Übersicht ---
    Item {
        anchors.fill: parent
        visible: wurzel.offen === null && !(wurzel.imRaster && !wurzel.sucheAktiv)
        Flickable {
            id: flaeche
            anchors.fill: parent
            clip: true
            contentHeight: spalte.height + 30
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                x: Rahmen.rand
                width: parent.width - 2 * Rahmen.rand
                spacing: 10
                readonly property int spalten: Math.max(1, Math.floor((width + 12) / 312))
                readonly property real karte: (width - (spalten - 1) * 12) / spalten

                // Suche: Programme, darunter eingeklappt die weiteren Pakete
                Repeater {
                    model: wurzel.suchProgramme
                    Eintrag {
                        required property var modelData
                        width: spalte.width
                        e: modelData
                        laden: wurzel
                    }
                }
                Klappe_ {
                    width: spalte.width
                    auf: wurzel.weitereAuf
                    onUmschalten: wurzel.weitereAuf = !wurzel.weitereAuf
                    visible: wurzel.sucheAktiv && wurzel.treffer !== null && anzahl > 0
                    anzahl: wurzel.treffer ? wurzel.treffer.filter(t => t.programm === false).length : 0
                }
                Repeater {
                    model: wurzel.sucheAktiv && wurzel.treffer !== null && wurzel.weitereAuf ? wurzel.treffer.filter(t => t.programm === false) : []
                    Eintrag {
                        required property var modelData
                        width: spalte.width
                        e: modelData
                        laden: wurzel
                    }
                }

                // Entdecken mit dem ganzen Katalog
                Loader {
                    active: !wurzel.sucheAktiv && wurzel.seite === "entdecken" && wurzel.katalogDa
                    visible: active
                    width: spalte.width
                    sourceComponent: Entdecken {
                        width: spalte.width
                        laden: wurzel
                        spalten: spalte.spalten
                        karte: spalte.karte
                    }
                }
                // Ohne Katalog: oben alle Kategorien der Vorschlagsliste als Kacheln
                Grid {
                    visible: !wurzel.sucheAktiv && wurzel.seite === "entdecken" && !wurzel.katalogDa && wurzel.themen.length > 0
                    columns: Math.max(2, Math.floor((spalte.width + 10) / 200))
                    columnSpacing: 10
                    rowSpacing: 10
                    bottomPadding: 8
                    Repeater {
                        model: parent.visible ? wurzel.themen : []
                        KategorieKachel {
                            required property var modelData
                            width: (spalte.width - (parent.columns - 1) * 10) / parent.columns
                            k: wurzel.katalog.kategorien?.[modelData.name] ?? null
                            name: wurzel.kategorieName(modelData.name)
                            anzahl: modelData.apps.length
                            onGewaehlt: wurzel.waehleSeite("kat:" + modelData.name)
                        }
                    }
                    KategorieKachel {
                        width: (spalte.width - (parent.columns - 1) * 10) / parent.columns
                        visible: wurzel.dienste.length > 0
                        k: ({ symbol: "extension" })
                        name: Sprache.t("Dienste & Extras", "Services & add-ons")
                        unter: Sprache.t("VPN, Drucker, Schriften …", "VPN, printers, fonts …")
                        onGewaehlt: wurzel.waehleSeite("dienste")
                    }
                }
                // Kopf einer Kategorie-Seite: Symbol, Name, eine Zeile dazu
                Row {
                    visible: !wurzel.sucheAktiv && wurzel.kategorie !== ""
                    spacing: 12
                    bottomPadding: 4
                    Rectangle {
                        width: 44
                        height: 44
                        radius: 13
                        color: Qt.alpha(Optik.akzent, 0.16)
                        Symbol {
                            anchors.centerIn: parent
                            name: wurzel.katalog.kategorien?.[wurzel.kategorie]?.symbol ?? "apps"
                            groesse: 24
                            color: Optik.akzent
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Schrift {
                            text: wurzel.kategorieName(wurzel.kategorie)
                            groesse: Optik.gross + 6
                            font.weight: Font.Bold
                        }
                        Schrift {
                            readonly property var k: wurzel.katalog.kategorien?.[wurzel.kategorie] ?? null
                            visible: text !== ""
                            text: k && k.zeile_de ? Sprache.t(k.zeile_de, k.zeile_en) : ""
                            leise: true
                        }
                    }
                }

                // Entdecken: jede Kategorie mit ihren Karten; eine Kategorie-Seite zeigt nur ihre.
                Repeater {
                    model: !wurzel.sucheAktiv && (wurzel.kategorie !== "" || wurzel.seite === "entdecken" && !wurzel.katalogDa) ? wurzel.themen.filter(t => wurzel.kategorie === "" || t.name === wurzel.kategorie) : []
                    Column {
                        id: thema
                        required property var modelData
                        width: spalte.width
                        spacing: 10
                        bottomPadding: 12
                        Item {
                            visible: wurzel.kategorie === ""
                            width: parent.width
                            height: 30
                            Row {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Symbol {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: wurzel.katalog.kategorien?.[thema.modelData.name]?.symbol ?? "apps"
                                    groesse: 20
                                    color: Optik.akzent
                                }
                                Schrift {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: wurzel.kategorieName(thema.modelData.name)
                                    groesse: Optik.gross + 3
                                    font.weight: Font.Bold
                                }
                            }
                            Knopf {
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                flach: true
                                height: 28
                                text: Sprache.t("Alle zeigen", "See all")
                                onGedrueckt: wurzel.waehleSeite("kat:" + thema.modelData.name)
                            }
                        }
                        Grid {
                            columns: spalte.spalten
                            columnSpacing: 12
                            rowSpacing: 12
                            Repeater {
                                model: wurzel.sichtbar(thema.modelData.apps)
                                Kachel {
                                    required property var modelData
                                    width: spalte.karte
                                    e: modelData
                                    laden: wurzel
                                }
                            }
                        }
                    }
                }
                // Skelett, solange die Liste auf sich warten lässt
                Grid {
                    visible: !wurzel.geladen && !wurzel.katalogDa && !skelett.running && !wurzel.sucheAktiv && wurzel.seite !== "installiert" && wurzel.seite !== "updates" && wurzel.seite !== "dienste"
                    columns: spalte.spalten
                    columnSpacing: 12
                    rowSpacing: 12
                    Repeater {
                        model: 6
                        Karte {
                            width: spalte.karte
                            height: 96
                            radius: Optik.kartenRundung + 2
                            Rectangle {
                                x: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: 52
                                height: 52
                                radius: 14
                                color: Optik.beruehrt
                            }
                            Column {
                                x: 82
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Rectangle {
                                    width: 120
                                    height: 12
                                    radius: 6
                                    color: Optik.beruehrt
                                }
                                Rectangle {
                                    width: 180
                                    height: 10
                                    radius: 5
                                    color: Optik.beruehrt
                                }
                            }
                        }
                    }
                }

                // Dienste & Erweiterungen
                Dienste {
                    visible: !wurzel.sucheAktiv && wurzel.seite === "dienste"
                    width: spalte.width
                    laden: wurzel
                    spalten: spalte.spalten
                    karte: spalte.karte
                }

                // Installiert: Programme vorn, Bibliotheken und Hilfen eingeklappt
                Repeater {
                    model: wurzel.seite === "installiert" ? wurzel.installiertGezeigt.filter(t => t.programm !== false) : []
                    Eintrag {
                        required property var modelData
                        width: spalte.width
                        e: modelData
                        laden: wurzel
                    }
                }
                Klappe_ {
                    width: spalte.width
                    auf: wurzel.weitereAuf
                    onUmschalten: wurzel.weitereAuf = !wurzel.weitereAuf
                    visible: wurzel.seite === "installiert" && anzahl > 0
                    anzahl: wurzel.installiertGezeigt.filter(t => t.programm === false).length
                }
                Repeater {
                    model: wurzel.seite === "installiert" && wurzel.weitereAuf ? wurzel.installiertGezeigt.filter(t => t.programm === false) : []
                    Eintrag {
                        required property var modelData
                        width: spalte.width
                        e: modelData
                        laden: wurzel
                    }
                }

                // Updates
                Karte {
                    visible: wurzel.seite === "updates" && wurzel.updates !== null
                    width: spalte.width
                    height: 84
                    radius: Optik.kartenRundung + 2
                    Symbol {
                        x: 20
                        anchors.verticalCenter: parent.verticalCenter
                        name: wurzel.updateZahl > 0 ? "system_update_alt" : "verified"
                        groesse: 32
                        color: wurzel.updateZahl > 0 ? Optik.akzent : Optik.gut
                    }
                    Column {
                        x: 66
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x - updKnopf.width - 30
                        spacing: 2
                        Schrift {
                            width: parent.width
                            text: wurzel.updateZahl === 0 ? Sprache.t("Alles ist aktuell", "Everything is up to date") : wurzel.updateZahl === 1 ? Sprache.t("1 Update verfügbar", "1 update available") : Sprache.t("%1 Updates verfügbar", "%1 updates available").arg(wurzel.updateZahl)
                            groesse: Optik.gross + 2
                            font.weight: Font.Bold
                        }
                        Schrift {
                            width: parent.width
                            text: wurzel.updateZahl === 0 && !wurzel.updatesLos ? Sprache.t("Gerade nachgesehen. Orchard sucht auch von selbst regelmäßig.", "Just checked. Orchard also checks on its own regularly.") : wurzel.updatesLos ? Sprache.t("Läuft im Hintergrund – den Fortschritt zeigen die Einstellungen.", "Running in the background – Settings show the progress.") : Sprache.t("Arch-Pakete mit einer Passwortfrage, AUR danach im Terminal.", "Arch packages with one password prompt, AUR afterwards in the terminal.")
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Knopf {
                        id: updKnopf
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        aktiv: !wurzel.updatesLos
                        visible: wurzel.updateZahl > 0 || wurzel.updatesLos
                        symbol: wurzel.updatesLos ? "settings" : "download"
                        text: wurzel.updatesLos ? Sprache.t("Einstellungen", "Settings") : Sprache.t("Alle aktualisieren", "Update all")
                        onGedrueckt: {
                            if (wurzel.updatesLos)
                                Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "flaeche", "seite", "einstellungen", "aktualisierung"]);
                            else
                                wurzel.alleAktualisieren();
                        }
                    }
                }
                Repeater {
                    model: wurzel.seite === "updates" && wurzel.updates ? [["arch", "Arch"], ["aur", "AUR"], ["flatpak", "Flatpak"]].filter(q => (wurzel.updates[q[0]]?.pakete?.length ?? 0) > 0) : []
                    Column {
                        id: quelle
                        required property var modelData
                        width: spalte.width
                        spacing: 0
                        Schrift {
                            text: quelle.modelData[1] + "  ·  " + wurzel.updates[quelle.modelData[0]].pakete.length
                            leise: true
                            font.weight: Font.DemiBold
                            topPadding: 8
                            bottomPadding: 6
                        }
                        Repeater {
                            model: wurzel.updates[quelle.modelData[0]].pakete.slice(0, 200)
                            Item {
                                required property var modelData
                                required property int index
                                width: quelle.width
                                height: 36
                                Rectangle {
                                    visible: parent.index > 0
                                    width: parent.width
                                    height: 1
                                    color: Optik.linie
                                }
                                Schrift {
                                    x: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width * 0.5
                                    text: parent.modelData.name
                                    font.weight: parent.modelData.wichtig ? Font.DemiBold : Font.Normal
                                }
                                Schrift {
                                    anchors.right: parent.right
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width * 0.45
                                    horizontalAlignment: Text.AlignRight
                                    text: (parent.modelData.alt ?? "") + (parent.modelData.neu ? "  →  " + parent.modelData.neu : "")
                                    leise: true
                                    groesse: Optik.klein
                                    elide: Text.ElideLeft
                                    font.features: ({ tnum: 1 })
                                }
                            }
                        }
                    }
                }
            }
        }

        // Leer- und Ladezustände
        Leer {
            anchors.centerIn: flaeche
            visible: wurzel.sucheAktiv && wurzel.suchProgramme.length === 0 && (wurzel.treffer === null || (wurzel.treffer ?? []).length === 0)
            symbol: wurzel.sucht ? "search" : "search_off"
            titel: wurzel.sucht ? Sprache.t("Suche …", "Searching …") : Sprache.t("Nichts gefunden", "Nothing found")
            text: wurzel.sucht ? "" : Sprache.t("Für „%1“ gibt es kein Programm. Versuch ein anderes Wort.", "There is no program for “%1”. Try another word.").arg(wurzel.frage)
        }
        Leer {
            anchors.centerIn: flaeche
            visible: wurzel.seite === "entdecken" && wurzel.geladen && !wurzel.katalogDa && !wurzel.sucheAktiv && wurzel.themen.length === 0
            symbol: wurzel.ohneListe ? "list_alt" : "storefront"
            titel: wurzel.ohneListe ? Sprache.t("Die Vorschlagsliste fehlt", "The list of suggestions is missing") : Sprache.t("Programme suchen", "Search for programs")
            text: Sprache.t("Die Suche oben rechts findet trotzdem jedes Programm.", "The search at the top right still finds every program.")
        }
        Leer {
            anchors.centerIn: flaeche
            visible: wurzel.seite === "installiert" && wurzel.installiertGeladen && wurzel.installiertGezeigt.length === 0
            symbol: wurzel.installiert.length === 0 ? "inventory_2" : "search_off"
            titel: wurzel.installiert.length === 0 ? Sprache.t("Noch nichts selbst installiert", "Nothing installed by you yet") : Sprache.t("Nichts gefunden", "Nothing found")
            text: wurzel.installiert.length === 0 ? Sprache.t("Was du hier holst, erscheint in dieser Liste.", "What you get here shows up in this list.") : Sprache.t("Unter den installierten Programmen passt nichts zu „%1“.", "Nothing installed matches “%1”.").arg(wurzel.frage)
        }
        Leer {
            anchors.centerIn: flaeche
            visible: wurzel.seite === "updates" && wurzel.updates === null
            symbol: wurzel.updatesSucht ? "sync" : "cloud_off"
            titel: wurzel.updatesSucht ? Sprache.t("Suche nach Updates …", "Looking for updates …") : Sprache.t("Keine Antwort", "No answer")
            text: wurzel.updatesSucht ? Sprache.t("Das dauert ein paar Sekunden.", "This takes a few seconds.") : Sprache.t("Die Suche nach Updates hat nicht geklappt.", "Looking for updates did not work.")
            knopf: wurzel.updatesSucht ? "" : Sprache.t("Noch einmal", "Try again")
            knopfSymbol: "refresh"
            onGedrueckt: wurzel.sucheUpdates()
        }
    }

    // „Weitere Pakete · n“ zum Aufklappen
    component Klappe_: Item {
        id: klappe
        property int anzahl: 0
        property bool auf: false
        signal umschalten
        height: 40
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: klappe.auf ? "expand_more" : "chevron_right"
                color: Optik.leise
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Weitere Pakete", "More packages") + "  ·  " + klappe.anzahl
                leise: true
                font.weight: Font.DemiBold
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Hilfen, Sprachen, Bibliotheken", "Help, languages, libraries")
                leise: true
                groesse: Optik.klein
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: klappe.umschalten()
        }
    }

    Detail {
        id: detail
        anchors.fill: parent
        visible: wurzel.offen !== null
        e: wurzel.offen
        laden: wurzel
        onZurueck: wurzel.offen = null
    }

    Rueckfrage {
        id: rueckfrage
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        width: Math.min(parent.width - 40, meldungText.implicitWidth + 36)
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
}
