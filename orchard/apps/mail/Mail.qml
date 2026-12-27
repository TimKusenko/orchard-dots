import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.dateien as D

// Mail: links die Postfächer (eigene Seitenleiste im AppFenster), in der Mitte die Liste, rechts die Mail.
// Alles Netz macht „orchard-mail dienst“; hier liegt nur, was gerade zu sehen ist.
Item {
    id: wurzel

    property var fenster: null
    readonly property alias dienst: helfer
    property var konten: []
    property var ansicht: ({ art: "eingang", konto: "", ordner: "" })
    property var liste: []
    property bool mehr: false
    property bool laedt: false
    property bool geladen: false
    property var auswahl: [] // Schlüssel „konto\nordner\nuid“
    property var aktuell: null // Zeile der offenen Mail
    property var nachricht: null
    property bool liestNachricht: false
    property string nachrichtFehler: ""
    property var faden: []
    property var zahlen: ({})
    property var status: ({}) // konto → {laeuft, fehler, zeit}
    property var entwuerfe: []
    property string suche: ""
    property bool nurUngelesen: false
    property bool einrichten: false
    property bool leisteOffen: false // nur bei schmalem Fenster
    property var bearbeite: null // Konto, dessen Angaben gerade offen sind
    property var _verfassen: []
    readonly property bool unterhaltungen: Einstellungen.wert("mail.unterhaltungen", true) === true
    readonly property bool zeigtEntwuerfe: ansicht.art === "entwuerfe_lokal"
    readonly property bool gleichtAb: {
        for (const k in status)
            if (status[k].laeuft)
                return true;
        return false;
    }
    readonly property string titel: {
        if (suche !== "")
            return Sprache.t("Suche", "Search");
        const a = ansicht;
        const n = { eingang: ["Eingang", "Inbox"], markiert: ["Markiert", "Flagged"], gesendet: ["Gesendet", "Sent"], entwuerfe_lokal: ["Entwürfe", "Drafts"] }[a.art];
        if (a.art === "ordner") {
            const k = konten.find(x => x.id === a.konto);
            const o = k ? k.ordner.find(x => x.name === a.ordner) : null;
            return o ? (o.rolle !== "" ? rollenName(o.rolle) : o.kurz) : "";
        }
        if (a.konto !== "" && n) {
            const k = konten.find(x => x.id === a.konto);
            return Sprache.t(n[0], n[1]) + (k ? " – " + k.name : "");
        }
        return n ? Sprache.t(n[0], n[1]) : "";
    }

    function rollenName(r) {
        const n = { eingang: ["Eingang", "Inbox"], entwuerfe: ["Entwürfe", "Drafts"], gesendet: ["Gesendet", "Sent"], archiv: ["Archiv", "Archive"], spam: ["Werbung", "Junk"], papierkorb: ["Papierkorb", "Trash"] }[r];
        return n ? Sprache.t(n[0], n[1]) : r;
    }
    function rollenSymbol(r) {
        return ({ eingang: "inbox", entwuerfe: "draft", gesendet: "send", archiv: "archive", spam: "report", papierkorb: "delete" })[r] ?? "folder";
    }
    function schluessel(z) {
        return z.k + "\n" + z.o + "\n" + z.u;
    }
    function gewaehlt(z) {
        return auswahl.indexOf(schluessel(z)) >= 0;
    }
    function gewaehlteZeilen() {
        const s = new Set(auswahl);
        const z = liste.filter(x => s.has(schluessel(x)));
        return z.length > 0 ? z : (aktuell ? [aktuell] : []);
    }
    function melde(text) {
        hinweis.zeige(text);
    }

    // ── Laden ──
    function ladeKonten() {
        helfer.frage("konten", {}, o => {
            if (o.konten) {
                wurzel.konten = o.konten;
                wurzel.geladen = true;
                if (o.konten.length === 0)
                    wurzel.einrichten = true;
            }
        });
    }
    function ladeListe() {
        if (zeigtEntwuerfe) {
            helfer.frage("entwuerfe", {}, o => {
                if (o.entwuerfe)
                    wurzel.entwuerfe = o.entwuerfe;
            });
            return;
        }
        laedt = true;
        const a = ansicht;
        helfer.frage("liste", { ansicht: a.art, konto: a.konto, ordner: a.ordner, text: suche, ueberall: suche !== "", nurUngelesen: nurUngelesen }, o => {
            if (!o.liste)
                return;
            wurzel.liste = o.liste;
            wurzel.mehr = o.mehr === true;
            wurzel.zahlen = o.zahlen ?? wurzel.zahlen;
            // Die offene Mail bleibt offen, solange sie noch in der Liste ist (auch nach dem Abgleich).
            if (wurzel.aktuell) {
                const s = wurzel.schluessel(wurzel.aktuell);
                const neu = o.liste.find(x => wurzel.schluessel(x) === s);
                if (neu)
                    wurzel.aktuell = neu;
            }
            wurzel.auswahl = wurzel.auswahl.filter(s => o.liste.some(x => wurzel.schluessel(x) === s));
        }, () => wurzel.laedt = false);
    }
    function zeige(art, konto, ordner) {
        ansicht = { art: art, konto: konto ?? "", ordner: ordner ?? "" };
        leisteOffen = false;
        auswahl = [];
        aktuell = null;
        nachricht = null;
        faden = [];
        if (suche !== "")
            liste_.leereSuche();
        ladeListe();
        if (art === "ordner")
            helfer.frage("abgleich", { konto: konto, ordner: ordner });
    }
    function abrufen() {
        helfer.frage("abgleich", ansicht.art === "ordner" ? { konto: ansicht.konto, ordner: ansicht.ordner } : (ansicht.konto !== "" ? { konto: ansicht.konto } : {}), null, f => {
            if (f !== "")
                wurzel.melde(f);
        });
    }
    function aeltere() {
        const ziele = ansicht.art === "ordner" ? [{ konto: ansicht.konto, ordner: ansicht.ordner }] : konten.filter(k => ansicht.konto === "" || k.id === ansicht.konto).map(k => ({ konto: k.id }));
        laedt = true;
        for (const z of ziele)
            helfer.frage("aeltere", z, null, () => wurzel.ladeListe());
    }
    function sucheServer() {
        if (suche.length >= 2)
            helfer.frage("suche_server", { text: suche });
    }

    // ── Auswahl und Lesen ──
    function waehle(z, mod) {
        if (mod & Qt.ControlModifier) {
            const s = schluessel(z);
            auswahl = auswahl.indexOf(s) >= 0 ? auswahl.filter(x => x !== s) : auswahl.concat([s]);
            return;
        }
        if ((mod & Qt.ShiftModifier) && aktuell) {
            const a = liste.findIndex(x => schluessel(x) === schluessel(aktuell));
            const b = liste.findIndex(x => schluessel(x) === schluessel(z));
            if (a >= 0 && b >= 0) {
                auswahl = liste.slice(Math.min(a, b), Math.max(a, b) + 1).map(schluessel);
                return;
            }
        }
        auswahl = [schluessel(z)];
        oeffne(z);
    }
    function oeffne(z) {
        aktuell = z;
        nachrichtFehler = "";
        if (!nachricht || schluessel(nachricht) !== schluessel(z))
            liestNachricht = true;
        lies(z, false);
        faden = [];
        if (z.anzahl > 1 || unterhaltungen)
            helfer.frage("faden", { konto: z.k, faden: z.faden, ordner: z.o }, o => {
                if (o.faden && wurzel.aktuell && wurzel.schluessel(wurzel.aktuell) === wurzel.schluessel(z))
                    wurzel.faden = o.faden;
            });
    }
    function lies(z, bilder) {
        const s = schluessel(z);
        helfer.frage("nachricht", { konto: z.k, ordner: z.o, uid: z.u, bilder: bilder === true }, o => {
            if (o.nachricht && wurzel.aktuell && (wurzel.schluessel(wurzel.aktuell) === s || bilder === true)) {
                wurzel.nachricht = o.nachricht;
                if (!o.nachricht.gelesen && Einstellungen.wert("mail.gelesen", true) === true)
                    gelesenSpaeter.restart();
            }
        }, f => {
            wurzel.liestNachricht = false;
            if (f !== "" && wurzel.aktuell && wurzel.schluessel(wurzel.aktuell) === s) {
                wurzel.nachricht = null;
                wurzel.nachrichtFehler = f;
            }
        });
    }
    // Aus der Unterhaltung eine andere Mail aufschlagen (bleibt in der Liste dieselbe Zeile).
    function lieseAusFaden(f) {
        liestNachricht = true;
        helfer.frage("nachricht", { konto: f.k, ordner: f.o, uid: f.u }, o => {
            if (o.nachricht)
                wurzel.nachricht = o.nachricht;
        }, () => wurzel.liestNachricht = false);
    }
    Timer {
        id: gelesenSpaeter
        interval: 900
        onTriggered: if (wurzel.nachricht && !wurzel.nachricht.gelesen)
            wurzel.markiere([{ k: wurzel.nachricht.k, o: wurzel.nachricht.o, u: wurzel.nachricht.u }], "gelesen", true, true)
    }
    function naechste(um) {
        if (liste.length === 0)
            return;
        const i = aktuell ? liste.findIndex(x => schluessel(x) === schluessel(aktuell)) : -1;
        const j = Math.max(0, Math.min(liste.length - 1, i + um));
        waehle(liste[j], 0);
        liste_.zeigeZeile(j);
    }

    // ── Aktionen ──
    function markiere(zeilen, flag, an, still) {
        if (zeilen.length === 0)
            return;
        helfer.frage("markiere", { eintraege: zeilen.map(z => ({ k: z.k, o: z.o, u: z.u })), flag: flag, an: an }, null, f => {
            if (f !== "" && !still)
                wurzel.melde(f);
        });
        // Gleich zeigen, nicht auf den Server warten.
        const s = new Set(zeilen.map(schluessel));
        const feld = flag === "gelesen" ? "gelesen" : flag === "markiert" ? "markiert" : "";
        if (feld !== "") {
            liste = liste.map(x => s.has(schluessel(x)) ? Object.assign({}, x, { [feld]: an }) : x);
            if (nachricht && s.has(schluessel(nachricht)))
                nachricht = Object.assign({}, nachricht, { [feld]: an });
        }
    }
    function umschalten(flag) {
        const z = gewaehlteZeilen();
        if (z.length > 0)
            markiere(z, flag, !z[0][flag]);
    }
    function verschiebe(zeilen, ziel) {
        if (zeilen.length === 0)
            return;
        const endgueltig = ziel === "papierkorb" && zeilen.every(z => z.rolle === "papierkorb");
        const los = () => {
            // Gleich aus der Liste nehmen und die nächste Mail aufschlagen.
            const s = new Set(zeilen.map(schluessel));
            const i = aktuell ? liste.findIndex(x => schluessel(x) === schluessel(aktuell)) : -1;
            const rest = liste.filter(x => !s.has(schluessel(x)));
            liste = rest;
            auswahl = [];
            if (aktuell && s.has(schluessel(aktuell))) {
                nachricht = null;
                faden = [];
                aktuell = null;
                if (rest.length > 0)
                    waehle(rest[Math.min(Math.max(0, i), rest.length - 1)], 0);
            }
            helfer.frage("verschiebe", { eintraege: zeilen.map(z => ({ k: z.k, o: z.o, u: z.u })), ziel: ziel }, null, f => {
                if (f !== "") {
                    wurzel.melde(f);
                    wurzel.ladeListe();
                }
            });
        };
        if (endgueltig && Einstellungen.wert("mail.fragen", true) === true)
            rueckfrage.frage(Sprache.t("Endgültig löschen?", "Delete permanently?"), zeilen.length === 1 ? Sprache.t("Die E-Mail ist danach weg.", "The email will be gone.") : Sprache.t(zeilen.length + " E-Mails sind danach weg.", zeilen.length + " emails will be gone."), Sprache.t("Löschen", "Delete"), true, los);
        else
            los();
    }
    function verfasse(vorlage) {
        if (konten.length === 0) {
            einrichten = true;
            return;
        }
        const f = verfassenTeil.createObject(wurzel, { mail: wurzel, vorlage: vorlage ?? {} });
        _verfassen = _verfassen.concat([f]);
    }
    function antworte(art) {
        const z = nachricht ?? aktuell;
        if (!z)
            return;
        helfer.frage("vorbereiten", { konto: z.k, ordner: z.o, uid: z.u, art: art }, o => {
            if (o.vorlage)
                wurzel.verfasse(o.vorlage);
        }, f => {
            if (f !== "")
                wurzel.melde(f);
        });
    }
    function anhang(a, zeigen) {
        const n = nachricht;
        helfer.frage("anhang", { konto: n.k, ordner: n.o, uid: n.u, teil: a.teil, ziel: zeigen ? "zeigen" : "" }, o => {
            if (!o.pfad)
                return;
            if (zeigen)
                Quickshell.execDetached(["xdg-open", o.pfad]);
            else
                wurzel.melde(Sprache.t("Gesichert in Downloads: ", "Saved to Downloads: ") + o.pfad.split("/").pop());
        }, f => {
            if (f !== "")
                wurzel.melde(f);
        });
    }
    function zeigeMenue(z, x, y) {
        if (!gewaehlt(z))
            waehle(z, 0);
        const zeilen = gewaehlteZeilen();
        const eine = zeilen.length === 1;
        const k = konten.find(x => x.id === z.k);
        const ziele = (k ? k.ordner : []).filter(o => o.waehlbar && o.name !== z.o && o.rolle !== "entwuerfe").map(o => ({ symbol: rollenSymbol(o.rolle), text: o.rolle !== "" ? rollenName(o.rolle) : "   ".repeat(o.tiefe) + o.kurz, tun: () => wurzel.verschiebe(zeilen, o.name) }));
        menue.zeige(x, y, [
            { symbol: "reply", text: Sprache.t("Antworten", "Reply"), taste: "Strg+R", aus: !eine, tun: () => wurzel.antworte("antwort") },
            { symbol: "reply_all", text: Sprache.t("Allen antworten", "Reply All"), aus: !eine, tun: () => wurzel.antworte("alle") },
            { symbol: "forward", text: Sprache.t("Weiterleiten", "Forward"), aus: !eine, tun: () => wurzel.antworte("weiter") },
            null,
            { symbol: z.gelesen ? "mark_email_unread" : "mark_email_read", text: z.gelesen ? Sprache.t("Als ungelesen markieren", "Mark as Unread") : Sprache.t("Als gelesen markieren", "Mark as Read"), tun: () => wurzel.markiere(zeilen, "gelesen", !z.gelesen) },
            { symbol: "flag", text: z.markiert ? Sprache.t("Markierung entfernen", "Unflag") : Sprache.t("Markieren", "Flag"), tun: () => wurzel.markiere(zeilen, "markiert", !z.markiert) },
            null,
            { symbol: "archive", text: Sprache.t("Archivieren", "Archive"), aus: z.rolle === "archiv", tun: () => wurzel.verschiebe(zeilen, "archiv") },
            { symbol: "report", text: Sprache.t("Als Werbung einstufen", "Move to Junk"), aus: z.rolle === "spam", tun: () => wurzel.verschiebe(zeilen, "spam") },
            { symbol: "delete", text: z.rolle === "papierkorb" ? Sprache.t("Endgültig löschen", "Delete Permanently") : Sprache.t("Löschen", "Delete"), taste: "Entf", gefahr: true, tun: () => wurzel.verschiebe(zeilen, "papierkorb") }
        ].concat(ziele.length > 0 ? [null, { symbol: "drive_file_move", text: Sprache.t("Verschieben nach …", "Move to …"), tun: () => menue.zeige(x + 20, y + 20, ziele, 240) }] : []), 250);
    }
    function kontoMenue(k, x, y) {
        menue.zeige(x, y, [
            { symbol: "sync", text: Sprache.t("Abrufen", "Get Mail"), tun: () => helfer.frage("abgleich", { konto: k.id, ordnerliste: true }) },
            { symbol: "manage_accounts", text: Sprache.t("Kontoangaben …", "Account Details …"), tun: () => {
                    wurzel.bearbeite = k;
                    wurzel.einrichten = true;
                } },
            null,
            { symbol: "delete", gefahr: true, text: Sprache.t("Konto entfernen …", "Remove Account …"), tun: () => wurzel.entferne(k) }
        ], 230);
    }
    function entferne(k) {
        rueckfrage.frage(Sprache.t("„" + k.name + "“ entfernen?", "Remove “" + k.name + "”?"), Sprache.t("Die Mails bleiben auf dem Server. Auf diesem Rechner verschwinden Zwischenspeicher, Passwort und Entwürfe des Kontos.", "Your mail stays on the server. The cache, password and drafts of this account are removed from this computer."), Sprache.t("Entfernen", "Remove"), true, () => {
            helfer.frage("konto_loeschen", { id: k.id }, null, f => {
                if (f !== "")
                    wurzel.melde(f);
                if (wurzel.ansicht.konto === k.id)
                    wurzel.zeige("eingang");
                wurzel.ladeKonten();
                wurzel.ladeListe();
            });
        });
    }
    function kontoFertig(k) {
        einrichten = false;
        bearbeite = null;
        ladeKonten();
        if (k)
            helfer.frage("abgleich", { konto: k.id, ordnerliste: true }, null, () => wurzel.ladeListe());
    }

    Component.onCompleted: {
        // Menü und Rückfrage liegen über dem ganzen Fenster (auch über der Seitenleiste); Lage in Fensterkoordinaten.
        const grund = wurzel.Window.window ? wurzel.Window.window.contentItem : null;
        if (grund) {
            menue.parent = grund;
            rueckfrage.parent = grund;
        }
        ladeKonten();
        ladeListe();
    }

    Dienst {
        id: helfer
        onEreignis: o => {
            if (o.ereignis === "bereit") {
                wurzel.ladeKonten();
                wurzel.ladeListe();
                helfer.frage("zeitgeber", {});
                if (wurzel.konten.length > 0 || !wurzel.geladen)
                    helfer.frage("abgleich", {});
            } else if (o.ereignis === "geaendert")
                neuLaden.restart();
            else if (o.ereignis === "konten")
                wurzel.ladeKonten();
            else if (o.ereignis === "zahlen")
                wurzel.zahlen = o.zahlen;
            else if (o.ereignis === "status") {
                const s = Object.assign({}, wurzel.status);
                s[o.konto] = { laeuft: o.laeuft === true, fehler: o.fehler !== undefined ? (Sprache.deutsch ? o.fehler : o.error) : "", zeit: o.zeit ?? (s[o.konto]?.zeit ?? 0) };
                wurzel.status = s;
                if (!o.laeuft)
                    neuLaden.restart();
            }
        }
    }
    // Viele kleine Änderungen hintereinander → einmal neu lesen.
    Timer {
        id: neuLaden
        interval: 250
        onTriggered: wurzel.ladeListe()
    }
    // Fokus an den Helfer: im Vordergrund keine Mitteilung für neue Mails.
    Connections {
        target: Qt.application
        function onStateChanged() {
            helfer.sage("fokus", { an: Qt.application.state === Qt.ApplicationActive });
        }
    }

    // ── Aufteilung ──
    readonly property real listenBreite: Math.max(280, Math.min(width * 0.5, Einstellungen.wert("mail.listenBreite", 360)))
    Liste {
        id: liste_
        mail: wurzel
        x: 0
        width: wurzel.width < 760 && wurzel.aktuell ? 0 : (wurzel.width < 760 ? wurzel.width : wurzel.listenBreite)
        visible: width > 0
        height: parent.height
        knopfRand: wurzel.fenster && !wurzel.fenster.mitLeiste ? wurzel.fenster.knoepfeBreite : 0
    }
    Rectangle {
        x: liste_.width
        width: 1
        height: parent.height
        color: Optik.linie
        visible: liste_.visible && lesen.visible
        MouseArea {
            anchors.fill: parent
            anchors.margins: -4
            cursorShape: Qt.SplitHCursor
            property real start: 0
            onPressed: e => start = e.x
            onPositionChanged: e => {
                if (pressed)
                    Einstellungen.setze("mail.listenBreite", Math.round(Math.max(280, Math.min(wurzel.width * 0.5, liste_.width + e.x - start))));
            }
        }
    }
    Lesen {
        id: lesen
        mail: wurzel
        x: liste_.width + 1
        width: parent.width - x
        visible: width > 40
        height: parent.height
        schmal: wurzel.width < 760
        knopfRand: liste_.visible ? 0 : liste_.knopfRand
    }

    Einrichtung {
        id: einrichtung
        mail: wurzel
        anchors.fill: parent
        visible: wurzel.einrichten
        konto: wurzel.bearbeite
    }

    Component {
        id: verfassenTeil
        Verfassen {}
    }
    D.Menue {
        id: menue
    }
    Rueckfrage {
        id: rueckfrage
    }
    // Kurze Meldung unten (Fehler, „Gesendet“ …)
    Rectangle {
        id: hinweis
        property string text: ""
        function zeige(t) {
            text = t;
            opacity = 1;
            weg.restart();
        }
        z: 90
        opacity: 0
        visible: opacity > 0
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 20
        width: Math.min(parent.width - 40, hinweisText.implicitWidth + 36)
        height: hinweisText.implicitHeight + 18
        radius: Math.min(height / 2, 18)
        color: Optik.dunkel ? "#2a2c33" : "#1d1e22"
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Text {
            id: hinweisText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, hinweis.parent.width - 76)
            text: hinweis.text
            wrapMode: Text.Wrap
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
        }
        Timer {
            id: weg
            interval: 4500
            onTriggered: hinweis.opacity = 0
        }
    }

    Keys.onPressed: e => {
        const strg = e.modifiers & Qt.ControlModifier;
        const um = e.modifiers & Qt.ShiftModifier;
        if (einrichten)
            return;
        if (e.key === Qt.Key_Down || e.key === Qt.Key_J) {
            naechste(1);
        } else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) {
            naechste(-1);
        } else if (e.key === Qt.Key_Delete || e.key === Qt.Key_Backspace) {
            verschiebe(gewaehlteZeilen(), "papierkorb");
        } else if (strg && e.key === Qt.Key_N && !um) {
            verfasse();
        } else if (strg && e.key === Qt.Key_N && um) {
            abrufen();
        } else if (strg && e.key === Qt.Key_R) {
            antworte(um ? "alle" : "antwort");
        } else if (strg && um && e.key === Qt.Key_F) {
            antworte("weiter");
        } else if (strg && e.key === Qt.Key_F) {
            liste_.suchen();
        } else if (strg && um && e.key === Qt.Key_U) {
            umschalten("gelesen");
        } else if (strg && um && e.key === Qt.Key_L) {
            umschalten("markiert");
        } else if (strg && um && e.key === Qt.Key_A) {
            verschiebe(gewaehlteZeilen(), "archiv");
        } else if (strg && e.key >= Qt.Key_1 && e.key <= Qt.Key_3) {
            zeige(["eingang", "markiert", "entwuerfe_lokal"][e.key - Qt.Key_1]);
        } else
            return;
        e.accepted = true;
    }
}
