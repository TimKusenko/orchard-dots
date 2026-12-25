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
        tue("kopiere", { id: id, feld: feld, sekunden: sekunden }, () => melde(feld === "url" || sekunden <= 0 ? Sprache.t(n[0] + " kopiert", n[1] + " copied") : Sprache.t(n[0] + " kopiert – wird nach " + sekunden + " s geleert", n[1] + " copied – cleared after " + sekunden + " s"), true));
    }
    // Für die Liste: Treffer nach Suchtext und Bereich (alle, favoriten, totp, sicherheit, g:<gruppe>).
    function filtere(bereich, suche) {
        const s = (suche ?? "").trim().toLowerCase();
        return eintraege.filter(e => {
            if (bereich === "favoriten" && !e.favorit)
                return false;
            if (bereich === "totp" && !e.totp)
                return false;
            if (bereich === "sicherheit" && e.stufe !== "schwach" && !e.doppelt)
                return false;
            if (bereich.startsWith("g:") && e.gruppe !== bereich.slice(2) && !e.gruppe.startsWith(bereich.slice(2) + "/"))
                return false;
            return s === "" || (e.titel + " " + e.nutzer + " " + e.url + " " + e.gruppe).toLowerCase().indexOf(s) >= 0;
        });
    }
    // Ruhige Farbe je Eintrag für die Anfangsbuchstaben-Scheibe.
    function farbe(t) {
        let h = 0;
        for (let i = 0; i < t.length; i++)
            h = (h * 31 + t.charCodeAt(i)) % 360;
        return Qt.hsla(h / 360, 0.55, Optik.dunkel ? 0.52 : 0.48, 1);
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
