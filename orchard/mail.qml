//@ pragma UseQApplication
//@ pragma AppId orchard-mail
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.mail

// Mail: mehrere IMAP/SMTP-Konten, gemeinsamer Eingang, Unterhaltungen, Suche, Schreiben mit Anhängen.
// Argument „konten“ oder „neu“: gleich die Kontoeinrichtung bzw. ein neues Schreibfenster; „mailto:…“ schreibt dorthin.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Mail", "Mail")
        implicitWidth: 1180
        implicitHeight: 720
        minimumSize: Qt.size(640, 420)
        werkzeugleiste: false
        eigeneLeiste: true
        // Schmal: die Postfächer schweben auf Knopfdruck über der Liste und gehen nach der Wahl wieder zu.
        readonly property bool schmal: width < 900
        leisteUeber: schmal
        leisteAus: (mail.einrichten && mail.konten.length === 0) || (schmal && !mail.leisteOffen)
        einstellungsSeite: "programme"
        leiste: Postfaecher {
            anchors.fill: parent
            mail: mail
        }
        readonly property bool hatMail: mail.aktuell !== null
        menues: [
            { id: "ablage", punkte: [
                    { id: "neu", de: "Neue E-Mail", en: "New Email", taste: "Strg+N" },
                    { id: "abrufen", de: "Alle Konten abrufen", en: "Get All New Mail", taste: "Strg+Umschalt+N" },
                    { strich: true },
                    { id: "konto", de: "Konto hinzufügen …", en: "Add Account …" }] },
            { id: "bearbeiten", punkte: [
                    { id: "rueck", de: "Verschieben rückgängig", en: "Undo Move", taste: "Strg+Z", aus: mail._wartet === null }] },
            { id: "darstellung", punkte: [
                    { id: "unterhaltungen", de: "Nach Unterhaltungen ordnen", en: "Organise by Conversation", haken: Einstellungen.wert("mail.unterhaltungen", true) === true },
                    { id: "ungelesen", de: "Nur ungelesene", en: "Unread Only", haken: mail.nurUngelesen }] },
            { id: "postfach", de: "Postfach", en: "Mailbox", punkte: [
                    { id: "zeige.eingang", de: "Eingang", en: "Inbox", taste: "Strg+1" },
                    { id: "zeige.markiert", de: "Markiert", en: "Flagged", taste: "Strg+2" },
                    { id: "zeige.entwuerfe_lokal", de: "Entwürfe", en: "Drafts", taste: "Strg+3" },
                    { id: "zeige.gesendet", de: "Gesendet", en: "Sent" }] },
            { id: "email", de: "E-Mail", en: "Message", punkte: [
                    { id: "antworten", de: "Antworten", en: "Reply", taste: "Strg+R", aus: !hatMail },
                    { id: "alle", de: "Allen antworten", en: "Reply All", taste: "Strg+Umschalt+R", aus: !hatMail },
                    { id: "weiter", de: "Weiterleiten", en: "Forward", taste: "Strg+Umschalt+F", aus: !hatMail },
                    { strich: true },
                    { id: "gelesen", de: "Gelesen/ungelesen", en: "Mark as Read/Unread", taste: "Strg+Umschalt+U", aus: !hatMail },
                    { id: "markieren", de: "Markieren", en: "Flag", taste: "Strg+Umschalt+L", aus: !hatMail },
                    { id: "allegelesen", de: "Alle als gelesen markieren", en: "Mark All as Read" },
                    { strich: true },
                    { id: "archiv", de: "Archivieren", en: "Archive", taste: "Strg+Umschalt+A", aus: !hatMail },
                    { id: "spam", de: "Als Werbung einstufen", en: "Move to Junk", aus: !hatMail },
                    { id: "loeschen", de: "Löschen", en: "Delete", taste: "Entf", aus: !hatMail }] },
            { id: "hilfe", punkte: [
                    { id: "kuerzel", de: "Kürzel in Mail", en: "Mail Shortcuts", taste: "?" }] }
        ]
        onMenuePunkt: id => {
            if (id === "neu")
                mail.verfasse();
            else if (id === "abrufen")
                mail.dienst.frage("abgleich", {});
            else if (id === "konto") {
                mail.bearbeite = null;
                mail.einrichten = true;
            } else if (id === "unterhaltungen") {
                Einstellungen.setze("mail.unterhaltungen", Einstellungen.wert("mail.unterhaltungen", true) !== true);
                Qt.callLater(mail.ladeListe);
            } else if (id === "ungelesen")
                mail.filtere(mail.nurUngelesen ? "alle" : "ungelesen");
            else if (id === "allegelesen")
                mail.alleGelesen();
            else if (id === "rueck")
                mail.rueckgaengig();
            else if (id === "kuerzel")
                mail.zeigeKuerzel(); else if (id.startsWith("zeige."))
                mail.zeige(id.slice(6));
            else if (id === "antworten")
                mail.antworte("antwort");
            else if (id === "alle" || id === "weiter")
                mail.antworte(id);
            else if (id === "gelesen")
                mail.umschalten("gelesen");
            else if (id === "markieren")
                mail.umschalten("markiert");
            else if (id === "archiv" || id === "spam")
                mail.verschiebe(mail.gewaehlteZeilen(), id);
            else if (id === "loeschen")
                mail.verschiebe(mail.gewaehlteZeilen(), "papierkorb");
        }
        function argument_(a) {
            if (a === "konten" || a === "konto") {
                mail.bearbeite = null;
                mail.einrichten = true;
            } else if (a === "neu")
                mail.verfasse();
            else if (/^mailto:/i.test(a)) {
                const teile = a.slice(7).split("?");
                const q = {};
                for (const p of (teile[1] ?? "").split("&")) {
                    const [k, v] = p.split("=");
                    if (k)
                        q[k.toLowerCase()] = decodeURIComponent((v ?? "").replace(/\+/g, " "));
                }
                mail.verfasse({ an: decodeURIComponent(teile[0]), cc: q.cc ?? "", betreff: q.subject ?? "", text: q.body ? "\n" + q.body : undefined });
            }
        }
        onGerufen: arg => argument_(arg)
        Component.onCompleted: if (argument !== "")
            Qt.callLater(() => argument_(argument))
        Mail {
            id: mail
            anchors.fill: parent
            fenster: fenster
            focus: true
        }
    }
}
