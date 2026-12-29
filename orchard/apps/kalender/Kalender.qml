import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "zeit.js" as Z

// Kalender und Erinnerungen. Daten kommen von orchard-kalender (ICS-Dateien, CalDAV-Abgleich).
FocusScope {
    id: wurzel

    property string ansicht: "" // tag | woche | monat | jahr | liste | aufgaben
    property date datum: new Date()
    readonly property int wochenBeginn: Einstellungen.wert("uebersicht.woche", "mo") === "so" ? 0 : 1
    readonly property int listeTage: Einstellungen.wert("kalender.listeTage", 30)
    readonly property var raum: Z.bereich(ansicht === "aufgaben" ? "woche" : ansicht, datum, wochenBeginn, listeTage)
    readonly property date von: raum[0]
    readonly property date bis: raum[1]
    property var kalender: []
    property var konten: []
    property var termine: []
    property var aufgaben: []
    property string liste: "heute"
    property string gewaehlt: "" // uid + instanz
    property string suche: ""
    property var treffer: ({ termine: [], aufgaben: [] })
    property bool laedt: false
    readonly property var sichtbar: kalender.filter(k => k.sichtbar !== false).map(k => k.id)
    readonly property var sichtbare: termine.filter(t => sichtbar.indexOf(t.kalender) >= 0)
    readonly property string standardKalender: {
        const w = Einstellungen.wert("kalender.standard", "");
        const k = kalender.find(x => x.id === w && x.termine && !x.nurLesen) ?? kalender.find(x => x.termine && !x.nurLesen);
        return k?.id ?? "";
    }
    readonly property string standardListe: (kalender.find(x => x.aufgaben && !x.nurLesen))?.id ?? ""
    // Seitenleiste: Kalender nach Konten gruppiert („Auf diesem Rechner“ zuerst)
    readonly property var gruppen: {
        const g = [{ name: Sprache.t("Auf diesem Rechner", "On this computer"), kalender: kalender.filter(k => k.termine && !k.konto) }];
        for (const ko of konten)
            g.push({ name: ko.name, fehler: ko.fehler ?? "", kalender: kalender.filter(k => k.termine && k.konto === ko.id) });
        return g.filter(x => x.kalender.length > 0);
    }
    readonly property string titel: {
        if (ansicht === "aufgaben")
            return Sprache.t("Erinnerungen", "Reminders");
        if (ansicht === "tag")
            return datum.toLocaleDateString(Sprache.gebiet, "ddd, d. MMMM yyyy");
        if (ansicht === "woche") {
            const e = Z.plusTage(von, 6);
            return von.getMonth() === e.getMonth() ? von.toLocaleDateString(Sprache.gebiet, "MMMM yyyy") : von.toLocaleDateString(Sprache.gebiet, "MMM") + " – " + e.toLocaleDateString(Sprache.gebiet, "MMM yyyy");
        }
        if (ansicht === "monat")
            return datum.toLocaleDateString(Sprache.gebiet, "MMMM yyyy");
        if (ansicht === "liste") {
            const e = Z.plusTage(bis, -1);
            return von.toLocaleDateString(Sprache.gebiet, von.getFullYear() === e.getFullYear() ? "d. MMM" : "d. MMM yyyy") + " – " + e.toLocaleDateString(Sprache.gebiet, "d. MMM yyyy");
        }
        return String(datum.getFullYear());
    }
    readonly property string unterTitel: ansicht === "woche" ? Sprache.t("KW ", "Week ") + Z.kw(Z.plusTage(von, 3)) : ""

    onAnsichtChanged: {
        if (ansicht !== "aufgaben" && ansicht !== Einstellungen.wert("kalender.ansicht", ""))
            Einstellungen.setze("kalender.ansicht", ansicht);
        ladeTermine();
    }
    onVonChanged: {
        info.zu();
        ladeTermine();
    }
    onSucheChanged: sucher.restart()
    Component.onCompleted: {
        ansicht = Einstellungen.wert("kalender.ansicht", "woche");
        lade();
    }

    // ── Daten ──
    function lade() {
        leser.rufe(["orchard-kalender", "kalender", "-"], "{}");
        kontoLeser.rufe(["orchard-kalender", "konten", "-"], "{}");
        ladeTermine(true);
        ladeAufgaben();
    }
    // Termine mit Puffer laden: liegt der neue Bereich im schon geladenen, ist nichts zu tun – Blättern und
    // Ansichtswechsel zeigen sofort die richtigen Termine statt kurz die alten. erzwingen: nach Änderungen.
    property date _geladenVon: new Date(0)
    property date _geladenBis: new Date(0)
    property var _angefragt: null
    function ladeTermine(erzwingen) {
        if (!erzwingen && von >= _geladenVon && bis <= _geladenBis)
            return;
        const p = Z.puffer(ansicht, von, bis);
        const a = erzwingen && _geladenBis > _geladenVon && von >= _geladenVon && bis <= _geladenBis ? [_geladenVon, _geladenBis] : p;
        _angefragt = a;
        terminLeser.rufe(["orchard-kalender", "termine", "-"], JSON.stringify({ von: Z.tagText(a[0]), bis: Z.tagText(a[1]) }));
    }
    function ladeAufgaben() {
        aufgabenLeser.rufe(["orchard-kalender", "aufgaben", "-"], "{}");
    }
    // Schreibende Aufrufe nacheinander; danach neu laden.
    function ruf(befehl, auftrag, danach) {
        _danach.push(danach ?? null);
        schreiber.rufe(["orchard-kalender", befehl, "-"], JSON.stringify(auftrag));
    }
    property var _danach: []
    Ruf {
        id: leser
        onZeile: o => {
            if (o.kalender)
                wurzel.kalender = o.kalender;
        }
    }
    Ruf {
        id: kontoLeser
        onZeile: o => {
            if (o.konten)
                wurzel.konten = o.konten;
        }
    }
    Ruf {
        id: terminLeser
        onZeile: o => {
            if (o.termine) {
                wurzel.termine = o.termine;
                if (wurzel._angefragt) {
                    wurzel._geladenVon = wurzel._angefragt[0];
                    wurzel._geladenBis = wurzel._angefragt[1];
                }
            }
        }
        onFertig: (code, m) => {
            if (code !== 0 && m !== "")
                wurzel.melde(m);
        }
    }
    Ruf {
        id: aufgabenLeser
        onZeile: o => {
            if (o.aufgaben)
                wurzel.aufgaben = o.aufgaben;
        }
    }
    Ruf {
        id: schreiber
        reihe: true
        property var antwort: null
        onZeile: o => antwort = o
        onFertig: (code, m) => {
            const f = wurzel._danach.shift();
            if (code !== 0)
                wurzel.melde(m !== "" ? m : Sprache.t("Das ging nicht.", "That did not work."));
            else if (f)
                f(antwort);
            antwort = null;
            if (wurzel._danach.length === 0)
                wurzel.lade();
        }
    }
    Ruf {
        id: sucherRuf
        onZeile: o => {
            if (o.termine)
                wurzel.treffer = o;
        }
    }
    Timer {
        id: sucher
        interval: 220
        onTriggered: {
            if (wurzel.suche.trim().length >= 2)
                sucherRuf.rufe(["orchard-kalender", "suche", "-"], JSON.stringify({ text: wurzel.suche }));
            else
                wurzel.treffer = { termine: [], aufgaben: [] };
        }
    }
    // Andere Programme (Übersicht, Abgleich, Assistent) ändern die Daten: orchard-kalender schreibt dann den
    // Erinnerungsplan neu. Auf diese Datei hören statt jede Minute alles neu zu fragen (kein Dauer-Timer).
    FileView {
        path: Einstellungen.zustandOrdner + "/erinnerungen.json"
        watchChanges: true
        printErrors: false
        onFileChanged: if (!schreiber.laeuft)
            nachLaden.restart()
    }
    Timer {
        id: nachLaden
        interval: 400
        onTriggered: wurzel.lade()
    }

    // ── Bedienung ──
    function heute() {
        datum = new Date();
    }
    function blaettere(n) {
        datum = Z.schritt(ansicht === "aufgaben" ? "woche" : ansicht, datum, n, listeTage);
    }
    function zeigeTag(d) {
        datum = d;
        ansicht = "tag";
    }
    function zeigeMonat(d) {
        datum = d;
        ansicht = "monat";
    }
    function zeigeAufgaben(l) {
        liste = l;
        ansicht = "aufgaben";
    }
    function neu(beginn, ende, ganztag) {
        if (standardKalender === "") {
            melde(Sprache.t("Erst einen Kalender anlegen.", "Create a calendar first."));
            return;
        }
        editor.zeige({ titel: "", beginn: beginn, ende: ende, ganztag: ganztag, kalender: standardKalender, regel: null, erinnerung: [] }, true);
    }
    // Neuer Termin: mit Schnelleingabe (ein Satz) oder gleich das ganze Blatt (Einstellungen → Kalender)
    function neuSchnell() {
        if (standardKalender === "") {
            melde(Sprache.t("Erst einen Kalender anlegen.", "Create a calendar first."));
            return;
        }
        if (Einstellungen.wert("kalender.schnell", true) === true) {
            info.zu();
            schnell.zeige(ansicht === "tag" ? datum : new Date());
        } else
            neuJetzt();
    }
    function editorNeu(a) {
        editor.zeige(Object.assign({ regel: null, erinnerung: [], notiz: "", url: "" }, a), true);
    }
    function neuJetzt() {
        const d = ansicht === "tag" ? datum : new Date();
        const j = new Date();
        const m = Z.gleicherTag(d, j) ? Math.ceil((j.getHours() * 60 + j.getMinutes()) / 30) * 30 : 9 * 60;
        const s = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, m);
        neu(Z.zeitText(s), Z.zeitText(new Date(+s + Einstellungen.wert("kalender.dauer", 60) * 60000)), false);
    }
    // Klick auf einen Termin: Kurzinfo daneben (oder gleich bearbeiten, Einstellungen → Kalender).
    function oeffne(t, quelle) {
        gewaehlt = t.uid + t.instanz;
        if (Einstellungen.wert("kalender.klick", "info") === "info")
            info.zeige(t, quelle ?? null);
        else
            bearbeite(t);
    }
    function bearbeite(t) {
        info.zu();
        gewaehlt = t.uid + t.instanz;
        editor.zeige(t, false);
    }
    function dupliziere(t) {
        editor.zeige(Object.assign({}, t, { uid: "", instanz: "", wiederholt: false, kalender: t.nurLesen ? standardKalender : t.kalender }), true);
    }
    // Speichern; bei Wiederholungen erst fragen, ob nur dieses oder auch die folgenden.
    function speichere(auftrag, fragen) {
        if (!fragen) {
            ruf("speichere", Object.assign({ umfang: "alle" }, auftrag), o => gewaehlt = (o?.uid ?? "") + (auftrag.instanz ?? ""));
            return;
        }
        umfang.frage(false, u => ruf("speichere", Object.assign({}, auftrag, { umfang: u })));
    }
    // Gezogen: um dMin verschieben, Dauer um dDauer ändern (Minuten).
    function verschiebe(t, dMin, dDauer) {
        if (t.nurLesen) {
            melde(Sprache.t("Dieser Kalender ist nur zum Lesen.", "This calendar is read-only."));
            return;
        }
        const s = Z.lies(t.beginn), e = Z.lies(t.ende);
        const ns = new Date(+s + dMin * 60000);
        let ne = new Date(+e + (dMin + dDauer) * 60000);
        if (ne <= ns)
            ne = new Date(+ns + 15 * 60000);
        const neuB = t.ganztag ? Z.tagText(Z.plusTage(s, Math.round(dMin / 1440))) : Z.zeitText(ns);
        const neuE = t.ganztag ? Z.tagText(Z.plusTage(e, Math.round(dMin / 1440))) : Z.zeitText(ne);
        // Gleich zeigen, nicht erst nach dem Speichern zurückspringen
        termine = termine.map(x => x.uid === t.uid && x.instanz === t.instanz ? Object.assign({}, x, { beginn: neuB, ende: neuE }) : x);
        gewaehlt = t.uid + t.instanz;
        const auftrag = { kalender: t.kalender, uid: t.uid, instanz: t.instanz, titel: t.titel, ort: t.ort, notiz: t.notiz, url: t.url, ganztag: t.ganztag, beginn: neuB, ende: neuE };
        if (t.wiederholt && t.instanz !== "")
            umfang.frage(false, u => ruf("speichere", Object.assign({}, auftrag, { umfang: u })), () => ladeTermine(true));
        else
            ruf("speichere", Object.assign({ umfang: "alle" }, auftrag));
    }
    function loesche(t) {
        if (t.wiederholt && t.instanz !== "")
            umfang.frage(true, u => ruf("loesche", { kalender: t.kalender, uid: t.uid, instanz: t.instanz, umfang: u }));
        else
            rueckfrage.frage(Sprache.t("„" + t.titel + "“ löschen?", "Delete “" + t.titel + "”?"), "", Sprache.t("Löschen", "Delete"), true, () => ruf("loesche", { kalender: t.kalender, uid: t.uid }));
    }
    function loescheGewaehlten() {
        const t = termine.find(x => x.uid + x.instanz === gewaehlt);
        if (t && !t.nurLesen)
            loesche(t);
    }
    function schalteSichtbar(k) {
        kalender = kalender.map(x => x.id === k.id ? Object.assign({}, x, { sichtbar: x.sichtbar === false }) : x);
        ruf("kalender_aendere", { id: k.id, sichtbar: k.sichtbar === false });
    }
    function bearbeiteKalender(k) {
        kalenderBlatt.zeige(k, false, !k.termine);
    }
    function neuerKalender(alsListe) {
        kalenderBlatt.zeige(null, true, alsListe);
    }
    function loescheKalender(k) {
        if (k.konto) {
            rueckfrage.frage(Sprache.t("Konto „" + k.kontoName + "“ entfernen?", "Remove account “" + k.kontoName + "”?"), Sprache.t("Seine Kalender verschwinden von diesem Rechner; auf dem Server bleibt alles.", "Its calendars disappear from this computer; everything stays on the server."), Sprache.t("Entfernen", "Remove"), true, () => ruf("konto_loesche", { id: k.konto }));
            return;
        }
        const n = termine.filter(t => t.kalender === k.id).length + aufgaben.filter(a => a.liste === k.id).length;
        rueckfrage.frage(Sprache.t("„" + k.name + "“ löschen?", "Delete “" + k.name + "”?"), Sprache.t("Alle Einträge darin werden gelöscht. Vorher exportieren, wenn du sie behalten willst.", "All its items are deleted. Export first if you want to keep them."), Sprache.t("Löschen", "Delete"), true, () => ruf("kalender_loesche", { id: k.id }));
    }
    function exportiere(k) {
        ruf("export", { kalender: k.id }, o => melde(Sprache.t("Gespeichert: ", "Saved: ") + (o?.datei ?? "").replace(Quickshell.env("HOME"), "~")));
    }
    function importiere(pfad) {
        importBlatt.zeige(pfad);
    }
    function kontoBlatt() {
        konto.zeige();
    }
    function kontoNeu(a, blatt) {
        kontoRuf.blatt = blatt;
        kontoRuf.rufe(["orchard-kalender", "konto_neu", "-"], JSON.stringify(a));
    }
    // Google: der Helfer meldet zuerst den Freigabe-Link, wartet dann auf den Browser (Rückruf auf 127.0.0.1).
    function googleVerbinden(a, blatt) {
        kontoRuf.blatt = blatt;
        kontoRuf.rufe(["orchard-kalender", "google", "-"], JSON.stringify(a));
    }
    function kontoAbbrechen() {
        kontoRuf.blatt = null;
        kontoRuf.abbrechen();
    }
    Ruf {
        id: kontoRuf
        property var blatt: null
        property var antwort: null
        onZeile: o => {
            if (o.adresse !== undefined && o.ok === undefined) {
                if (blatt)
                    blatt.adresse = o.adresse;
            } else
                antwort = o;
        }
        onFertig: (code, m) => {
            blatt?.fertig(code === 0 && antwort ? antwort : { ok: false, fehler: m || "Das ging nicht.", error: m || "That did not work." });
            antwort = null;
            wurzel.lade();
        }
    }
    property bool gleichtAb: abgleicher.laeuft
    function abgleich() {
        abgleicher.rufe(["orchard-kalender", "abgleich", "-"], "{}");
    }
    Ruf {
        id: abgleicher
        property var antwort: null
        onZeile: o => antwort = o
        onFertig: (code, m) => {
            const f = antwort?.fehlerListe ?? [];
            wurzel.melde(code !== 0 ? m : f.length > 0 ? f[0].konto + ": " + f[0].fehler : Sprache.t("Abgeglichen", "Synced"));
            antwort = null;
            wurzel.lade();
        }
    }
    function speichereAufgabe(a) {
        ruf("aufgabe", a);
    }
    function erledige(a, an) {
        aufgaben = aufgaben.map(x => x.uid === a.uid ? Object.assign({}, x, { erledigt: an }) : x);
        ruf("erledigt", { liste: a.liste, uid: a.uid, an: an });
    }
    function oeffneAufgabe(a) {
        aufgabeBlatt.zeige(a);
    }
    function loescheAufgabe(a) {
        ruf("aufgabe_loesche", { liste: a.liste, uid: a.uid });
    }
    function melde(text) {
        meldung.text = text;
        meldung.zeit.restart();
    }
    // Aufruf von außen: „tag:2026-12-24“, „aufgaben:…“, „konto“ (Konto hinzufügen), eine .ics-Datei oder ein Pfad dazu
    function gerufen(arg) {
        if (arg === "konto")
            kontoBlatt();
        else if (arg.startsWith("tag:")) {
            const d = Z.lies(arg.slice(4));
            if (!isNaN(d))
                zeigeTag(d);
        } else if (arg.startsWith("aufgaben"))
            zeigeAufgaben("heute");
        else if (/\.ics$/i.test(arg) || arg.startsWith("file://"))
            importiere(decodeURIComponent(arg.replace(/^file:\/\//, "")));
    }

    Keys.onPressed: e => {
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier))
            return;
        if (e.key === Qt.Key_Left)
            blaettere(-1);
        else if (e.key === Qt.Key_Right)
            blaettere(1);
        else if (e.key === Qt.Key_T)
            heute();
        else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace)
            loescheGewaehlten();
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && termine.some(x => x.uid + x.instanz === gewaehlt))
            bearbeite(termine.find(x => x.uid + x.instanz === gewaehlt));
        else
            return;
        e.accepted = true;
    }

    // ── Ansichten ──
    Item {
        id: buehne
        anchors.fill: parent
        anchors.leftMargin: wurzel.ansicht === "aufgaben" ? 0 : 12
        anchors.rightMargin: wurzel.ansicht === "aufgaben" ? 0 : 12
        anchors.bottomMargin: wurzel.ansicht === "aufgaben" ? 0 : 10
        anchors.topMargin: kontoKarte.visible ? kontoKarte.height + 8 : 0
        visible: wurzel.suche.trim().length < 2
        // Tag: rechts der Tag auf einen Blick, wenn Platz ist (Einstellungen → Kalender)
        readonly property bool mitTagSeite: wurzel.ansicht === "tag" && width >= 860 && Einstellungen.wert("kalender.tagesSpalte", true) === true
        Loader {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.topMargin: 6
            width: Math.min(340, Math.max(280, parent.width * 0.3))
            active: buehne.mitTagSeite
            sourceComponent: TagSeite {
                kal: wurzel
                tag: wurzel.datum
            }
        }
        Loader {
            anchors.fill: parent
            anchors.rightMargin: buehne.mitTagSeite ? Math.min(340, Math.max(280, parent.width * 0.3)) + 14 : 0
            active: wurzel.ansicht === "tag" || wurzel.ansicht === "woche"
            sourceComponent: Zeitraster {
                kal: wurzel
                start: wurzel.von
                tage: wurzel.ansicht === "tag" ? 1 : 7
            }
        }
        Loader {
            anchors.fill: parent
            active: wurzel.ansicht === "monat"
            sourceComponent: Monat {
                kal: wurzel
                datum: wurzel.datum
            }
        }
        Loader {
            anchors.fill: parent
            anchors.topMargin: 8
            active: wurzel.ansicht === "jahr"
            sourceComponent: Jahr {
                kal: wurzel
                datum: wurzel.datum
            }
        }
        Loader {
            anchors.fill: parent
            active: wurzel.ansicht === "liste"
            sourceComponent: Liste {
                kal: wurzel
            }
        }
        Loader {
            anchors.fill: parent
            active: wurzel.ansicht === "aufgaben"
            sourceComponent: Aufgaben {
                kal: wurzel
                liste: wurzel.liste
            }
        }
    }
    // ── Noch kein Konto: Leiste „Konto verbinden“ über der Ansicht (auch über Ablage → Konto hinzufügen und die
    // Seitenleiste). Sie schiebt die Ansicht nach unten statt Termine zu verdecken.
    Rectangle {
        id: kontoKarte
        objectName: "kontoKarte"
        visible: buehne.visible && wurzel.ansicht !== "aufgaben" && wurzel.konten.length === 0 && Einstellungen.wert("kalender.kontoHinweis", true) === true
        x: 12
        y: 2
        width: parent.width - 24
        height: 52
        radius: 14
        color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.1 : 0.08)
        border.width: 1
        border.color: Qt.alpha(Optik.akzent, 0.28)
        Rectangle {
            id: kontoZeichen
            x: 10
            width: 34
            height: 34
            radius: 17
            anchors.verticalCenter: parent.verticalCenter
            color: Qt.alpha(Optik.akzent, 0.16)
            Symbol {
                anchors.centerIn: parent
                name: "cloud_sync"
                groesse: 20
                color: Optik.akzent
            }
        }
        Row {
            anchors.left: kontoZeichen.right
            anchors.leftMargin: 12
            anchors.right: kontoKnopf.left
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Schrift {
                id: kontoTitel
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Kalender verbinden", "Connect your calendars")
                font.weight: Font.DemiBold
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - kontoTitel.width - 8
                stufe: "klein"
                text: Sprache.t("iCloud, Google, Nextcloud oder ein Abo (.ics) – Termine erscheinen hier und bleiben abgeglichen.", "iCloud, Google, Nextcloud or a subscription (.ics) – events show up here and stay in sync.")
            }
        }
        Knopf {
            id: kontoKnopf
            objectName: "kontoVerbinden"
            anchors.right: kontoZu.left
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            aktiv: true
            symbol: "add"
            text: Sprache.t("Konto verbinden", "Connect account")
            onGedrueckt: wurzel.kontoBlatt()
        }
        Knopf {
            id: kontoZu
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            flach: true
            symbol: "close"
            Accessible.name: Sprache.t("Hinweis ausblenden", "Hide hint")
            onGedrueckt: Einstellungen.setze("kalender.kontoHinweis", false)
        }
    }
    // ── Suchergebnisse ──
    ListView {
        id: trefferListe
        anchors.fill: parent
        anchors.margins: 12
        visible: !buehne.visible
        clip: true
        spacing: 4
        model: wurzel.treffer.termine
        header: Schrift {
            height: 30
            text: Sprache.t(wurzel.treffer.termine.length + " Termine, " + wurzel.treffer.aufgaben.length + " Erinnerungen", wurzel.treffer.termine.length + " events, " + wurzel.treffer.aufgaben.length + " reminders")
            leise: true
        }
        delegate: Rectangle {
            id: tz
            required property var modelData
            width: trefferListe.width
            height: 54
            radius: 12
            color: tzm.containsMouse ? Optik.beruehrt : Optik.erhoben
            Rectangle {
                x: 10
                width: 4
                height: 34
                radius: 2
                anchors.verticalCenter: parent.verticalCenter
                color: tz.modelData.farbe
            }
            Column {
                x: 24
                width: parent.width - 200
                anchors.verticalCenter: parent.verticalCenter
                Schrift {
                    width: parent.width
                    text: tz.modelData.titel
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    text: [tz.modelData.ort, tz.modelData.notiz.split("\n")[0]].filter(x => x !== "").join(" · ")
                    stufe: "klein"
                }
            }
            Schrift {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                text: Z.lies(tz.modelData.beginn).toLocaleDateString(Sprache.gebiet, "ddd, d. MMM yyyy") + (tz.modelData.ganztag ? "" : "  " + Z.spanne(tz.modelData).slice(0, 5))
                leise: true
            }
            MouseArea {
                id: tzm
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    wurzel.gewaehlt = tz.modelData.uid + tz.modelData.instanz;
                    wurzel.suchenBeenden();
                    wurzel.zeigeTag(Z.lies(tz.modelData.beginn));
                }
                onDoubleClicked: wurzel.bearbeite(tz.modelData)
            }
        }
        footer: Column {
            width: trefferListe.width
            spacing: 4
            topPadding: 8
            Repeater {
                model: wurzel.treffer.aufgaben
                Rectangle {
                    required property var modelData
                    width: parent.width
                    height: 42
                    radius: 12
                    color: Optik.erhoben
                    Symbol {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        name: parent.modelData.erledigt ? "check_circle" : "radio_button_unchecked"
                        color: parent.modelData.farbe
                    }
                    Schrift {
                        x: 40
                        width: parent.width - 60
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData.titel
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: wurzel.oeffneAufgabe(parent.modelData)
                    }
                }
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: wurzel.treffer.termine.length + wurzel.treffer.aufgaben.length === 0
            symbol: "search"
            titel: Sprache.t("Nichts gefunden", "Nothing found")
            text: Sprache.t("Gesucht wird in Titel, Ort und Notiz aller Kalender.", "Title, location and notes of all calendars are searched.")
        }
    }
    signal suchenBeendet
    function suchenBeenden() {
        suchenBeendet();
    }

    // ── Blätter ──
    // Kurzinfo und Schnelleingabe erst beim ersten Gebrauch laden (Speicher)
    Loader {
        id: schnellLader
        anchors.fill: parent
        z: 160
        active: false
        sourceComponent: SchnellEingabe {
            kal: wurzel
        }
    }
    Loader {
        id: infoLader
        anchors.fill: parent
        z: 150
        active: false
        sourceComponent: TerminInfo {
            kal: wurzel
            onOffenChanged: if (!offen)
                wurzel.forceActiveFocus()
        }
    }
    readonly property QtObject info: QtObject {
        function zeige(t, q) {
            infoLader.active = true;
            infoLader.item.zeige(t, q);
        }
        function zu() {
            if (infoLader.item)
                infoLader.item.zu();
        }
    }
    readonly property QtObject schnell: QtObject {
        function zeige(d) {
            schnellLader.active = true;
            schnellLader.item.zeige(d);
        }
    }
    Editor {
        id: editor
        kal: wurzel
        onGeschlossen: wurzel.forceActiveFocus()
    }
    AufgabeBlatt {
        id: aufgabeBlatt
        kal: wurzel
        onGeschlossen: wurzel.forceActiveFocus()
    }
    KalenderBlatt {
        id: kalenderBlatt
        kal: wurzel
        onGeschlossen: wurzel.forceActiveFocus()
    }
    Konto {
        id: konto
        kal: wurzel
        onGeschlossen: wurzel.forceActiveFocus()
    }
    // Nur dieses / alle folgenden
    Blatt {
        id: umfang
        property bool loeschen: false
        property var dann: null
        property var sonst: null
        breite: 400
        titel: loeschen ? Sprache.t("Wiederholten Termin löschen", "Delete repeating event") : Sprache.t("Wiederholten Termin ändern", "Change repeating event")
        function frage(l, f, s) {
            loeschen = l;
            dann = f;
            sonst = s ?? null;
            auf();
        }
        function waehle(u) {
            const f = dann;
            dann = null;
            sonst = null;
            offen = false;
            if (f)
                f(u);
        }
        onGeschlossen: {
            if (sonst)
                sonst();
            sonst = null;
            dann = null;
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            text: Sprache.t("Gilt das nur für diesen Termin oder auch für alle folgenden?", "Does this apply to this event only or to all future ones too?")
        }
        knoepfe: [
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: umfang.zu()
            },
            Knopf {
                text: Sprache.t("Alle folgenden", "All future")
                onGedrueckt: umfang.waehle("folgende")
            },
            Knopf {
                aktiv: true
                text: Sprache.t("Nur diesen", "This one only")
                onGedrueckt: umfang.waehle("dieses")
            }
        ]
    }
    // Import einer .ics-Datei
    Blatt {
        id: importBlatt
        property string pfad: ""
        property string ziel: ""
        breite: 440
        titel: Sprache.t("Kalender importieren", "Import calendar")
        function zeige(p) {
            pfad = p;
            pfadFeld.text = p;
            ziel = "";
            auf();
        }
        Feld {
            id: pfadFeld
            width: parent.width
            hinweis: Sprache.t("Pfad der .ics-Datei", "Path of the .ics file")
        }
        Row {
            spacing: 10
            Schrift {
                width: 96
                height: 34
                leise: true
                text: Sprache.t("Wohin", "Into")
            }
            Ausklapper {
                width: 240
                wert: importBlatt.ziel
                werte: [["", "Neuer Kalender", "New calendar"]].concat(wurzel.kalender.filter(k => !k.nurLesen).map(k => [k.id, k.name, k.name, k.farbe]))
                onGewaehlt: w => importBlatt.ziel = w
            }
        }
        knoepfe: [
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: importBlatt.zu()
            },
            Knopf {
                aktiv: true
                text: Sprache.t("Importieren", "Import")
                onGedrueckt: {
                    importBlatt.zu();
                    wurzel.ruf("import", { datei: pfadFeld.text.trim().replace(/^~/, Quickshell.env("HOME")), kalender: importBlatt.ziel }, o => wurzel.melde(Sprache.t((o?.anzahl ?? 0) + " Einträge importiert", (o?.anzahl ?? 0) + " items imported")));
                }
            }
        ]
    }
    Rueckfrage {
        id: rueckfrage
    }
    // Kurze Meldung unten
    Rectangle {
        id: meldung
        property alias text: mt.text
        property Timer zeit: Timer {
            interval: 3500
        }
        z: 300
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: zeit.running ? 18 : -height
        width: Math.min(parent.width - 40, mt.implicitWidth + 36)
        height: 38
        radius: 19
        color: Optik.dunkel ? "#2e3138" : "#202227"
        opacity: zeit.running ? 1 : 0
        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Text {
            id: mt
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.parent.width - 76)
            elide: Text.ElideRight
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
        }
    }
}
