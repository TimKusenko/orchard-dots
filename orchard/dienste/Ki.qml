pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.bausteine

// Der Assistent in der Oberfläche: Verlauf, offene Frage und Auskünfte, die ohne KI auskommen.
// Gesendet wird nur, was jemand selbst abschickt, und nur an den Anbieter, den er vorher gewählt hat.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("assistent.an", true)
    readonly property bool offen: Flaechen.offen === "assistent"
    // Erst beim ersten Öffnen lädt der Helfer Anbieter und Gespräche.
    property bool _gebraucht: false
    onOffenChanged: {
        if (offen)
            _gebraucht = true;
        else if (!Einstellungen.wert("assistent.verlauf", true))
            _vergiss();
    }
    // Über die Adresse statt als eingebetteter Typ: sonst kompiliert jedes Programm, das qs.dienste nutzt,
    // beim Start das ganze Assistent-Modul mit (Qt lädt alle Singletons eines Moduls samt deren Importen).
    LazyLoader {
        id: lader
        active: wurzel._gebraucht && wurzel.an
        source: Quickshell.shellPath("apps/assistent/Leitung.qml")
    }
    Connections {
        target: lader.item
        ignoreUnknownSignals: true
        function onNichtGesendet(text) {
            wurzel.offeneFrage = text;
        }
        function onBegonnen(id) {
            wurzel._eigene.push(id);
        }
        // Hier wird nur geredet. Werkzeuge brauchen die Rückfrage der App.
        function onAgentChanged() {
            if (lader.item.agent)
                lader.item.agent = false;
        }
        function onGeladenChanged() {
            wurzel._versuche();
        }
        function onLaeuftChanged() {
            if (!lader.item.laeuft && !Einstellungen.wert("assistent.verlauf", true))
                wurzel._vergiss();
            wurzel._versuche();
        }
    }
    // Der Wächter braucht kein Modell: ein kleiner Timer des Nutzers, abschaltbar in den Einstellungen.
    readonly property bool waechter: Einstellungen.wert("assistent.waechter", true)
    onWaechterChanged: _schalteWaechter()
    function _schalteWaechter() {
        if (Einstellungen.bereit)
            Quickshell.execDetached(["orchard-ki-waechter", "--schalte", waechter ? "an" : "aus"]);
    }
    // Weckwort: ein Benutzerdienst, nur wenn eingeschaltet (Vorgabe aus: Mikrofon und Privatsphäre).
    readonly property bool weckwort: an && Einstellungen.wert("assistent.weckwort", false)
    onWeckwortChanged: _schalteWeckwort()
    function _schalteWeckwort() {
        if (Einstellungen.bereit)
            Quickshell.execDetached(["orchard-weckwort", "--schalte", weckwort ? "an" : "aus"]);
    }
    Connections {
        target: Einstellungen
        function onBereitChanged() {
            wurzel._schalteWaechter();
            wurzel._schalteWeckwort();
        }
    }
    Component.onCompleted: {
        _schalteWaechter();
        _schalteWeckwort();
    }

    // Für Werkzeuge des Helfers, immer erst nach dem Ja des Nutzers aufgerufen.
    IpcHandler {
        target: "assistent"
        // Vom Weckwort-Dienst: Assistent öffnen, der dann mitliest, was der Dienst hört.
        // Hier gestartet, damit er nicht im abgeschotteten Dienst (ohne Netz) läuft.
        function zuhoeren(): void {
            Quickshell.execDetached(["orchard-app", "assistent", "zuhoeren"]);
        }
        function timer(minuten: int): string {
            if (minuten < 1 || minuten > 1440)
                return "ungültig";
            Wecker.starte(minuten);
            return "ok";
        }
        // Wetter, wie es die Karte zeigt (ohne Stundenwerte); leer, wenn es noch keins gibt.
        function wetter(): string {
            const d = Wetter.daten;
            if (!Wetter.da || !d)
                return "";
            const o = Object.assign({ ort: Wetter.ort, einheit: Wetter.fahrenheit ? "°F" : "°C" }, d);
            delete o.stunden;
            o.tage = (d.tage ?? []).slice(0, 5);
            return JSON.stringify(o);
        }
        function wecker(json: string): string {
            let w;
            try {
                w = JSON.parse(json);
            } catch (e) {
                return "ungültig";
            }
            if (!/^\d\d:\d\d$/.test(w.zeit ?? "") || !/^w[0-9a-f]{10}$/.test(w.id ?? ""))
                return "ungültig";
            Wecker.weckerSetze({ id: w.id, zeit: w.zeit, tage: (w.tage ?? []).filter(x => x >= 0 && x <= 6), name: String(w.name ?? "").slice(0, 60), an: true });
            return "ok";
        }
        function weckerWeg(id: string): string {
            if (!/^w[0-9a-f]{10}$/.test(id))
                return "ungültig";
            Wecker.weckerWeg(id);
            return "ok";
        }
    }

    readonly property var leitung: lader.item
    readonly property string gewaehlt: Einstellungen.wert("assistent.anbieter", "")
    // Vor dem ersten Laden zählt, was gewählt wurde; danach auch, ob es den Anbieter noch gibt.
    readonly property bool bereit: an && gewaehlt !== "" && (!leitung?.geladen || leitung.wahl?.id === gewaehlt && leitung.bereit)
    readonly property string womit: leitung?.wahl && gewaehlt !== "" ? (leitung.modell || leitung.wahl.name) : Einstellungen.wert("assistent.modelle." + gewaehlt, gewaehlt)

    // ── Fragen ──
    property string offeneFrage: "" // wartet im Eingabefeld
    property bool _gleich: false // wurde mit Enter abgeschickt und wartet nur noch aufs Laden
    function frage(text) {
        if (!an || text.trim() === "")
            return;
        _gebraucht = true;
        neu();
        offeneFrage = text;
        _gleich = bereit;
        Flaechen.oeffne("assistent");
        _versuche();
    }
    function _versuche() {
        if (!_gleich || !leitung?.geladen || leitung.laeuft)
            return;
        _gleich = false;
        if (sende(offeneFrage))
            offeneFrage = "";
    }
    function sende(text) {
        return bereit && leitung !== null && leitung.geladen && leitung.sende(text);
    }
    function neu() {
        auskuenfte = [];
        offeneFrage = "";
        if (leitung?.laeuft)
            leitung.stopp();
        leitung?.neu();
        if (!Einstellungen.wert("assistent.verlauf", true))
            _vergiss();
    }
    property var _eigene: [] // hier begonnene Gespräche, die ohne Verlauf wieder verschwinden
    // Löscht, was hier begonnen wurde, außer dem Gespräch, das noch offen ist. Läuft eine Antwort, danach.
    function _vergiss() {
        if (!leitung || leitung.laeuft)
            return;
        const bleibt = offen ? leitung.aktuell : "", weg = _eigene.filter(id => id !== bleibt);
        _eigene = _eigene.filter(id => id === bleibt);
        if (!offen) {
            auskuenfte = [];
            leitung.neu();
        }
        for (const id of weg)
            leitung.loesche(id);
    }
    // Das Gespräch zieht in die App um, damit nicht zwei Fenster in dasselbe schreiben.
    function inApp() {
        const id = leitung?.aktuell ?? "", entwurf = id !== "" ? offeneFrage : "";
        _eigene = _eigene.filter(x => x !== id); // gehört jetzt der App
        Flaechen.schliesse();
        Quickshell.execDetached(["orchard-app", "assistent", id !== "" ? "gespraech:" + id : offeneFrage]);
        if (!leitung?.laeuft)
            neu();
        offeneFrage = entwurf;
    }

    // ── Auskünfte ohne KI ──
    readonly property var alleSchnell: [
        { id: "akku", symbol: "battery_horiz_075", de: "Akku", en: "Battery", frageDe: "Wie lange hält der Akku?", frageEn: "How long on battery?", worte: "akku batterie strom laden battery" },
        { id: "speicher", symbol: "memory", de: "Speicher", en: "Memory", frageDe: "Ist der Speicher voll?", frageEn: "Is memory full?", worte: "speicher ram arbeitsspeicher memory" },
        { id: "platz", symbol: "hard_drive", de: "Platz", en: "Storage", frageDe: "Wie viel Platz ist frei?", frageEn: "Enough space left?", worte: "platz festplatte speicherplatz platte ssd disk storage space" },
        { id: "prozesse", symbol: "speed", de: "Langsam?", en: "Slow?", frageDe: "Was bremst gerade?", frageEn: "What is slow?", worte: "prozesse langsam bremst auslastung cpu prozessor processes slow" },
        { id: "ip", symbol: "lan", de: "Adresse", en: "Address", frageDe: "Welche IP-Adresse?", frageEn: "Which IP address?", worte: "ip ip-adresse adresse netzwerk address network" },
        { id: "warnungen", symbol: "health_and_safety", de: "Warnungen", en: "Warnings", frageDe: "Ist alles in Ordnung?", frageEn: "Is everything fine?", worte: "warnungen fehler probleme dienste geräte server warnings errors" }
    ]
    readonly property var schnell: Einstellungen.wert("assistent.schnellfragen", alleSchnell.map(q => q.id)).map(id => alleSchnell.find(q => q.id === id)).filter(q => q && (q.id !== "akku" || Akku.da))
    // [{nr, id, nach, laedt, gross, zeile, werte: [[Name, Wert, Anteil 0–1 oder null]], gut}]; nach = wie viele Zeilen das Gespräch da hatte
    property var auskuenfte: []
    property int _nr: 0

    function auskunft(id, oeffne) {
        const q = alleSchnell.find(x => x.id === id);
        if (!q || !an)
            return;
        _gebraucht = true;
        const nr = ++_nr;
        auskuenfte = auskuenfte.concat([{ nr: nr, id: id, nach: leitung?.zeilen.count ?? 0, laedt: true }]).slice(-12);
        if (oeffne && !offen)
            Flaechen.oeffne("assistent");
        if (id === "akku")
            _antwort(nr, !Akku.da ? { gross: Sprache.t("Kein Akku", "No battery"), zeile: Sprache.t("Dieser Computer hängt am Strom.", "This computer is plugged in.") } : { gross: Akku.prozent + " %", zeile: Akku.laedt ? (Akku.rest !== "" ? Sprache.t("Voll in ", "Full in ") + Akku.rest : Sprache.t("Wird geladen", "Charging")) : Akku.rest !== "" ? Sprache.t("Hält noch etwa ", "Lasts about ") + Akku.rest : Sprache.t("Läuft auf Akku", "On battery"), anteil: Akku.stand, gut: !Akku.knapp });
        else
            ruf.rufe(["orchard-ki", "auskunft", id, String(nr)]);
    }
    function _antwort(nr, a) {
        auskuenfte = auskuenfte.map(x => x.nr === nr ? Object.assign({}, x, { laedt: false }, a) : x);
    }
    Ruf {
        id: ruf
        reihe: true
        onZeile: o => wurzel._antwort(Number(o.nr), o.auskunft)
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.auskuenfte = wurzel.auskuenfte.map(x => x.laedt ? Object.assign({}, x, { laedt: false, gut: false, gross: Sprache.t("Keine Antwort", "No answer"), zeile: meldung || Sprache.t("Der Helfer orchard-ki fehlt.", "The helper orchard-ki is missing.") }) : x);
        }
    }
}
