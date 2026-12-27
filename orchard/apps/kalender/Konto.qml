import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Konto hinzufügen als Assistent: erst den Anbieter wählen, dann Schritt für Schritt (mit Knopf zur richtigen Seite
// beim Anbieter), Felder ausfüllen, verbinden. Passwörter, Clientschlüssel und geheime Adressen gehen nur über stdin an
// orchard-kalender und von dort an orchard-geheim, nie in eine Datei im Klartext.
Blatt {
    id: wurzel

    required property var kal
    property string anbieter: "" // leer = Auswahl
    property string googleWeg: "anmelden" // anmelden | ical
    property bool arbeitet: false
    property bool wartetAufBrowser: false
    property string adresse: "" // Freigabe-Link bei Google, falls der Browser nicht aufgeht
    property string fehler: ""
    readonly property var anbieterListe: [
        { id: "icloud", symbol: "cloud", name: "iCloud", de: "Kalender und Erinnerungen · mit app-spezifischem Passwort", en: "Calendars and reminders · with an app-specific password" },
        { id: "google", symbol: "event", name: "Google Kalender", de: "Mit Google anmelden (lesen und schreiben) oder geheime iCal-Adresse (nur lesen)", en: "Sign in with Google (read and write) or secret iCal address (read-only)" },
        { id: "nextcloud", symbol: "dns", name: "Nextcloud", de: "Eigene Cloud · App-Passwort", en: "Your own cloud · app password" },
        { id: "caldav", symbol: "public", name: Sprache.t("Anderer CalDAV-Server", "Other CalDAV server"), de: "mailbox.org, Posteo, Radicale, Baïkal …", en: "mailbox.org, Posteo, Radicale, Baïkal …" },
        { id: "abo", symbol: "rss_feed", name: Sprache.t("Kalender-Abo (.ics)", "Calendar subscription (.ics)"), de: "Feiertage, Schulferien, Spielpläne · nur lesen", en: "Holidays, school breaks, fixtures · read-only" }
    ]
    readonly property var eintrag: anbieterListe.find(x => x.id === anbieter) ?? null
    readonly property string art: anbieter === "abo" || (anbieter === "google" && googleWeg === "ical") ? "abo" : "caldav"
    readonly property bool mitAnmeldung: anbieter === "nextcloud" || anbieter === "caldav"

    // Eingefügtes säubern wie der Helfer (Leerraum, unsichtbare Zeichen, Anführungszeichen).
    function sauber(t) {
        return String(t ?? "").replace(/[\s\u200b-\u200f\u2060\ufeff"'“”„‚‘’`]/g, "");
    }
    readonly property bool icloudPasswortGut: /^[a-z]{4}-?[a-z]{4}-?[a-z]{4}-?[a-z]{4}$/.test(sauber(passwort.text).toLowerCase())
    readonly property bool googleIdGut: /[0-9]+-[a-z0-9]+\.apps\.googleusercontent\.com/.test(sauber(clientId.text).toLowerCase())
    readonly property bool geht: {
        if (anbieter === "icloud")
            return sauber(benutzer.text).indexOf("@") > 0 && icloudPasswortGut;
        if (anbieter === "google" && googleWeg === "anmelden")
            return googleIdGut && sauber(geheimnis.text).length >= 8;
        return url.text.trim().length > 10;
    }

    titel: eintrag ? eintrag.name : Sprache.t("Konto hinzufügen", "Add account")
    breite: 540
    function zeige() {
        anbieter = "";
        googleWeg = "anmelden";
        leeren();
        auf();
    }
    function leeren() {
        url.text = "";
        name.text = "";
        benutzer.text = "";
        passwort.text = "";
        clientId.text = "";
        geheimnis.text = "";
        fehler = "";
        arbeitet = false;
        wartetAufBrowser = false;
        adresse = "";
    }
    function waehle(id) {
        leeren();
        anbieter = id;
        url.text = id === "nextcloud" || id === "caldav" || id === "abo" ? "https://" : "";
    }
    function verbinde() {
        fehler = "";
        arbeitet = true;
        if (anbieter === "google" && googleWeg === "anmelden") {
            wartetAufBrowser = true;
            kal.googleVerbinden({ clientId: sauber(clientId.text), clientSecret: sauber(geheimnis.text) }, wurzel);
            geheimnis.text = "";
            return;
        }
        const a = { art: art, anbieter: anbieter === "google" ? "google-ical" : anbieter, name: name.text.trim(), url: url.text.trim() };
        if (anbieter === "icloud" || mitAnmeldung) {
            a.benutzer = benutzer.text.trim();
            a.passwort = passwort.text;
        }
        kal.kontoNeu(a, wurzel);
        passwort.text = "";
    }
    function abbrechen() {
        zu();
    }
    // Zu (Abbrechen, Esc, Klick daneben), während Google noch auf den Browser wartet: Warten beenden.
    onGeschlossen: {
        if (wartetAufBrowser)
            kal.kontoAbbrechen();
        arbeitet = false;
        wartetAufBrowser = false;
    }
    function fertig(o) {
        if (!offen)
            return;
        arbeitet = false;
        wartetAufBrowser = false;
        adresse = "";
        if (o.ok) {
            zu();
            kal.melde(Sprache.t(o.kalender + " Kalender hinzugefügt, " + o.geholt + " Einträge geholt", o.kalender + " calendars added, " + o.geholt + " items fetched"));
        } else
            fehler = Sprache.deutsch ? o.fehler : o.error;
    }

    // Nummerierte Schritte, wie eine kurze Anleitung
    component Schritte: Column {
        id: sch
        property var liste: []
        width: parent.width
        spacing: 8
        Repeater {
            model: sch.liste
            Item {
                id: z
                required property var modelData
                required property int index
                width: sch.width
                height: Math.max(22, zt.implicitHeight)
                Rectangle {
                    width: 22
                    height: 22
                    radius: 11
                    color: Qt.alpha(Optik.akzent, 0.16)
                    Schrift {
                        anchors.centerIn: parent
                        text: z.index + 1
                        groesse: Optik.klein
                        font.weight: Font.Bold
                        color: Optik.akzent
                    }
                }
                Schrift {
                    id: zt
                    x: 32
                    y: 2
                    width: parent.width - 32
                    wrapMode: Text.Wrap
                    lineHeight: 1.15
                    text: Sprache.t(z.modelData[0], z.modelData[1])
                }
            }
        }
    }
    // Passwortfeld (Punkte statt Zeichen)
    component Verdeckt: Item {
        id: vd
        property alias text: ein.text
        property string hinweis: ""
        width: parent.width
        height: 34
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Optik.erhoben
            border.width: ein.activeFocus ? 2 : 1
            border.color: ein.activeFocus ? Optik.akzent : Optik.linie
        }
        TextInput {
            id: ein
            x: 12
            width: parent.width - 24
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            echoMode: TextInput.Password
            color: Optik.text
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            activeFocusOnTab: true
            Schrift {
                anchors.fill: parent
                visible: ein.text === ""
                text: vd.hinweis
                leise: true
            }
        }
    }

    // ── 1. Anbieter wählen ──
    Schrift {
        visible: wurzel.anbieter === ""
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Wo liegen deine Kalender? Orchard gleicht Termine und Erinnerungen danach in beide Richtungen ab.", "Where are your calendars? Orchard then syncs events and reminders both ways.")
    }
    Column {
        visible: wurzel.anbieter === ""
        width: parent.width
        spacing: 6
        Repeater {
            model: wurzel.anbieterListe
            Rectangle {
                id: zeile
                required property var modelData
                width: parent.width
                height: 58
                radius: 12
                color: zm.containsMouse ? Qt.alpha(Optik.akzent, 0.1) : Optik.erhoben
                border.width: 1
                border.color: Optik.linie
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Keys.onReturnPressed: wurzel.waehle(modelData.id)
                Keys.onSpacePressed: wurzel.waehle(modelData.id)
                Rectangle {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 10
                    color: Qt.alpha(Optik.akzent, 0.14)
                    Symbol {
                        anchors.centerIn: parent
                        name: zeile.modelData.symbol
                        groesse: 20
                        color: Optik.akzent
                    }
                }
                Column {
                    x: 58
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 58 - 36
                    spacing: 2
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.name
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Schrift {
                        width: parent.width
                        text: Sprache.t(zeile.modelData.de, zeile.modelData.en)
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideRight
                    }
                }
                Symbol {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: "chevron_right"
                    color: Optik.leise
                }
                MouseArea {
                    id: zm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.waehle(zeile.modelData.id)
                }
            }
        }
    }

    // ── 2. Anleitung je Anbieter ──
    Row {
        visible: wurzel.anbieter === "google"
        spacing: 6
        Knopf {
            text: Sprache.t("Mit Google anmelden", "Sign in with Google")
            aktiv: wurzel.googleWeg === "anmelden"
            enabled: !wurzel.arbeitet
            onGedrueckt: {
                wurzel.googleWeg = "anmelden";
                wurzel.fehler = "";
            }
        }
        Knopf {
            text: Sprache.t("Nur lesen (iCal-Adresse)", "Read-only (iCal address)")
            aktiv: wurzel.googleWeg === "ical"
            enabled: !wurzel.arbeitet
            onGedrueckt: {
                wurzel.googleWeg = "ical";
                wurzel.fehler = "";
                url.text = "";
            }
        }
    }
    Schritte {
        visible: wurzel.anbieter === "icloud"
        liste: [["Öffne deine Kontoseite beim Anbieter und melde dich an.", "Open your account page at the provider and sign in."],
            ["Unter „Anmelden und Sicherheit“ → „App-spezifische Passwörter“ ein neues erstellen, Name z. B. „Orchard“.", "Under “Sign-In and Security” → “App-Specific Passwords” create a new one, name e.g. “Orchard”."],
            ["Hier die E-Mail-Adresse des Kontos und das neue Passwort (abcd-efgh-ijkl-mnop) eintragen.", "Enter the account's email address and the new password (abcd-efgh-ijkl-mnop) here."]]
    }
    Schritte {
        visible: wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden"
        liste: [["Google Cloud Console öffnen, ein Projekt anlegen (z. B. „Orchard“).", "Open the Google Cloud Console and create a project (e.g. “Orchard”)."],
            ["Unter „APIs und Dienste“ die „Google Calendar API“ und die „CalDAV API“ aktivieren.", "Under “APIs & Services” enable the “Google Calendar API” and the “CalDAV API”."],
            ["„OAuth-Zustimmungsbildschirm“: Zielgruppe „Extern“, dich als Testnutzer eintragen, dann „App veröffentlichen“ – sonst meldet Google dich nach 7 Tagen ab.", "“OAuth consent screen”: audience “External”, add yourself as test user, then “Publish app” – otherwise Google signs you out after 7 days."],
            ["„Clients“ → „Client erstellen“ → Typ „Desktop-App“. Client-ID und Clientschlüssel hier einfügen.", "“Clients” → “Create client” → type “Desktop app”. Paste client ID and client secret here."],
            ["„Mit Google anmelden“ drücken und im Browser freigeben. Google warnt evtl. „App nicht überprüft“ – das ist deine eigene App: „Weiter“.", "Press “Sign in with Google” and allow access in the browser. Google may warn “app not verified” – it is your own app: “Continue”."]]
    }
    Schritte {
        visible: wurzel.anbieter === "google" && wurzel.googleWeg === "ical"
        liste: [["Google Kalender im Browser öffnen → Zahnrad → „Einstellungen“.", "Open Google Calendar in the browser → gear → “Settings”."],
            ["Links unter „Meine Kalender“ den Kalender wählen → „Kalender integrieren“.", "On the left under “My calendars” pick the calendar → “Integrate calendar”."],
            ["„Privatadresse im iCal-Format“ kopieren und hier einfügen. Die Adresse ist wie ein Schlüssel: Orchard legt sie nur verschlüsselt ab.", "Copy the “Secret address in iCal format” and paste it here. The address is like a key: Orchard only stores it encrypted."]]
    }
    Schrift {
        visible: wurzel.anbieter !== "" && wurzel.anbieter !== "icloud" && wurzel.anbieter !== "google"
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        lineHeight: 1.2
        text: wurzel.anbieter === "nextcloud" ? Sprache.t("Adresse deiner Nextcloud, z. B. https://cloud.beispiel.de – Orchard findet die Kalender selbst. Am besten ein App-Passwort (Einstellungen → Sicherheit).", "Address of your Nextcloud, e.g. https://cloud.example.com – Orchard finds the calendars itself. Best use an app password (Settings → Security).") : wurzel.anbieter === "caldav" ? Sprache.t("Adresse des CalDAV-Servers. Orchard sucht die Kalender unter dieser Adresse.", "Address of the CalDAV server. Orchard looks for the calendars at this address.") : Sprache.t("Adresse einer .ics-Datei im Netz (webcal:// geht auch). Nur zum Lesen, wird regelmäßig aktualisiert.", "Address of an .ics file on the web (webcal:// works too). Read-only, refreshed regularly.")
    }
    Knopf {
        visible: wurzel.anbieter === "icloud" || (wurzel.anbieter === "google" && !wurzel.wartetAufBrowser)
        symbol: "open_in_new"
        flach: true
        text: wurzel.anbieter === "icloud" ? Sprache.t("Kontoseite öffnen", "Open account page") : wurzel.googleWeg === "anmelden" ? Sprache.t("Google Cloud Console öffnen", "Open Google Cloud Console") : Sprache.t("Google Kalender öffnen", "Open Google Calendar")
        onGedrueckt: seite.rufe(["orchard-kalender", "seite", "-"], JSON.stringify({ anbieter: wurzel.anbieter === "google" && wurzel.googleWeg === "ical" ? "google-ical" : wurzel.anbieter }))
    }
    Ruf {
        id: seite
    }

    // ── 3. Felder ──
    Feld {
        id: name
        visible: wurzel.anbieter !== "" && wurzel.anbieter !== "icloud" && !(wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden")
        width: parent.width
        hinweis: Sprache.t("Name (frei wählbar)", "Name (your choice)")
    }
    Feld {
        id: url
        visible: wurzel.anbieter !== "" && wurzel.anbieter !== "icloud" && !(wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden")
        width: parent.width
        hinweis: wurzel.art === "abo" ? Sprache.t("Adresse der .ics-Datei", "Address of the .ics file") : Sprache.t("Server-Adresse", "Server address")
    }
    Feld {
        id: benutzer
        visible: wurzel.anbieter === "icloud" || wurzel.mitAnmeldung
        width: parent.width
        hinweis: wurzel.anbieter === "icloud" ? Sprache.t("E-Mail-Adresse des Kontos", "Email address of the account") : Sprache.t("Benutzername oder E-Mail", "User name or email")
    }
    Verdeckt {
        id: passwort
        visible: wurzel.anbieter === "icloud" || wurzel.mitAnmeldung
        hinweis: wurzel.anbieter === "icloud" ? Sprache.t("App-spezifisches Passwort", "App-specific password") : Sprache.t("App-Passwort", "App password")
    }
    Schrift {
        visible: wurzel.anbieter === "icloud" && passwort.text !== "" && !wurzel.icloudPasswortGut
        width: parent.width
        wrapMode: Text.Wrap
        groesse: Optik.klein
        color: Optik.warnung
        text: Sprache.t("Vier Gruppen à vier Buchstaben, z. B. abcd-efgh-ijkl-mnop. Dein normales Passwort geht hier nicht.", "Four groups of four letters, e.g. abcd-efgh-ijkl-mnop. Your normal password does not work here.")
    }
    Feld {
        id: clientId
        visible: wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden"
        width: parent.width
        hinweis: Sprache.t("Client-ID (…apps.googleusercontent.com)", "Client ID (…apps.googleusercontent.com)")
        falsch: clientId.text !== "" && !wurzel.googleIdGut
    }
    Verdeckt {
        id: geheimnis
        visible: wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden"
        hinweis: Sprache.t("Clientschlüssel (GOCSPX-…)", "Client secret (GOCSPX-…)")
    }
    Schrift {
        visible: wurzel.anbieter === "icloud"
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        groesse: Optik.klein
        text: Sprache.t("Erinnerungen kommen mit, soweit iCloud sie über CalDAV anbietet (ältere Listen). Neuere Listen zeigt iCloud nur in den eigenen Apps.", "Reminders come along as far as iCloud offers them over CalDAV (older lists). Newer lists are only shown in iCloud's own apps.")
    }

    // Warten auf die Freigabe im Browser (Google)
    Column {
        visible: wurzel.wartetAufBrowser
        width: parent.width
        spacing: 8
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            font.weight: Font.DemiBold
            text: Sprache.t("Warte auf die Freigabe im Browser …", "Waiting for approval in the browser …")
        }
        Schrift {
            visible: wurzel.adresse !== ""
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            text: Sprache.t("Kein Browser aufgegangen? Öffne den Link selbst und gib den Zugriff dort frei:", "No browser opened? Open the link yourself and allow access there:")
        }
        Row {
            visible: wurzel.adresse !== ""
            spacing: 8
            Knopf {
                symbol: "open_in_new"
                text: Sprache.t("Link öffnen", "Open link")
                onGedrueckt: Qt.openUrlExternally(wurzel.adresse)
            }
            Knopf {
                flach: true
                symbol: "content_copy"
                text: Sprache.t("Link kopieren", "Copy link")
                onGedrueckt: Quickshell.clipboardText = wurzel.adresse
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
            visible: wurzel.anbieter !== "" && !wurzel.arbeitet
            text: Sprache.t("Zurück", "Back")
            onGedrueckt: wurzel.zeige()
        },
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.abbrechen()
        },
        Knopf {
            visible: wurzel.anbieter !== ""
            aktiv: true
            enabled: !wurzel.arbeitet && wurzel.geht
            text: wurzel.arbeitet ? (wurzel.wartetAufBrowser ? Sprache.t("Warte …", "Waiting …") : Sprache.t("Verbinde …", "Connecting …")) : wurzel.anbieter === "google" && wurzel.googleWeg === "anmelden" ? Sprache.t("Mit Google anmelden", "Sign in with Google") : wurzel.anbieter === "icloud" ? Sprache.t("Verbinden", "Connect") : Sprache.t("Hinzufügen", "Add")
            onGedrueckt: wurzel.verbinde()
        }
    ]
}
