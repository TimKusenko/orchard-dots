pragma Singleton

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Verbindung zu orchard-geschaeft-dashboards: Liste, Speichern, Löschen und kleine Helfer für die Anzeige.
// Abgefragt wird in den Karten selbst, jede für sich, und nur solange sie zu sehen ist.
Singleton {
    id: wurzel

    property var liste: []
    property string browser: ""
    property bool geladen: false
    property var _warte: []

    function befehl(name) {
        return ["orchard-geschaeft-dashboards", name];
    }
    function lade() {
        tue("liste", {}, o => {
            wurzel.liste = o.dashboards;
            wurzel.browser = o.browser ?? "";
            wurzel.geladen = true;
        });
    }
    // Läuft nacheinander; dann(antwort) bei Erfolg, sonst(text) bei Fehler.
    function tue(name, daten, dann, sonst) {
        _warte.push({ dann: dann, sonst: sonst, antwort: null });
        ruf.rufe(befehl(name), JSON.stringify(daten ?? {}));
    }
    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (wurzel._warte.length > 0)
                wurzel._warte[0].antwort = o;
        }
        onFertig: (code, text) => {
            const a = wurzel._warte.shift();
            if (!a)
                return;
            if (code === 0 && a.antwort) {
                if (a.dann)
                    a.dann(a.antwort);
            } else if (a.sonst)
                a.sonst(text !== "" ? text : Sprache.t("Das hat nicht geklappt.", "That did not work."));
        }
        // Lässt sich der Helfer gar nicht starten, kommt kein „fertig".
        onLaeuftChanged: if (!laeuft && wurzel._warte.length > 0)
            Qt.callLater(() => {
                if (ruf.laeuft)
                    return;
                const offen = wurzel._warte;
                wurzel._warte = [];
                for (const a of offen)
                    if (a.sonst)
                        a.sonst(Sprache.t("orchard-geschaeft-dashboards fehlt. Bitte Orchard neu installieren.", "orchard-geschaeft-dashboards is missing. Please reinstall Orchard."));
            })
    }

    // ── Anzeige ──
    readonly property var arten: [["web", "Web-Adresse", "Web address"], ["grafana", "Grafana", "Grafana"], ["uptime", "Uptime Kuma", "Uptime Kuma"], ["finanz", "Rechnungen & Finanzen", "Invoices & finance"]]
    function symbol(art) {
        return ({ web: "language", grafana: "monitoring", uptime: "monitor_heart", finanz: "payments" })[art] ?? "dashboard";
    }
    function artName(d) {
        if (d.art === "finanz")
            return ({ invoiceninja: "Invoice Ninja", firefly: "Firefly III", json: Sprache.t("JSON-Adresse", "JSON address") })[d.quelle] ?? "";
        const a = arten.find(x => x[0] === d.art);
        return a ? Sprache.t(a[1], a[2]) : "";
    }
    readonly property var kennzahlen: ({
            invoiceninja: [["offen", "Offene Rechnungen", "Unpaid invoices"], ["ueberfaellig", "Überfällige Rechnungen", "Overdue invoices"]],
            firefly: [["kontostand", "Kontostand", "Balance"], ["ausgaben", "Ausgaben diesen Monat", "Spent this month"], ["einnahmen", "Einnahmen diesen Monat", "Earned this month"], ["vermoegen", "Vermögen", "Net worth"]]
        })
    function kennzahlName(d) {
        const k = (kennzahlen[d.quelle] ?? []).find(x => x[0] === d.kennzahl);
        return k ? Sprache.t(k[1], k[2]) : Sprache.t("Wert", "Value");
    }
    function rechner(url) {
        const m = /^https?:\/\/([^\/:?#]+)/.exec(url ?? "");
        return m ? m[1] : "";
    }
    // Zahl mit Einheit, nach der Sprache formatiert. Bytes werden lesbar, Geld hat zwei Stellen.
    function zahl(w, einheit, stellen) {
        if (w === null || w === undefined)
            return "–";
        einheit = einheit ?? "";
        if (einheit === "B") {
            const namen = ["B", "KB", "MB", "GB", "TB"];
            let i = 0;
            while (Math.abs(w) >= 1000 && i < namen.length - 1) {
                w /= 1000;
                i++;
            }
            return w.toLocaleString(Sprache.gebiet, "f", i === 0 ? 0 : 1) + " " + namen[i];
        }
        const geld = /^[€$£¥]$|^[A-Z]{3}$/.test(einheit);
        const n = stellen !== undefined && stellen !== null ? stellen : geld ? 2 : Math.abs(w) >= 100 || Number.isInteger(w) ? 0 : Math.abs(w) >= 10 ? 1 : 2;
        const s = (w < 0 ? "−" : "") + Math.abs(w).toLocaleString(Sprache.gebiet, "f", n);
        return einheit === "" ? s : s + (einheit === "%" ? " %" : " " + einheit);
    }
    function zustandFarbe(z) {
        return z === "hoch" ? Optik.gut : z === "runter" ? Optik.warnung : z === "wartung" ? Optik.akzent : Optik.leise;
    }
    function zustandName(z) {
        return ({ hoch: Sprache.t("erreichbar", "up"), runter: Sprache.t("gestört", "down"), wartend: Sprache.t("wartet", "pending"), wartung: Sprache.t("Wartung", "maintenance") })[z] ?? Sprache.t("unbekannt", "unknown");
    }
}
