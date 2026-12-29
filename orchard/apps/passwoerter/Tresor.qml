pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.dienste

// Verbindung zum Helfer orchard-passwoerter: Er hält den entschlüsselten Tresor nur in seinem Speicher,
// solange dieses Programm läuft. Passwörter gehen nur über stdin/stdout, nie über Argumente, Dateien oder Logs.
// Die Liste hier enthält keine Passwörter; die holt die App nur für „Zeigen“ und vergisst sie wieder.
Singleton {
    id: wurzel

    property bool offen: false
    property bool bereit: false // Helfer antwortet
    property bool bibliothek: true
    property string pfad: ""
    property var eintraege: []
    property var gruppen: []
    property string meldung: ""
    property bool meldungGut: false
    property bool beschaeftigt: false
    readonly property string tresorPfad: (Einstellungen.wert("passwoerter.tresor", "") || "").replace(/^~(?=\/)/, Quickshell.env("HOME"))
    readonly property string vorschlag: Quickshell.env("HOME") + "/" + Sprache.t("Passwörter", "Passwords") + ".kdbx"
    readonly property int sekunden: Einstellungen.wert("passwoerter.ablageSekunden", 30)
    // Passwörter, die länger als so viele Monate gleich sind, gelten als alt (0 = nie).
    readonly property int altMonate: Einstellungen.wert("passwoerter.altMonate", 12)
    readonly property string sortierung: Einstellungen.wert("passwoerter.sortierung", "name") // name | geaendert
    // Zwischenablage: Restsekunden bis zum Leeren (0 = nichts Geheimes kopiert oder schon geleert).
    property int ablageRest: 0
    property int ablageGesamt: 0
    property string ablageWas: ""
    // Einmalcodes aller Einträge für die Seite „Einmalcodes“: { id: { code, rest, periode } }
    property var codes: ({})
    property real codesZeit: 0 // wann die Codes geholt wurden (Sekunden)
    // Sicherheit: Zahlen und Wert 0–100 aus der Liste (ohne Passwörter gerechnet).
    readonly property var pruefung: {
        let schwach = 0, doppelt = 0, alt = 0, mitPw = 0, gut = 0;
        for (const e of eintraege) {
            if (!e.hatPasswort)
                continue;
            mitPw++;
            const s = e.stufe === "schwach", d = e.doppelt, a = istAlt(e);
            if (s)
                schwach++;
            if (d)
                doppelt++;
            if (a)
                alt++;
            if (!s && !d && !a)
                gut++;
        }
        return { schwach: schwach, doppelt: doppelt, alt: alt, mitPw: mitPw, wert: mitPw === 0 ? 100 : Math.round(100 * gut / mitPw) };
    }
    readonly property var _zaehler: ({ n: 0 })
    property var _warte: ({})

    function rufe(b, args, dann) {
        if (!dienst.running) {
            dann?.({ fehler: "Der Helfer läuft nicht.", error: "The helper is not running." });
            return;
        }
        const n = ++_zaehler.n;
        if (dann)
            _warte[n] = dann;
        dienst.write(JSON.stringify(Object.assign({ b: b, n: n }, args ?? {})) + "\n");
    }
    // Wie rufe, zeigt Fehler aber gleich als Meldung; dann(o) nur bei Erfolg.
    function tue(b, args, dann) {
        rufe(b, args, o => {
            if (o.fehler !== undefined) {
                if (o.gesperrt)
                    wurzel.offen = false;
                melde(Sprache.t(o.fehler, o.error), false);
            } else
                dann?.(o);
        });
    }
    function melde(t, gut) {
        meldung = t;
        meldungGut = gut === true;
        meldungWeg.restart();
    }
    function oeffne(pfad, passwort, schluessel, dann) {
        beschaeftigt = true;
        rufe("oeffne", { pfad: pfad, passwort: passwort, schluessel: schluessel ?? "" }, o => {
            beschaeftigt = false;
            if (o.ok) {
                Einstellungen.setze("passwoerter.tresor", pfad);
                wurzel.pfad = pfad;
                wurzel.offen = true;
                lade();
            }
            dann?.(o);
        });
    }
    function neu(pfad, passwort, schluessel, dann) {
        beschaeftigt = true;
        rufe("neu", { pfad: pfad, passwort: passwort, schluessel: schluessel ?? "" }, o => {
            beschaeftigt = false;
            if (o.ok) {
                Einstellungen.setze("passwoerter.tresor", pfad);
                wurzel.pfad = pfad;
                wurzel.offen = true;
                lade();
            }
            dann?.(o);
        });
    }
    function sperren() {
        offen = false;
        eintraege = [];
        gruppen = [];
        codes = ({});
        rufe("sperre", {});
    }
    function lade(dann) {
        tue("liste", {}, o => {
            wurzel.eintraege = o.eintraege;
            wurzel.gruppen = o.gruppen;
            dann?.();
        });
    }
    function kopiere(id, feld) {
        const namen = { passwort: ["Passwort", "Password"], nutzer: ["Benutzername", "User name"], totp: ["Einmalcode", "One-time code"], url: ["Adresse", "Address"] };
        const n = namen[feld] ?? namen.passwort;
        tue("kopiere", { id: id, feld: feld, sekunden: sekunden }, () => {
            if (feld === "url" || sekunden <= 0)
                melde(Sprache.t(n[0] + " kopiert", n[1] + " copied"), true);
            else
                ablageLaeuft(Sprache.t(n[0], n[1]));
        });
    }
    // Countdown unten anzeigen, bis der Helfer die Zwischenablage leert.
    function ablageLaeuft(was) {
        ablageWas = was;
        ablageGesamt = sekunden;
        ablageRest = sekunden;
        meldung = "";
    }
    function leereJetzt() {
        ablageRest = 0;
        tue("leereJetzt", {}, o => melde(o.geleert ? Sprache.t("Zwischenablage geleert", "Clipboard cleared") : Sprache.t("Dort lag schon etwas anderes – nichts geleert", "Something else was there already – nothing cleared"), true));
    }
    function ladeCodes() {
        rufe("codes", {}, o => {
            if (o.codes) {
                wurzel.codesZeit = Date.now() / 1000;
                wurzel.codes = o.codes;
            }
        });
    }
    function istAlt(e) {
        return altMonate > 0 && e.pwZeit > 0 && (Date.now() / 1000 - e.pwZeit) > altMonate * 30.44 * 86400;
    }
    // Alter als kurzer Text: „3 Tage“, „5 Monate“, „2 Jahre“.
    function alterText(t) {
        const tage = Math.max(0, Math.floor((Date.now() / 1000 - t) / 86400));
        if (tage < 1)
            return Sprache.t("heute", "today");
        if (tage < 45)
            return tage === 1 ? Sprache.t("1 Tag", "1 day") : Sprache.t(tage + " Tagen", tage + " days");
        const m = Math.round(tage / 30.44);
        if (m < 24)
            return Sprache.t(m + " Monaten", m + " months");
        const j = Math.floor(tage / 365.25);
        return Sprache.t(j + " Jahren", j + " years");
    }
    // Warum ein Eintrag in „Sicherheit“ steht – kurz für die Liste.
    function gruende(e) {
        const g = [];
        if (e.stufe === "schwach")
            g.push(Sprache.t("Schwach", "Weak"));
        if (e.doppelt)
            g.push(Sprache.t(e.doppeltAnzahl + "× benutzt", "Used " + e.doppeltAnzahl + "×"));
        if (istAlt(e))
            g.push(Sprache.t("Alt", "Old"));
        return g.join(" · ");
    }
    // Für die Liste: Treffer nach Suchtext und Bereich (alle, favoriten, totp, sicherheit, g:<gruppe>).
    // art (nur Sicherheit): schwach | doppelt | alt. Mehrere Suchwörter müssen alle vorkommen.
    function filtere(bereich, suche, art) {
        const woerter = (suche ?? "").trim().toLowerCase().split(/\s+/).filter(w => w !== "");
        const aus = eintraege.filter(e => {
            if (bereich === "favoriten" && !e.favorit)
                return false;
            if (bereich === "totp" && !e.totp)
                return false;
            if (bereich === "sicherheit") {
                const s = e.stufe === "schwach", d = e.doppelt, a = istAlt(e);
                if (art === "schwach" ? !s : art === "doppelt" ? !d : art === "alt" ? !a : !(s || d || a))
                    return false;
            }
            if (bereich.startsWith("g:") && e.gruppe !== bereich.slice(2) && !e.gruppe.startsWith(bereich.slice(2) + "/"))
                return false;
            if (woerter.length === 0)
                return true;
            const t = (e.titel + " " + e.nutzer + " " + e.url + " " + e.gruppe).toLowerCase();
            return woerter.every(w => t.indexOf(w) >= 0);
        });
        if (sortierung === "geaendert")
            aus.sort((a, b) => b.geaendert - a.geaendert);
        else if (bereich === "sicherheit" && art === "doppelt")
            aus.sort((a, b) => a.doppeltGruppe - b.doppeltGruppe);
        return aus;
    }
    // Ruhige Farbe je Eintrag für die Anfangsbuchstaben-Scheibe.
    function farbe(t) {
        let h = 0;
        for (let i = 0; i < t.length; i++)
            h = (h * 31 + t.charCodeAt(i)) % 360;
        return Qt.hsla(h / 360, 0.55, Optik.dunkel ? 0.52 : 0.48, 1);
    }

    // Läuft nur, solange ein kopiertes Geheimnis auf das Leeren wartet.
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.ablageRest > 0
        onTriggered: wurzel.ablageRest = Math.max(0, wurzel.ablageRest - 1)
    }
    Timer {
        id: meldungWeg
        interval: 4000
        onTriggered: wurzel.meldung = ""
    }

    // Nach Leerlauf sperren (Einstellung, Vorgabe 5 Minuten). Zählt am ganzen Rechner, nicht nur hier.
    IdleMonitor {
        readonly property real minuten: Einstellungen.wert("passwoerter.sperreMinuten", 5)
        enabled: wurzel.offen && minuten > 0
        timeout: Math.max(1, minuten) * 60
        respectInhibitors: false
        onIsIdleChanged: if (isIdle)
            wurzel.sperren()
    }
    // Die Bildschirmsperre ruft das hier, damit der Tresor mit dem Bildschirm zugeht.
    IpcHandler {
        target: "passwoerter"
        function sperren(): void {
            if (Einstellungen.wert("passwoerter.mitBildschirm", true))
                wurzel.sperren();
        }
    }

    Process {
        id: dienst
        command: ["orchard-passwoerter", "dienst"]
        running: true
        stdinEnabled: true
        environment: ({
                ORCHARD_LANG: Sprache.deutsch ? "de" : "en"
            })
        onStarted: wurzel.rufe("zustand", {}, o => {
            wurzel.bereit = true;
            wurzel.bibliothek = o.bibliothek !== false;
            wurzel.offen = o.offen === true;
        })
        stdout: SplitParser {
            onRead: z => {
                let o;
                try {
                    o = JSON.parse(z);
                } catch (e) {
                    return;
                }
                const dann = wurzel._warte[o.n];
                if (dann) {
                    delete wurzel._warte[o.n];
                    dann(o);
                }
            }
        }
        // Bewusst nichts ins Log: Der Helfer schreibt ohnehin nur „interner Fehler“.
        stderr: SplitParser {
            onRead: z => {}
        }
        onExited: {
            wurzel.offen = false;
            wurzel.bereit = false;
            wurzel.eintraege = [];
            wurzel.codes = ({});
            wurzel.ablageRest = 0;
            wurzel._warte = ({});
            neustart.restart();
        }
    }
    Timer {
        id: neustart
        interval: 1500
        onTriggered: dienst.running = true
    }
}
