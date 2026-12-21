import QtQuick
import qs.dienste
import qs.bausteine

// Server einrichten: Adresse, Anmeldung, „Verbindung prüfen" mit klaren Fehlern.
Blatt {
    id: wurzel

    property string kennung: "" // leer = neu
    property var ergebnis: null // { ok, … } oder Fehler
    property bool prueft: false
    property string vertrauen: ""
    readonly property bool unsicher: adresse.text.trim().startsWith("http://")
    readonly property bool schluessel: art.wert === "schluessel"

    titel: kennung === "" ? Sprache.t("Server verbinden", "Connect a server") : Sprache.t("Server bearbeiten", "Edit server")
    function neu(q) {
        kennung = q?.id ?? "";
        name.text = q?.name ?? "";
        adresse.text = q?.adresse ?? "";
        benutzer.text = q?.benutzer ?? "";
        art.wert = q?.anmeldung ?? "token";
        passwort.text = "";
        vertrauen = "";
        ergebnis = null;
        auf();
        adresse.eingabe.forceActiveFocus();
    }
    function daten() {
        return { id: kennung, name: name.text.trim(), adresse: adresse.text.trim(), benutzer: benutzer.text.trim(), passwort: passwort.text, anmeldung: art.wert, vertrauen: vertrauen, art: "server" };
    }
    function pruefe(speichern) {
        prueft = true;
        ergebnis = null;
        Bibliothek.rufe(speichern ? "quelle_speichere" : "pruefe", daten(), o => {
            prueft = false;
            ergebnis = o;
            if (speichern && o.fehler === undefined) {
                passwort.text = "";
                zu();
                Bibliothek.melde(Sprache.t("Verbunden. Die Mediathek wird abgeglichen …", "Connected. Syncing the library …"), true);
            }
        });
    }

    Feld {
        id: adresse
        width: parent.width
        titel: Sprache.t("Adresse", "Address")
        hinweis: "https://musik.example.org"
        symbol: "link"
        onAngenommen: benutzer.eingabe.forceActiveFocus()
    }
    Schrift {
        width: parent.width
        visible: wurzel.unsicher
        text: Sprache.t("Ohne https geht die Anmeldung unverschlüsselt durchs Netz. Nur im eigenen Heimnetz verwenden.", "Without https, signing in travels unencrypted. Only use this in your own home network.")
        color: Optik.warnung
        groesse: Optik.klein
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Auswahl {
        id: art
        werte: [["token", Sprache.t("Benutzer und Passwort", "User and password")], ["schluessel", Sprache.t("API-Schlüssel", "API key")]]
        wert: "token"
        onGewaehlt: neu => wert = neu
    }
    Feld {
        id: benutzer
        visible: !wurzel.schluessel
        width: parent.width
        titel: Sprache.t("Benutzer", "User")
        symbol: "person"
        onAngenommen: passwort.eingabe.forceActiveFocus()
    }
    Feld {
        id: passwort
        width: parent.width
        titel: wurzel.schluessel ? Sprache.t("API-Schlüssel", "API key") : Sprache.t("Passwort", "Password")
        hinweis: wurzel.kennung !== "" ? Sprache.t("unverändert lassen", "leave unchanged") : ""
        geheim: true
        onAngenommen: wurzel.pruefe(true)
    }
    Feld {
        id: name
        width: parent.width
        titel: Sprache.t("Name (frei wählbar)", "Name (your choice)")
        hinweis: Sprache.t("z. B. Zuhause", "e.g. Home")
        symbol: "label"
    }
    // Ergebnis der Prüfung
    Rectangle {
        width: parent.width
        visible: wurzel.ergebnis !== null || wurzel.prueft
        height: zeile.height + 24
        radius: Optik.kartenRundung
        readonly property bool gut: wurzel.ergebnis?.fehler === undefined
        color: Qt.alpha(wurzel.prueft ? Optik.leise : gut ? Optik.gut : Optik.warnung, 0.14)
        Column {
            id: zeile
            x: 14
            y: 12
            width: parent.width - 28
            spacing: 8
            Row {
                spacing: 10
                width: parent.width
                Symbol {
                    name: wurzel.prueft ? "hourglass_top" : parent.parent.parent.gut ? "check_circle" : "error"
                    color: wurzel.prueft ? Optik.leise : parent.parent.parent.gut ? Optik.gut : Optik.warnung
                }
                Schrift {
                    width: parent.width - 34
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: wurzel.prueft ? Sprache.t("Prüfe die Verbindung …", "Checking the connection …") : wurzel.ergebnis?.fehler !== undefined ? Sprache.t(wurzel.ergebnis.fehler, wurzel.ergebnis.error) : Sprache.t("Verbunden", "Connected") + (wurzel.ergebnis?.version ? " · " + (wurzel.ergebnis.art ?? "") + " " + wurzel.ergebnis.version : "")
                }
            }
            // Unbekanntes Zertifikat: nur bewusst vertrauen, mit Fingerabdruck
            Column {
                visible: (wurzel.ergebnis?.fingerabdruck ?? "") !== ""
                width: parent.width
                spacing: 8
                Schrift {
                    width: parent.width
                    wrapMode: Text.WrapAnywhere
                    elide: Text.ElideNone
                    leise: true
                    groesse: Optik.klein
                    font.family: "JetBrainsMono Nerd Font"
                    text: Sprache.t("SHA-256-Fingerabdruck: ", "SHA-256 fingerprint: ") + (wurzel.ergebnis?.fingerabdruck ?? "")
                }
                Knopf {
                    height: 32
                    symbol: "verified_user"
                    text: Sprache.t("Ich habe ihn am Server verglichen – vertrauen", "I compared it on the server – trust it")
                    onGedrueckt: {
                        wurzel.vertrauen = wurzel.ergebnis.fingerabdruck;
                        wurzel.pruefe(false);
                    }
                }
            }
        }
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Knopf {
            height: 38
            text: Sprache.t("Verbindung prüfen", "Test connection")
            enabled: !wurzel.prueft && adresse.text.trim() !== ""
            onGedrueckt: wurzel.pruefe(false)
        }
        Knopf {
            height: 38
            aktiv: true
            text: Sprache.t("Speichern", "Save")
            enabled: !wurzel.prueft && adresse.text.trim() !== ""
            onGedrueckt: wurzel.pruefe(true)
        }
    }
}
