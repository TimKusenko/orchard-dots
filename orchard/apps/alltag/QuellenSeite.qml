import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Quellen: woher die Gesundheitsdaten kommen. Exporte werden gefunden (Downloads & Co.) oder gewählt und eingelesen;
// je Quelle steht, wie man den Export bekommt, was zuletzt kam, und die Daten lassen sich wieder löschen.
Seite {
    id: wurzel

    property var quellen: []
    property var funde: []
    property bool sucht: false
    property string loeschen: "" // Quelle, deren Löschen gerade nachgefragt wird
    property var strava: ({})
    property var hb: ({})
    property bool stravaWartet: false
    property var _stravaAntwort: null
    readonly property string heim: Quickshell.env("HOME") || ""

    // Wie man an den Export kommt – nur über Exporte, ohne Konto und ohne Cloud.
    readonly property var anleitung: ({
            xml: [Sprache.t("Auf dem iPhone: Health-App → Profilbild → „Alle Gesundheitsdaten exportieren“. Die Datei export.zip hierher schicken (z. B. per Kabel oder Cloud-Ordner) und einlesen.", "On the iPhone: Health app → profile picture → “Export All Health Data”. Send export.zip here (e.g. by cable or a cloud folder) and import it."), "smartphone"],
            hc: [Sprache.t("Auf Android: Einstellungen → Health Connect → Daten und Zugriff → „Exportieren“ (Android 14+). Die ZIP-Datei mit der Datenbank einlesen.", "On Android: Settings → Health Connect → Data and access → “Export” (Android 14+). Import the ZIP file with the database."), "android"],
            takeout: [Sprache.t("Bei takeout.google.com nur „Fit“ auswählen und herunterladen. Das ZIP oder den entpackten Ordner einlesen.", "At takeout.google.com select only “Fit” and download it. Import the ZIP or the unpacked folder."), "cloud_download"],
            huawei: [Sprache.t("In Huawei Health: Ich → Datenschutz-Center → „Daten anfordern“. Die ZIP kommt mit Passwort – bitte erst entpacken und den Ordner wählen.", "In Huawei Health: Me → Privacy center → “Request data”. The ZIP is password protected – please unpack it first and choose the folder."), "watch"],
            gpx: [Sprache.t("Strecken als GPX-Datei: von der Uhr, aus Sport-Apps oder dem Strava-Datenexport (ZIP mit activities/*.gpx). Die Strecke erscheint im Training als Linienzeichnung.", "Routes as GPX files: from your watch, sport apps or the Strava data export (ZIP with activities/*.gpx). The route shows up in the workout as a line drawing."), "route"],
            healthbridge: [Sprache.t("Kommt von selbst von der iPhone-App „A Health Bridge“ (siehe oben).", "Arrives by itself from the iPhone app “A Health Bridge” (see above)."), "phone_iphone"],
            gadgetbridge: [Sprache.t("In Gadgetbridge: Einstellungen → Datenbank-Verwaltung → „Datenbank exportieren“ (oder die Sicherungs-ZIP). Die Datei Gadgetbridge einlesen.", "In Gadgetbridge: Settings → Database management → “Export database” (or the backup ZIP). Import the Gadgetbridge file."), "bluetooth"]
        })

    function symbolVon(id) {
        return anleitung[id] ? anleitung[id][1] : "description";
    }
    function anleitungVon(id) {
        return anleitung[id] ? anleitung[id][0] : "";
    }
    function lade() {
        Alltag.hole("alltag", "quellen", {}, o => wurzel.quellen = (o.quellen ?? []).filter(q => q.id !== "strava" && (q.id !== "healthbridge" || q.import)));
        Alltag.hole("alltag", "hb_status", {}, o => wurzel.hb = o);
        Alltag.hole("alltag", "strava_status", {}, o => {
            wurzel.strava = o;
            if (o.clientId && stravaId.text === "")
                stravaId.text = o.clientId;
        });
    }
    function stravaVerbinden() {
        stravaWartet = true;
        _stravaAntwort = null;
        // Das Secret geht nur über stdin an den Helfer, nie als Argument
        stravaRuf.rufe(["orchard-alltag", "strava_verbinde", "-"], JSON.stringify({ clientId: stravaId.text, clientSecret: stravaSecret.text }));
    }
    function suche() {
        sucht = true;
        Alltag.hole("alltag", "suche_exporte", {}, o => {
            wurzel.funde = o.funde ?? [];
            wurzel.sucht = false;
        });
    }
    function kurz(p) {
        return heim !== "" && p.startsWith(heim + "/") ? "~" + p.slice(heim.length) : p;
    }
    function groesse(b) {
        return b > 1e9 ? Alltag.zahl(b / 1e9, 1) + " GB" : b > 1e6 ? Alltag.zahl(b / 1e6, 0) + " MB" : b > 0 ? Alltag.zahl(Math.max(1, b / 1e3), 0) + " kB" : "";
    }
    onVisibleChanged: if (visible) {
        lade();
        suche();
    }
    Component.onCompleted: {
        lade();
        suche();
    }
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    aktionen: [
        Knopf {
            symbol: "folder_open"
            text: Sprache.t("Ordner …", "Folder …")
            enabled: !Alltag.importLaeuft
            onGedrueckt: ordnerWahl.oeffne(wurzel.heim + "/Downloads")
        },
        Knopf {
            symbol: "upload_file"
            text: Sprache.t("Datei einlesen …", "Import file …")
            aktiv: true
            enabled: !Alltag.importLaeuft
            onGedrueckt: dateiWahl.open()
        }
    ]

    // Datenschutz in einem Satz
    Karte {
        Layout.fillWidth: true
        implicitHeight: schutz.implicitHeight + 28
        RowLayout {
            id: schutz
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 12
            Symbol {
                name: "lock"
                groesse: 22
                color: Optik.gut
                Layout.alignment: Qt.AlignTop
            }
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Gesundheitsdaten bleiben auf diesem Rechner: Alltag liest die Exporte selbst und speichert nur Tageswerte und Trainings in einem privaten Ordner. Nichts geht an Dritte, es gibt keine Konten und keine Cloud.",
                                "Health data stays on this computer: Everyday reads the exports itself and stores only daily values and workouts in a private folder. Nothing goes to third parties; there are no accounts and no cloud.")
                wrapMode: Text.Wrap
            }
        }
    }

    // Laufender Import
    Karte {
        visible: Alltag.importLaeuft
        Layout.fillWidth: true
        implicitHeight: 86
        ColumnLayout {
            x: 16
            y: 14
            width: parent.width - 32
            spacing: 8
            RowLayout {
                Schrift {
                    Layout.fillWidth: true
                    text: Alltag.importSchritt
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Schrift {
                    text: Math.round(Alltag.importAnteil * 100) + " %"
                    leise: true
                }
                Knopf {
                    flach: true
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: Alltag.importAbbrechen()
                }
            }
            Rectangle {
                Layout.fillWidth: true
                height: 6
                radius: 3
                color: Qt.alpha(Optik.akzent, 0.16)
                Rectangle {
                    width: parent.width * Alltag.importAnteil
                    height: parent.height
                    radius: 3
                    color: Optik.akzent
                }
            }
        }
    }

    // Gefundene Exporte
    Kachel {
        symbol: "search"
        titel: Sprache.t("Gefunden in Downloads, Dokumente und Schreibtisch", "Found in Downloads, Documents and Desktop")
        verweis: wurzel.sucht ? "" : Sprache.t("Neu suchen", "Search again")
        onVerweisGewaehlt: wurzel.suche()
        Schrift {
            visible: wurzel.funde.length === 0
            Layout.fillWidth: true
            text: wurzel.sucht ? Sprache.t("Suche …", "Searching …") : Sprache.t("Kein Export gefunden. Lege ihn in Downloads ab oder wähle ihn oben.", "No export found. Put it in Downloads or choose it above.")
            leise: true
            wrapMode: Text.Wrap
        }
        Repeater {
            model: wurzel.funde
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10
                Symbol {
                    name: wurzel.symbolVon(modelData.art)
                    groesse: 20
                    color: Optik.akzent
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData.name
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: wurzel.kurz(modelData.pfad) + "  ·  " + Alltag.datumKurz(new Date(modelData.zeit * 1000).toISOString().slice(0, 10)) + (modelData.groesse ? "  ·  " + wurzel.groesse(modelData.groesse) : "")
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideMiddle
                    }
                }
                Knopf {
                    text: Sprache.t("Einlesen", "Import")
                    enabled: !Alltag.importLaeuft
                    onGedrueckt: Alltag.importiere(modelData.pfad)
                }
            }
        }
    }

    // Strava: über die eigene App mit Freigabe im Browser
    Kachel {
        symbol: "directions_run"
        titel: "Strava"
        ton: wurzel.strava.verbunden ? "#fc4c02" : Optik.leise
        Schrift {
            visible: wurzel.strava.verbunden === true
            Layout.fillWidth: true
            text: Sprache.t("Verbunden%1 · %2 Trainings · %3", "Connected%1 · %2 workouts · %3").arg(wurzel.strava.athlet ? Sprache.t(" als %1", " as %1").arg(wurzel.strava.athlet) : "").arg(wurzel.strava.anzahl ?? 0).arg(wurzel.strava.abgleich ? Sprache.t("zuletzt abgeglichen %1", "last synced %1").arg(Alltag.tagName(new Date(wurzel.strava.abgleich * 1000).toISOString().slice(0, 10)) + ", " + Qt.formatTime(new Date(wurzel.strava.abgleich * 1000), "hh:mm")) : Sprache.t("noch nicht abgeglichen", "not synced yet"))
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.strava.verbunden ? Sprache.t("Neue Trainings kommen beim Öffnen von Gesundheit oder Training von selbst (höchstens alle 6 Stunden). Zugang und Schlüssel liegen verschlüsselt in orchard-geheim.", "New workouts arrive by themselves when you open Health or Workouts (at most every 6 hours). Access and keys are stored encrypted in orchard-geheim.") : Sprache.t("Strava braucht eine eigene App: auf strava.com/settings/api anlegen, bei „Authorization Callback Domain“ 127.0.0.1 eintragen, dann Client-ID und Client-Secret hier eingeben. Die Freigabe läuft im Browser; Alltag liest nur deine Aktivitäten.", "Strava needs your own app: create one at strava.com/settings/api, enter 127.0.0.1 as “Authorization Callback Domain”, then enter the client ID and client secret here. You approve in the browser; Everyday only reads your activities.")
            leise: true
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: !wurzel.strava.verbunden
            Layout.fillWidth: true
            spacing: 10
            Feld {
                id: stravaId
                Layout.preferredWidth: 150
                titel: Sprache.t("Client-ID", "Client ID")
                hinweis: "12345"
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 5
                Schrift {
                    text: Sprache.t("Client-Secret", "Client secret")
                    leise: true
                    groesse: Optik.klein
                }
                Suchfeld {
                    id: stravaSecret
                    Layout.fillWidth: true
                    geheim: true
                    symbol: "key"
                    hinweis: wurzel.strava.appDa ? Sprache.t("gespeichert – leer lassen", "saved – leave empty") : Sprache.t("40 Zeichen", "40 characters")
                    onAngenommen: wurzel.stravaVerbinden()
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Schrift {
                Layout.fillWidth: true
                visible: wurzel.stravaWartet
                text: Sprache.t("Bitte im Browser freigeben …", "Please approve in the browser …")
                color: Optik.akzent
            }
            Item {
                visible: !wurzel.stravaWartet
                Layout.fillWidth: true
            }
            Knopf {
                visible: wurzel.stravaWartet
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: {
                    stravaRuf.abbrechen();
                    wurzel.stravaWartet = false;
                }
            }
            Knopf {
                visible: wurzel.strava.verbunden === true
                flach: true
                symbol: "link_off"
                text: Sprache.t("Trennen", "Disconnect")
                onGedrueckt: Alltag.tue("alltag", "strava_trenne", {}, () => Alltag.melde(Sprache.t("Strava getrennt. Die Trainings bleiben, bis du sie unten löschst.", "Strava disconnected. Workouts stay until you delete them below."), true))
            }
            Knopf {
                visible: wurzel.strava.verbunden === true
                symbol: "sync"
                text: Alltag.stravaLaeuft ? Sprache.t("Gleicht ab …", "Syncing …") : Sprache.t("Jetzt abgleichen", "Sync now")
                enabled: !Alltag.stravaLaeuft
                onGedrueckt: Alltag.stravaAbgleich(false)
            }
            Knopf {
                visible: !wurzel.strava.verbunden && !wurzel.stravaWartet
                symbol: "link"
                aktiv: true
                text: Sprache.t("Verbinden", "Connect")
                enabled: stravaId.text.trim() !== "" && (stravaSecret.text !== "" || wurzel.strava.appDa === true)
                onGedrueckt: wurzel.stravaVerbinden()
            }
        }
    }
    Ruf {
        id: stravaRuf
        onZeile: o => {
            if (o.ok)
                wurzel._stravaAntwort = o;
        }
        onFertig: (code, text) => {
            wurzel.stravaWartet = false;
            stravaSecret.text = "";
            if (code === 0 && wurzel._stravaAntwort) {
                Alltag.melde(Sprache.t("Strava ist verbunden.", "Strava is connected."), true);
                Alltag.stravaAbgleich(false);
            } else if (code !== 143 && code !== 15 && text !== "")
                Alltag.melde(text, false);
            wurzel.lade();
        }
    }

    // Health Bridge: das iPhone schickt selbst, Empfang nur im Heimnetz
    Kachel {
        symbol: "phone_iphone"
        titel: Sprache.t("Health Bridge (iPhone)", "Health Bridge (iPhone)")
        ton: wurzel.hb.an ? "#e0465e" : Optik.leise
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Schrift {
                Layout.fillWidth: true
                text: wurzel.hb.an ? Sprache.t("Empfang an · %1:%2", "Receiving · %1:%2").arg(wurzel.hb.adresse || "?").arg(wurzel.hb.port) + "  ·  " + (wurzel.hb.zuletzt ? Sprache.t("zuletzt %1 · %2 Messwerte", "last %1 · %2 readings").arg(Alltag.tagName(new Date(wurzel.hb.zuletzt * 1000).toISOString().slice(0, 10)) + ", " + Qt.formatTime(new Date(wurzel.hb.zuletzt * 1000), "hh:mm")).arg(Alltag.zahl(wurzel.hb.proben ?? 0)) : Sprache.t("noch nichts angekommen", "nothing received yet")) : Sprache.t("Aus – kein offener Port", "Off – no open port")
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
            }
            Schalter {
                an: wurzel.hb.an === true
                name: Sprache.t("Health-Bridge-Empfang", "Health Bridge receiver")
                onUmgeschaltet: neu => Alltag.tue("alltag", "hb_schalte", { an: neu }, () => wurzel.lade())
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Die iPhone-App „A Health Bridge“ schickt Schritte, Strecke, Energie, Puls, Ruhepuls, Schlaf und Gewicht von selbst an diesen Rechner, sobald beide im selben WLAN sind. Nur Geräte aus dem Heimnetz mit dem richtigen Schlüssel kommen durch; nichts geht an fremde Server. Der Empfänger startet erst, wenn das iPhone sich meldet.", "The iPhone app “A Health Bridge” sends steps, distance, energy, heart rate, resting heart rate, sleep and weight to this computer by itself whenever both are on the same Wi-Fi. Only devices on your home network with the right key get through; nothing goes to third-party servers. The receiver only starts when the iPhone calls.")
            leise: true
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
        }
        Schrift {
            visible: wurzel.hb.neuNoetig === true || (wurzel.hb.fehlt ?? []).length > 0
            Layout.fillWidth: true
            text: wurzel.hb.neuNoetig ? Sprache.t("Die Adresse dieses Rechners hat sich geändert – bitte „Einrichten“ öffnen und den QR-Code neu scannen. Tipp: im Router eine feste Adresse vergeben.", "This computer's address has changed – please open “Set up” and scan the QR code again. Tip: assign a fixed address in your router.") : Sprache.t("Es fehlt: %1. „System aktualisieren“ installiert es nach.", "Missing: %1. “Update system” installs it.").arg((wurzel.hb.fehlt ?? []).join(", "))
            color: Optik.warnung
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.fillWidth: true
            Item {
                Layout.fillWidth: true
            }
            Knopf {
                visible: wurzel.hb.tokenDa === true
                flach: true
                symbol: "key"
                text: Sprache.t("Neuer Schlüssel", "New key")
                onGedrueckt: Alltag.tue("alltag", "hb_token_neu", {}, () => Alltag.melde(Sprache.t("Neuer Schlüssel – das iPhone muss den QR-Code neu scannen.", "New key – the iPhone has to scan the QR code again."), true))
            }
            Knopf {
                symbol: "qr_code_2"
                aktiv: !wurzel.hb.zuletzt
                text: Sprache.t("Einrichten", "Set up")
                onGedrueckt: hbBlatt.zeige()
            }
        }
    }

    // Die Quellen einzeln
    Schrift {
        Layout.topMargin: 6
        text: Sprache.t("Quellen", "Sources")
        font.weight: Font.DemiBold
        groesse: Optik.gross + 2
    }
    Repeater {
        model: wurzel.quellen
        Kachel {
            id: kachel
            required property var modelData
            readonly property var imp: modelData.import
            symbol: wurzel.symbolVon(modelData.id)
            titel: modelData.name
            ton: imp ? Optik.gut : Optik.leise
            Schrift {
                Layout.fillWidth: true
                text: kachel.imp ? Sprache.t("Zuletzt eingelesen %1 · %2 Tage (%3 bis %4) · %5 Trainings", "Last imported %1 · %2 days (%3 to %4) · %5 workouts").arg(Alltag.datumKurz(new Date(kachel.imp.zeit * 1000).toISOString().slice(0, 10))).arg(kachel.imp.tage).arg(Alltag.datumKurz(kachel.imp.von)).arg(Alltag.datumKurz(kachel.imp.bis)).arg(kachel.imp.trainings) : Sprache.t("Noch nicht eingelesen.", "Not imported yet.")
                font.weight: kachel.imp ? Font.DemiBold : Font.Normal
                wrapMode: Text.Wrap
            }
            Schrift {
                Layout.fillWidth: true
                text: wurzel.anleitungVon(kachel.modelData.id)
                leise: true
                groesse: Optik.klein + 1
                wrapMode: Text.Wrap
            }
            RowLayout {
                visible: kachel.imp !== null
                Layout.fillWidth: true
                Item {
                    Layout.fillWidth: true
                }
                Knopf {
                    visible: wurzel.loeschen === kachel.modelData.id
                    flach: true
                    text: Sprache.t("Behalten", "Keep")
                    onGedrueckt: wurzel.loeschen = ""
                }
                Knopf {
                    symbol: "delete"
                    flach: wurzel.loeschen !== kachel.modelData.id
                    farbe: wurzel.loeschen === kachel.modelData.id ? Optik.warnung : "transparent"
                    text: wurzel.loeschen === kachel.modelData.id ? Sprache.t("Wirklich alle Daten dieser Quelle löschen", "Really delete all data of this source") : Sprache.t("Daten löschen", "Delete data")
                    onGedrueckt: {
                        if (wurzel.loeschen !== kachel.modelData.id) {
                            wurzel.loeschen = kachel.modelData.id;
                            return;
                        }
                        wurzel.loeschen = "";
                        Alltag.tue("alltag", "quelle_loesche", { quelle: kachel.modelData.id }, () => Alltag.melde(Sprache.t("Gelöscht.", "Deleted."), true));
                    }
                }
            }
        }
    }

    FileDialog {
        id: dateiWahl
        title: Sprache.t("Export einlesen", "Import export")
        currentFolder: "file://" + wurzel.heim + "/Downloads"
        nameFilters: [Sprache.t("Exporte", "Exports") + " (*.zip *.xml *.db *.sqlite *.gpx Gadgetbridge*)", Sprache.t("Alle Dateien", "All files") + " (*)"]
        onAccepted: Alltag.importiere(decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")))
    }
    blaetter: [
        HealthBridgeBlatt {
            id: hbBlatt
            onGeschlossen: wurzel.lade()
        },
        Ordnerbrowser {
            id: ordnerWahl
            titel: Sprache.t("Entpackten Export wählen", "Choose an unpacked export")
            onGewaehlt: p => Alltag.importiere(p)
        },
        // Hineinziehen: eine Datei oder ein Ordner wird gleich eingelesen
        DropArea {
            anchors.fill: parent
            onDropped: d => {
                if (d.hasUrls && !Alltag.importLaeuft)
                    Alltag.importiere(decodeURIComponent(String(d.urls[0]).replace(/^file:\/\//, "")));
            }
        }
    ]
}
