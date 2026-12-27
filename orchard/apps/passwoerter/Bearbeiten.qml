import QtQuick
import qs.dienste
import qs.bausteine

// Neuer oder geänderter Eintrag. Das vorhandene Passwort wird nicht in das Formular geholt: Bleibt das Feld leer,
// bleibt das alte stehen. Gespeichert wird sofort verschlüsselt in die .kdbx-Datei.
Flickable {
    id: wurzel

    property var e: null // null = neu
    property string gruppeVorgabe: ""
    readonly property bool neu: e === null
    signal fertig(string id)
    signal abbrechen
    signal generator

    contentHeight: spalte.height + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    function setzePasswort(p) {
        pw.text = p;
        pw.zeigen = true;
    }
    function speichern() {
        if (titel.text.trim() === "") {
            titel.fehler = true;
            titel.forceActiveFocus();
            return;
        }
        const d = { titel: titel.text.trim(), nutzer: nutzer.text, url: url.text.trim(), notiz: notiz.text, gruppe: gruppe.text.trim() };
        if (!neu)
            d.id = e.id;
        if (pw.text !== "" || neu)
            d.passwort = pw.text;
        if (otp.text.trim() !== "" || (e?.totp && otpLoeschen.an))
            d.totp = otpLoeschen.an ? "" : otp.text.trim();
        Tresor.tue("speichere", { eintrag: d }, o => {
            pw.text = "";
            Tresor.lade();
            Tresor.melde(Sprache.t("Gespeichert", "Saved"), true);
            wurzel.fertig(o.id);
        });
    }
    Component.onCompleted: titel.forceActiveFocus()

    Column {
        id: spalte
        x: 32
        y: 28
        width: Math.min(560, wurzel.width - 64)
        spacing: 10

        Schrift {
            text: wurzel.neu ? Sprache.t("Neuer Eintrag", "New entry") : Sprache.t("Eintrag bearbeiten", "Edit entry")
            groesse: Optik.gross + 8
            font.weight: Font.Bold
        }
        Item {
            width: 1
            height: 4
        }
        component Beschriftung: Schrift {
            leise: true
            groesse: Optik.klein
            font.weight: Font.Medium
        }
        Beschriftung {
            text: Sprache.t("Name", "Name")
        }
        Eingabe {
            id: titel
            width: parent.width
            text: wurzel.e?.titel ?? ""
            hinweis: Sprache.t("z. B. Bank, E-Mail, Spiel …", "e.g. bank, e-mail, game …")
            onTextChanged: fehler = false
            onAngenommen: nutzer.forceActiveFocus()
        }
        Beschriftung {
            text: Sprache.t("Benutzername oder E-Mail", "User name or e-mail")
        }
        Eingabe {
            id: nutzer
            width: parent.width
            text: wurzel.e?.nutzer ?? ""
            hinweis: Sprache.t("Benutzername", "User name")
            onAngenommen: pw.forceActiveFocus()
        }
        Beschriftung {
            text: Sprache.t("Passwort", "Password")
        }
        Row {
            width: parent.width
            spacing: 8
            Passwortfeld {
                id: pw
                width: parent.width - erzeugen.width - 8
                height: 40
                fest: true
                hinweis: wurzel.neu ? Sprache.t("Passwort", "Password") : Sprache.t("Leer lassen = unverändert", "Leave empty = unchanged")
                onAngenommen: url.forceActiveFocus()
            }
            Knopf {
                id: erzeugen
                height: 40
                symbol: "auto_awesome"
                text: Sprache.t("Erzeugen", "Generate")
                onGedrueckt: wurzel.generator()
            }
        }
        Staerke {
            width: parent.width
            passwort: pw.text
        }
        Beschriftung {
            text: Sprache.t("Website", "Website")
        }
        Eingabe {
            id: url
            width: parent.width
            text: wurzel.e?.url ?? ""
            hinweis: "https://…"
            onAngenommen: gruppe.forceActiveFocus()
        }
        Beschriftung {
            text: Sprache.t("Gruppe", "Group")
        }
        Eingabe {
            id: gruppe
            width: parent.width
            text: wurzel.e?.gruppe ?? wurzel.gruppeVorgabe
            hinweis: Sprache.t("Ohne Gruppe – oder z. B. Arbeit, Banken/Konten", "No group – or e.g. Work, Banking/Accounts")
        }
        Flow {
            width: parent.width
            spacing: 6
            visible: Tresor.gruppen.length > 0
            Repeater {
                model: Tresor.gruppen.slice(0, 8)
                Knopf {
                    required property string modelData
                    height: 28
                    text: modelData
                    aktiv: gruppe.text === modelData
                    onGedrueckt: gruppe.text = modelData
                }
            }
        }
        Beschriftung {
            text: Sprache.t("Einmalcode (Zwei-Faktor)", "One-time code (two-factor)")
        }
        Eingabe {
            id: otp
            visible: !otpLoeschen.an
            width: parent.width
            fest: true
            hinweis: wurzel.e?.totp ? Sprache.t("Eingerichtet – leer lassen = unverändert", "Set up – leave empty = unchanged") : Sprache.t("Schlüssel oder otpauth://-Adresse aus der Einrichtung", "Key or otpauth:// address from the setup")
        }
        Row {
            visible: wurzel.e?.totp ?? false
            spacing: 10
            Schalter {
                id: otpLoeschen
                anchors.verticalCenter: parent.verticalCenter
                onUmgeschaltet: neu => an = neu
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Einmalcode entfernen", "Remove one-time code")
            }
        }
        Beschriftung {
            text: Sprache.t("Notiz", "Note")
        }
        Eingabe {
            id: notiz
            width: parent.width
            mehrzeilig: true
            text: wurzel.e?.notiz ?? ""
            hinweis: Sprache.t("Sicherheitsfragen, PIN, Hinweise …", "Security questions, PIN, hints …")
        }
        Item {
            width: 1
            height: 6
        }
        Row {
            spacing: 8
            Knopf {
                farbe: Optik.akzent
                symbol: "check"
                text: Sprache.t("Sichern", "Save")
                onGedrueckt: wurzel.speichern()
            }
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: {
                    pw.text = "";
                    wurzel.abbrechen();
                }
            }
        }
    }
    Shortcut {
        sequence: "Ctrl+S"
        onActivated: wurzel.speichern()
    }
    Shortcut {
        sequence: "Escape"
        onActivated: {
            pw.text = "";
            wurzel.abbrechen();
        }
    }
}
