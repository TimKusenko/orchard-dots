import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// „Cloud verbinden“: iCloud Drive, Google Drive oder OneDrive über rclone. Danach liegt der Speicher als
// Ordner unter ~/Cloud (Nutzerdienst orchard-wolke@…). Jeder Schritt und jeder Fehler steht sichtbar da.
// iCloud-Passwort und 2FA-Code gehen nur über stdin an orchard-verbinden.
Blatt {
    id: wurzel

    property string schritt: "wahl" // wahl | icloud | warten | code | browser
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
        senden.rufe(["orchard-verbinden", "wolke-code", "-"], Pfad.json({ anbieter: "icloud", code: code.text.trim() }));
        code.text = "";
        schritt = "warten";
    }

    Ruf {
        id: anmeldung
        onZeile: o => {
            if (o.schritt === "code") {
                wurzel.schritt = "code";
                code.feld.forceActiveFocus();
            } else if (o.schritt === "browser")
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
            wrapMode: Text.Wrap
            text: Sprache.t("iCloud hat einen sechsstelligen Code an deine Geräte geschickt. Bitte hier eintragen.", "iCloud has sent a six-digit code to your devices. Please enter it here.")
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
    }

    // Warten (iCloud) und Browser (Google, OneDrive)
    Row {
        visible: wurzel.schritt === "warten" || wurzel.schritt === "browser"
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
            text: wurzel.schritt === "warten" ? Sprache.t("Melde an …", "Signing in …") : Sprache.t("Im Browser anmelden und den Zugriff erlauben. Danach geht es hier von selbst weiter.", "Sign in in the browser and allow access. It then continues here by itself.")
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
