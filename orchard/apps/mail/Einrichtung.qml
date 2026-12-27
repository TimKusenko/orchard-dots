import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Konto hinzufügen oder Angaben ändern: erst den Anbieter wählen, dann Name, Adresse und (App-)Passwort.
// Anmeldung über OAuth bräuchte eine eigene, beim Anbieter eingetragene Programmkennung – darum App-Passwörter,
// mit den Schritten des Anbieters. Das Passwort geht nur über stdin an den Helfer und von dort in orchard-geheim.
Rectangle {
    id: wurzel

    property var mail
    property var konto: null // gesetzt: Angaben ändern
    property var vorlagen: []
    property var v: null // gewählte Vorlage
    property string schritt: "" // imap | smtp | ordner während der Prüfung
    property string fehler: ""
    property bool profi: false
    readonly property bool aendern: konto !== null
    readonly property bool prueft: schritt !== ""

    color: Rahmen.inhalt
    z: 50
    focus: visible

    function start() {
        fehler = "";
        schritt = "";
        if (vorlagen.length === 0)
            mail.dienst.frage("vorlagen", {}, o => {
                if (o.vorlagen) {
                    wurzel.vorlagen = o.vorlagen;
                    wurzel.start();
                }
            });
        if (aendern) {
            v = vorlagen.find(x => x.id === konto.vorlage) ?? vorlagen[vorlagen.length - 1] ?? null;
            fuelle(konto);
        } else {
            v = null;
            name.text = "";
            adresse.text = "";
            pw.text = "";
        }
    }
    function fuelle(k) {
        name.text = k.absender ?? "";
        adresse.text = k.adresse ?? "";
        bezeichnung.text = k.name ?? "";
        nutzer.text = k.nutzer ?? "";
        pw.text = "";
        imapHost.text = k.imap.host;
        imapPort.text = String(k.imap.port);
        imapSich = k.imap.sicherheit;
        smtpHost.text = k.smtp.host;
        smtpPort.text = String(k.smtp.port);
        smtpSich = k.smtp.sicherheit;
        profi = v && v.id === "andere";
    }
    function waehle(x) {
        v = x;
        fehler = "";
        fuelle({ absender: name.text, adresse: adresse.text, name: "", nutzer: "", imap: x.imap, smtp: x.smtp });
        profi = x.id === "andere";
        name.feld.forceActiveFocus();
    }
    property string imapSich: "ssl"
    property string smtpSich: "starttls"

    function los() {
        fehler = "";
        if (!aendern && pw.text === "") {
            fehler = Sprache.t("Bitte das (App-)Passwort eintragen.", "Please enter the (app) password.");
            return;
        }
        const d = { absender: name.text.trim(), adresse: adresse.text.trim(), name: bezeichnung.text.trim() || (v && v.id !== "andere" ? v.name : ""), nutzer: nutzer.text.trim(), vorlage: v ? v.id : "andere" };
        // Serverangaben nur mitschicken, wenn sie jemand geändert haben kann (sonst nimmt der Helfer die Vorlage).
        if (profi || aendern) {
            d.imap = { host: imapHost.text.trim(), port: parseInt(imapPort.text) || 0, sicherheit: imapSich };
            d.smtp = { host: smtpHost.text.trim(), port: parseInt(smtpPort.text) || 0, sicherheit: smtpSich };
        }
        if (pw.text !== "")
            d.passwort = pw.text;
        if (aendern)
            d.id = konto.id;
        schritt = "imap";
        let fertig = null;
        mail.dienst.frage(aendern ? "konto_aendern" : "konto_neu", d, o => {
            if (o.schritt)
                wurzel.schritt = o.schritt;
            if (o.konto)
                fertig = o.konto;
        }, f => {
            wurzel.schritt = "";
            pw.text = "";
            if (f !== "")
                wurzel.fehler = f;
            else
                wurzel.mail.kontoFertig(fertig);
        });
    }
    function zurueck() {
        if (!aendern && v !== null && !prueft) {
            v = null;
            return;
        }
        if (mail.konten.length > 0 && !prueft) {
            mail.einrichten = false;
            mail.bearbeite = null;
        }
    }
    onVisibleChanged: if (visible)
        start()
    onKontoChanged: if (visible)
        start()
    Keys.onEscapePressed: zurueck()

    MouseArea {
        anchors.fill: parent
    } // nichts dahinter anklickbar

    Knopf {
        x: 16
        y: 12
        visible: (wurzel.v !== null && !wurzel.aendern) || wurzel.mail.konten.length > 0
        flach: true
        symbol: "arrow_back"
        text: wurzel.v !== null && !wurzel.aendern ? Sprache.t("Anbieter", "Providers") : Sprache.t("Zurück", "Back")
        enabled: !wurzel.prueft
        onGedrueckt: wurzel.zurueck()
    }

    Flickable {
        id: rolle
        anchors.fill: parent
        anchors.topMargin: 52
        contentHeight: spalte.height + 60
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: Math.min(500, rolle.width - 48)
            x: (rolle.width - width) / 2
            y: 10
            spacing: 14

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 76
                height: 76
                radius: 38
                color: Qt.alpha(Optik.akzent, 0.14)
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.aendern ? "manage_accounts" : "alternate_email"
                    groesse: 40
                    color: Optik.akzent
                }
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: wurzel.aendern ? Sprache.t("Kontoangaben", "Account details") : wurzel.v === null ? Sprache.t("Mail-Konto hinzufügen", "Add a mail account") : (wurzel.v.id === "andere" ? Sprache.t("Anderes Konto", "Other account") : wurzel.v.name)
                groesse: Optik.gross + 9
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                visible: wurzel.v === null && !wurzel.aendern
                text: Sprache.t("Wähle deinen Anbieter. Die Mails bleiben auf dem Server; hier liegt nur ein Zwischenspeicher.", "Choose your provider. Your mail stays on the server; this computer only keeps a cache.")
                leise: true
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }

            // Schritt 1: Anbieter
            Grid {
                visible: wurzel.v === null && !wurzel.aendern
                width: parent.width
                columns: 2
                spacing: 10
                Repeater {
                    model: wurzel.vorlagen
                    WahlKarte {
                        required property var modelData
                        width: (spalte.width - 10) / 2
                        symbol: ({ gmail: "mail", outlook: "inbox", gmx: "markunread_mailbox", webde: "local_post_office", icloud: "cloud", andere: "dns" })[modelData.id] ?? "mail"
                        titel: modelData.name
                        text: modelData.id === "andere" ? Sprache.t("IMAP und SMTP selbst eintragen", "Enter IMAP and SMTP yourself") : (modelData.domains[0] ?? "")
                        onGedrueckt: wurzel.waehle(modelData)
                    }
                }
            }

            // Schritt 2: Angaben
            Column {
                visible: wurzel.v !== null || wurzel.aendern
                width: parent.width
                spacing: 12

                Karte {
                    width: parent.width
                    visible: wurzel.v !== null && wurzel.v.schritte.length > 0 && !wurzel.aendern
                    height: schritte.height + 28
                    Column {
                        id: schritte
                        x: 16
                        y: 14
                        width: parent.width - 32
                        spacing: 8
                        Schrift {
                            text: Sprache.t("So bekommst du ein App-Passwort", "How to get an app password")
                            font.weight: Font.DemiBold
                        }
                        Repeater {
                            model: wurzel.v ? wurzel.v.schritte : []
                            Row {
                                required property var modelData
                                required property int index
                                width: schritte.width
                                spacing: 10
                                Rectangle {
                                    width: 20
                                    height: 20
                                    radius: 10
                                    color: Optik.akzent
                                    Text {
                                        anchors.centerIn: parent
                                        text: index + 1
                                        color: Optik.aufAkzent
                                        font.pixelSize: Optik.klein
                                        font.weight: Font.Bold
                                    }
                                }
                                Schrift {
                                    width: parent.width - 30
                                    text: modelData
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideNone
                                }
                            }
                        }
                        Knopf {
                            visible: wurzel.v !== null && wurzel.v.link !== ""
                            symbol: "open_in_new"
                            text: Sprache.t("Seite des Anbieters öffnen", "Open provider page")
                            onGedrueckt: Qt.openUrlExternally(wurzel.v.link)
                        }
                    }
                }
                Feld {
                    id: name
                    width: parent.width
                    titel: Sprache.t("Dein Name", "Your name")
                    hinweis: Sprache.t("So sehen andere dich als Absender", "How others see you as sender")
                    KeyNavigation.tab: adresse.feld
                }
                Feld {
                    id: adresse
                    width: parent.width
                    titel: Sprache.t("E-Mail-Adresse", "Email address")
                    hinweis: "name@example.org"
                    enabled: !wurzel.aendern || wurzel.profi
                    KeyNavigation.tab: pw.feld
                }
                Feld {
                    id: pw
                    width: parent.width
                    geheim: true
                    titel: wurzel.v && wurzel.v.id !== "andere" && wurzel.v.id !== "gmx" && wurzel.v.id !== "webde" ? Sprache.t("App-Passwort", "App password") : Sprache.t("Passwort", "Password")
                    hinweis: wurzel.aendern ? Sprache.t("Leer lassen, um es zu behalten", "Leave empty to keep it") : ""
                    onAngenommen: wurzel.los()
                }
                Knopf {
                    flach: true
                    symbol: wurzel.profi ? "expand_less" : "expand_more"
                    text: Sprache.t("Weitere Angaben (Server, Benutzername)", "More details (servers, user name)")
                    onGedrueckt: wurzel.profi = !wurzel.profi
                }
                Column {
                    visible: wurzel.profi
                    width: parent.width
                    spacing: 12
                    Feld {
                        id: bezeichnung
                        width: parent.width
                        titel: Sprache.t("Bezeichnung in der Seitenleiste", "Label in the sidebar")
                        hinweis: Sprache.t("z. B. Privat oder Arbeit", "e.g. Personal or Work")
                    }
                    Feld {
                        id: nutzer
                        width: parent.width
                        titel: Sprache.t("Benutzername", "User name")
                        hinweis: Sprache.t("Leer: die E-Mail-Adresse", "Empty: the email address")
                    }
                    Row {
                        width: parent.width
                        spacing: 10
                        Feld {
                            id: imapHost
                            width: parent.width - 110
                            titel: Sprache.t("Eingang (IMAP)", "Incoming (IMAP)")
                        }
                        Feld {
                            id: imapPort
                            width: 100
                            titel: Sprache.t("Anschluss", "Port")
                            feld.inputMethodHints: Qt.ImhDigitsOnly
                        }
                    }
                    Row {
                        width: parent.width
                        spacing: 10
                        Feld {
                            id: smtpHost
                            width: parent.width - 110
                            titel: Sprache.t("Ausgang (SMTP)", "Outgoing (SMTP)")
                        }
                        Feld {
                            id: smtpPort
                            width: 100
                            titel: Sprache.t("Anschluss", "Port")
                            feld.inputMethodHints: Qt.ImhDigitsOnly
                        }
                    }
                    Row {
                        spacing: 8
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "IMAP:"
                            leise: true
                            width: 52
                        }
                        Repeater {
                            model: [["ssl", "SSL/TLS"], ["starttls", "STARTTLS"]]
                            Knopf {
                                required property var modelData
                                text: modelData[1]
                                aktiv: wurzel.imapSich === modelData[0]
                                onGedrueckt: wurzel.imapSich = modelData[0]
                            }
                        }
                    }
                    Row {
                        spacing: 8
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "SMTP:"
                            leise: true
                            width: 52
                        }
                        Repeater {
                            model: [["ssl", "SSL/TLS"], ["starttls", "STARTTLS"]]
                            Knopf {
                                required property var modelData
                                text: modelData[1]
                                aktiv: wurzel.smtpSich === modelData[0]
                                onGedrueckt: wurzel.smtpSich = modelData[0]
                            }
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    visible: wurzel.fehler !== ""
                    height: fehlerText.implicitHeight + 20
                    radius: 10
                    color: Qt.alpha(Optik.warnung, 0.14)
                    Schrift {
                        id: fehlerText
                        x: 12
                        y: 10
                        width: parent.width - 24
                        text: wurzel.fehler
                        color: Optik.warnung
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 10
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: wurzel.prueft
                        leise: true
                        text: ({ imap: Sprache.t("Melde beim Eingang an …", "Signing in to incoming …"), smtp: Sprache.t("Prüfe den Ausgang …", "Checking outgoing …"), ordner: Sprache.t("Lese die Ordner …", "Reading folders …"), senden: "" })[wurzel.schritt] ?? ""
                    }
                    Knopf {
                        aktiv: true
                        implicitHeight: 36
                        enabled: !wurzel.prueft && adresse.text.indexOf("@") > 0
                        symbol: wurzel.aendern ? "check" : "login"
                        text: wurzel.aendern ? Sprache.t("Sichern", "Save") : Sprache.t("Anmelden", "Sign in")
                        onGedrueckt: wurzel.los()
                    }
                }
                Schrift {
                    width: parent.width
                    leise: true
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: Sprache.t("Das Passwort liegt verschlüsselt im Schlüsselbund dieses Rechners, nie in einer Einstellungsdatei.", "The password is stored encrypted in this computer’s keyring, never in a settings file.")
                }
            }
        }
    }
}
