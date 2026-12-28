import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// „Cloud verbinden“: iCloud Drive, Google Drive oder OneDrive über rclone. Danach liegt der Speicher als
// Ordner unter ~/Cloud (Nutzerdienst orchard-wolke@…). Jeder Schritt und jeder Fehler steht sichtbar da.
// iCloud-Passwort und 2FA-Code gehen nur über stdin an orchard-verbinden. Der Code-Schritt hat ein sichtbares
// Zeitlimit, „Neuen Code senden“, „Code per SMS“ und – bei mehreren Nummern – die Wahl der Telefonnummer.
Blatt {
    id: wurzel

    property string schritt: "wahl" // wahl | icloud | warten | pruefe | code | telefon | browser
    property string codeArt: "geraete" // geraete | sms
    property string codeZiel: ""
    property bool codeFalsch: false
    property var nummern: []
    property real fristEnde: 0 // Zeitpunkt (ms), bis zu dem die Anmeldung auf den Code wartet
    property int restSek: 0
    property bool langsam: false // „Melde an …“ dauert ungewöhnlich lange
    property string anbieter: ""
    property string link: ""
    property string meldung: ""
    readonly property var namen: ({ icloud: "iCloud Drive", google: "Google Drive", onedrive: "OneDrive" })
    signal verbunden(string pfad)

    titel: schritt === "wahl" ? Sprache.t("Cloud verbinden", "Connect cloud") : namen[anbieter] ?? ""
    breite: 500
    onGeschlossen: {
        anmeldung.abbrechen();
        passwort.text = "";
    }

    function oeffne() {
        schritt = "wahl";
        anbieter = "";
        link = "";
        meldung = "";
        appleid.text = "";
        passwort.text = "";
        code.text = "";
        nummern = [];
        auf();
    }
    function waehle(a) {
        anbieter = a;
        meldung = "";
        if (a === "icloud") {
            schritt = "icloud";
            appleid.feld.forceActiveFocus();
        } else
            starte({ anbieter: a });
    }
    function starte(auftrag) {
        meldung = "";
        link = "";
        schritt = anbieter === "icloud" ? "warten" : "browser";
        anmeldung.rufe(["orchard-verbinden", "wolke-verbinde", "-"], Pfad.json(auftrag));
    }
    function anmelden() {
        if (appleid.text.trim() === "" || passwort.text === "")
            return;
        starte({ anbieter: "icloud", appleid: appleid.text.trim(), passwort: passwort.text });
        passwort.text = "";
    }
    function schicke() {
        if (!/^[0-9]{6}$/.test(code.text.trim()))
            return;
        antworte(code.text.trim());
    }
    // An die wartende Anmeldung: sechs Ziffern, „sms“, „neu“ (neuer Code an die Geräte) oder eine Telefonnummer-Wahl.
    function antworte(wert) {
        meldung = "";
        senden.rufe(["orchard-verbinden", "wolke-code", "-"], Pfad.json({ anbieter: "icloud", code: wert }));
        code.text = "";
        schritt = /^[0-9]{6}$/.test(wert) ? "pruefe" : "warten";
    }
    function rechneRest() {
        restSek = Math.max(0, Math.round((fristEnde - Date.now()) / 1000));
    }

    onSchrittChanged: langsam = false
    Timer {
        // Nur während „Melde an …“ sichtbar ist: einmaliger Hinweis, wenn es auffällig lange dauert.
        running: wurzel.visible && (wurzel.schritt === "warten" || wurzel.schritt === "pruefe" || wurzel.schritt === "einbinden")
        interval: 30000
        onTriggered: wurzel.langsam = true
    }
    Timer {
        // Rest-Zeit für den Code; läuft nur, solange das Code-Feld offen ist.
        running: wurzel.visible && (wurzel.schritt === "code" || wurzel.schritt === "telefon")
        interval: 1000
        repeat: true
        triggeredOnStart: true
        onTriggered: wurzel.rechneRest()
    }

    Ruf {
        id: anmeldung
        onZeile: o => {
            if (o.schritt === "code") {
                wurzel.codeArt = o.art ?? "geraete";
                wurzel.codeZiel = o.ziel ?? "";
                wurzel.codeFalsch = o.falsch === true;
                wurzel.fristEnde = Date.now() + (o.frist ?? 300) * 1000;
                wurzel.rechneRest();
                wurzel.schritt = "code";
                code.feld.forceActiveFocus();
            } else if (o.schritt === "telefon") {
                wurzel.nummern = o.nummern ?? [];
                wurzel.fristEnde = Date.now() + (o.frist ?? 300) * 1000;
                wurzel.schritt = "telefon";
            } else if (o.schritt === "warten" || o.schritt === "pruefe" || o.schritt === "einbinden")
                wurzel.schritt = o.schritt;
            else if (o.schritt === "browser")
                wurzel.link = o.link;
            else if (o.ergebnis?.pfad) {
                wurzel.zu();
                wurzel.verbunden(o.ergebnis.pfad);
            }
        }
        onFertig: (c, m) => {
            if (c === 0 || !wurzel.visible)
                return;
            wurzel.meldung = m !== "" ? m : Sprache.t("Die Anmeldung hat nicht geklappt.", "Signing in did not work.");
            wurzel.schritt = wurzel.anbieter === "icloud" ? "icloud" : "wahl";
        }
    }
    Ruf {
        id: senden
        onFertig: (c, m) => {
            if (c !== 0) {
                wurzel.meldung = m;
                wurzel.schritt = "code";
            }
        }
    }

    // Schritt 1: Anbieter wählen
    Column {
        visible: wurzel.schritt === "wahl"
        width: parent.width
        spacing: 8
        Schrift {
            width: parent.width
            leise: true
            wrapMode: Text.Wrap
            text: Sprache.t("Der Speicher erscheint danach links unter „Cloud“ und als Ordner in ~/\u2060Cloud. Dateien werden erst beim Öffnen geladen.", "The storage then appears on the left under “Cloud” and as a folder in ~/\u2060Cloud. Files are only downloaded when opened.")
        }
        Repeater {
            model: [["icloud", "cloud", Sprache.t("iCloud-Konto mit Passwort und Bestätigungscode", "iCloud account with password and verification code")], ["google", "add_to_drive", Sprache.t("Anmeldung im Browser", "Sign in in the browser")], ["onedrive", "cloud_circle", Sprache.t("Anmeldung im Browser", "Sign in in the browser")]]
            LeistenZeile {
                required property var modelData
                width: parent.width
                height: 44
                symbol: modelData[1]
                text: wurzel.namen[modelData[0]]
                zusatz: modelData[2]
                onGewaehlt: wurzel.waehle(modelData[0])
            }
        }
    }

    // iCloud: iCloud-Konto und Passwort
    Column {
        visible: wurzel.schritt === "icloud"
        width: parent.width
        spacing: 10
        Schrift {
            width: parent.width
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
            text: Sprache.t("Das normale Passwort des iCloud-Kontos, kein App-Passwort. Auf dem iPhone muss in den Einstellungen unter iCloud „Auf iCloud-Daten im Web zugreifen“ an sein. Danach kommt ein Code auf deine Geräte.", "Your normal iCloud account password, not an app password. On the iPhone, in Settings under iCloud, “Access iCloud Data on the Web” must be on. A code is then sent to your devices.")
        }
        Suchfeld {
            id: appleid
            width: parent.width
            symbol: "alternate_email"
            hinweis: Sprache.t("iCloud-Konto (E-Mail)", "iCloud account (email)")
            onAngenommen: passwort.feld.forceActiveFocus()
        }
        Suchfeld {
            id: passwort
            width: parent.width
            symbol: "key"
            geheim: true
            hinweis: Sprache.t("Passwort", "Password")
            onAngenommen: wurzel.anmelden()
        }
    }

    // iCloud: Bestätigungscode
    Column {
        visible: wurzel.schritt === "code"
        width: parent.width
        spacing: 10
        Schrift {
            width: parent.width
            visible: wurzel.codeFalsch
            color: Optik.warnung
            wrapMode: Text.Wrap
            text: Sprache.t("Der Code wurde nicht angenommen. Ein neuer Code ist unterwegs.", "The code was not accepted. A new code is on its way.")
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            text: wurzel.codeArt === "sms" ? Sprache.t("Ein sechsstelliger Code wurde per SMS geschickt", "A six-digit code was sent by text message") + (wurzel.codeZiel !== "" ? Sprache.t(" an ", " to ") + wurzel.codeZiel : "") + Sprache.t(". Bitte hier eintragen.", ". Please enter it here.") : Sprache.t("iCloud hat einen sechsstelligen Code an deine Geräte geschickt (iPhone, iPad, Mac: „Erlauben“ tippen). Bitte hier eintragen.", "iCloud has sent a six-digit code to your devices (iPhone, iPad, Mac: tap “Allow”). Please enter it here.")
        }
        Suchfeld {
            id: code
            width: parent.width
            symbol: "pin"
            hinweis: Sprache.t("Code", "Code")
            feld.inputMethodHints: Qt.ImhDigitsOnly
            feld.maximumLength: 6
            onAngenommen: wurzel.schicke()
        }
        Row {
            spacing: 8
            Knopf {
                flach: true
                symbol: "refresh"
                text: Sprache.t("Neuen Code senden", "Send new code")
                onGedrueckt: wurzel.antworte("neu")
            }
            Knopf {
                flach: true
                visible: wurzel.codeArt !== "sms"
                symbol: "sms"
                text: Sprache.t("Code per SMS", "Code by text message")
                onGedrueckt: wurzel.antworte("sms")
            }
        }
        Schrift {
            width: parent.width
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Wartet noch ", "Waiting for ") + Math.floor(wurzel.restSek / 60) + ":" + String(wurzel.restSek % 60).padStart(2, "0") + Sprache.t(" Min. auf den Code.", " min for the code.")
        }
    }

    // iCloud: mehrere Telefonnummern – wohin soll die SMS?
    Column {
        visible: wurzel.schritt === "telefon"
        width: parent.width
        spacing: 8
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            text: Sprache.t("An welche Nummer soll der Code gehen?", "Which number should the code go to?")
        }
        Repeater {
            model: wurzel.nummern
            LeistenZeile {
                required property var modelData
                width: parent.width
                height: 40
                symbol: modelData.wert.endsWith("_voice") ? "call" : "sms"
                text: modelData.name
                zusatz: modelData.wert.endsWith("_voice") ? Sprache.t("Anruf", "Call") : Sprache.t("SMS", "Text message")
                onGewaehlt: wurzel.antworte(modelData.wert)
            }
        }
    }

    // Warten (iCloud) und Browser (Google, OneDrive)
    Row {
        visible: wurzel.schritt === "warten" || wurzel.schritt === "pruefe" || wurzel.schritt === "einbinden" || wurzel.schritt === "browser"
        width: parent.width
        spacing: 12
        Symbol {
            id: kreisel
            anchors.verticalCenter: parent.verticalCenter
            name: "progress_activity"
            groesse: 26
            color: Optik.akzent
            RotationAnimation on rotation {
                running: kreisel.visible && wurzel.visible && Bewegung.an
                from: 0
                to: 360
                duration: 1100
                loops: Animation.Infinite
            }
        }
        Schrift {
            width: parent.width - 40
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.Wrap
            text: wurzel.schritt === "einbinden" ? Sprache.t("Angemeldet. Binde den Speicher ein …", "Signed in. Mounting the storage …") : wurzel.schritt === "pruefe" ? Sprache.t("Prüfe den Code …", "Checking the code …") : wurzel.schritt === "warten" ? Sprache.t("Melde an …", "Signing in …") + (wurzel.langsam ? Sprache.t(" Das dauert länger als üblich. Nach spätestens 90 Sekunden kommt eine Meldung – oder „Abbrechen“.", " This is taking longer than usual. A message appears within 90 seconds at most – or press “Cancel”.") : "") : Sprache.t("Im Browser anmelden und den Zugriff erlauben. Danach geht es hier von selbst weiter.", "Sign in in the browser and allow access. It then continues here by itself.")
        }
    }
    Column {
        visible: wurzel.schritt === "browser" && wurzel.link !== ""
        width: parent.width
        spacing: 6
        Schrift {
            width: parent.width
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
            text: Sprache.t("Kein Browser aufgegangen? Diesen Link öffnen:", "No browser opened? Open this link:")
        }
        Schrift {
            width: parent.width
            groesse: Optik.klein
            color: Optik.akzent
            elide: Text.ElideMiddle
            text: wurzel.link
        }
        Row {
            spacing: 8
            Knopf {
                symbol: "open_in_new"
                text: Sprache.t("Öffnen", "Open")
                onGedrueckt: Quickshell.execDetached(["xdg-open", wurzel.link])
            }
            Knopf {
                symbol: "content_copy"
                text: Sprache.t("Kopieren", "Copy")
                onGedrueckt: Quickshell.execDetached(["wl-copy", "--", wurzel.link])
            }
        }
    }

    Schrift {
        width: parent.width
        visible: wurzel.meldung !== ""
        color: Optik.warnung
        wrapMode: Text.Wrap
        text: wurzel.meldung
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Knopf {
            visible: wurzel.schritt !== "wahl"
            text: Sprache.t("Zurück", "Back")
            onGedrueckt: {
                anmeldung.abbrechen();
                wurzel.schritt = "wahl";
                wurzel.meldung = "";
            }
        }
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        }
        Knopf {
            visible: wurzel.schritt === "icloud" || wurzel.schritt === "code"
            aktiv: true
            text: wurzel.schritt === "code" ? Sprache.t("Bestätigen", "Confirm") : Sprache.t("Anmelden", "Sign in")
            enabled: wurzel.schritt === "code" ? /^[0-9]{6}$/.test(code.text.trim()) : appleid.text.trim() !== "" && passwort.text !== ""
            onGedrueckt: wurzel.schritt === "code" ? wurzel.schicke() : wurzel.anmelden()
        }
    }
}
