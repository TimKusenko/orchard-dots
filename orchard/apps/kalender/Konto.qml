import QtQuick
import qs.dienste
import qs.bausteine

// Konto hinzufügen: Anbieter wählen, Adresse/Benutzer/Passwort (App-Passwort) eintragen. Das Passwort geht nur
// über stdin an orchard-kalender und von dort an orchard-geheim, nie in eine Datei im Klartext.
Blatt {
    id: wurzel

    required property var kal
    property string anbieter: "nextcloud"
    property bool arbeitet: false
    property string fehler: ""
    readonly property var vorlagen: ({
            nextcloud: { url: "https://", hde: "Adresse deiner Nextcloud, z. B. https://cloud.beispiel.de – Orchard findet die Kalender selbst. Am besten ein App-Passwort (Einstellungen → Sicherheit).", hen: "Address of your Nextcloud, e.g. https://cloud.example.com – Orchard finds the calendars itself. Best use an app password (Settings → Security).", art: "caldav" },
            icloud: { url: "https://caldav.icloud.com/", hde: "Benutzer: die E-Mail-Adresse deines iCloud-Kontos. Passwort: ein app-spezifisches Passwort, das du in den Kontoeinstellungen unter „Anmelden und Sicherheit“ erstellst.", hen: "User: the email address of your iCloud account. Password: an app-specific password you create in the account settings under “Sign-In and Security”.", art: "caldav" },
            google: { url: "https://", hde: "Google erlaubt CalDAV nur mit eigener App-Anmeldung (OAuth). Einfacher Weg: In Google Kalender → Einstellungen → dein Kalender → „Privatadresse im iCal-Format“ kopieren und hier einfügen. Der Kalender ist dann zum Lesen da und wird regelmäßig aktualisiert.", hen: "Google only allows CalDAV with its own app sign-in (OAuth). Simple way: in Google Calendar → Settings → your calendar → copy the “Secret address in iCal format” and paste it here. The calendar is then read-only and refreshed regularly.", art: "abo" },
            caldav: { url: "https://", hde: "Adresse des CalDAV-Servers (z. B. mailbox.org, Posteo, Radicale, Baïkal). Orchard sucht die Kalender unter dieser Adresse.", hen: "Address of the CalDAV server (e.g. mailbox.org, Posteo, Radicale, Baïkal). Orchard looks for the calendars at this address.", art: "caldav" },
            abo: { url: "https://", hde: "Adresse einer .ics-Datei im Netz (webcal:// geht auch), z. B. Feiertage, Schulferien, Spielpläne. Nur zum Lesen.", hen: "Address of an .ics file on the web (webcal:// works too), e.g. holidays, school breaks, fixtures. Read-only.", art: "abo" }
        })
    readonly property var v: vorlagen[anbieter]

    titel: Sprache.t("Konto hinzufügen", "Add account")
    breite: 500
    function zeige() {
        anbieter = "nextcloud";
        url.text = v.url;
        name.text = "";
        benutzer.text = "";
        passwort.text = "";
        fehler = "";
        arbeitet = false;
        auf();
    }
    function fertig(o) {
        arbeitet = false;
        if (o.ok) {
            zu();
            kal.melde(Sprache.t(o.kalender + " Kalender hinzugefügt, " + o.geholt + " Einträge geholt", o.kalender + " calendars added, " + o.geholt + " items fetched"));
        } else
            fehler = Sprache.deutsch ? o.fehler : o.error;
    }

    Flow {
        width: parent.width
        spacing: 6
        Repeater {
            model: [["nextcloud", "Nextcloud"], ["icloud", "iCloud"], ["google", "Google"], ["caldav", Sprache.t("Anderer CalDAV-Server", "Other CalDAV server")], ["abo", Sprache.t("Kalender-Abo (.ics)", "Calendar subscription (.ics)")]]
            Knopf {
                required property var modelData
                text: modelData[1]
                aktiv: wurzel.anbieter === modelData[0]
                onGedrueckt: {
                    wurzel.anbieter = modelData[0];
                    url.text = wurzel.v.url;
                    wurzel.fehler = "";
                }
            }
        }
    }
    Schrift {
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        lineHeight: 1.2
        text: Sprache.t(wurzel.v.hde, wurzel.v.hen)
    }
    Feld {
        id: name
        width: parent.width
        hinweis: Sprache.t("Name (frei wählbar)", "Name (your choice)")
    }
    Feld {
        id: url
        width: parent.width
        hinweis: wurzel.v.art === "abo" ? Sprache.t("Adresse der .ics-Datei", "Address of the .ics file") : Sprache.t("Server-Adresse", "Server address")
    }
    Feld {
        id: benutzer
        visible: wurzel.v.art === "caldav"
        width: parent.width
        hinweis: Sprache.t("Benutzername oder E-Mail", "User name or email")
    }
    Item {
        visible: wurzel.v.art === "caldav"
        width: parent.width
        height: 34
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Optik.erhoben
            border.width: passwort.activeFocus ? 2 : 1
            border.color: passwort.activeFocus ? Optik.akzent : Optik.linie
        }
        TextInput {
            id: passwort
            x: 12
            width: parent.width - 24
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            color: Optik.text
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            Schrift {
                anchors.fill: parent
                visible: passwort.text === ""
                text: Sprache.t("App-Passwort", "App password")
                leise: true
            }
        }
    }
    Schrift {
        visible: wurzel.fehler !== ""
        width: parent.width
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: wurzel.fehler
    }
    knoepfe: [
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            aktiv: true
            enabled: !wurzel.arbeitet && url.text.length > 10
            text: wurzel.arbeitet ? Sprache.t("Verbinde …", "Connecting …") : Sprache.t("Hinzufügen", "Add")
            onGedrueckt: {
                wurzel.arbeitet = true;
                wurzel.fehler = "";
                wurzel.kal.kontoNeu({ art: wurzel.v.art, name: name.text, url: url.text.trim(), benutzer: wurzel.v.art === "caldav" ? benutzer.text : "", passwort: wurzel.v.art === "caldav" ? passwort.text : "", anbieter: wurzel.anbieter }, wurzel);
                passwort.text = "";
            }
        }
    ]
}
