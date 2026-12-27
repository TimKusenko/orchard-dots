import QtQuick
import QtQuick.Dialogs
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Benutzer: Profilbild, angezeigter Name, Passwort. Name und Passwort ändert das System
// selbst im Terminal (chfn, passwd) – sichtbar, mit seiner eigenen Passwortabfrage.
ColumnLayout {
    id: wurzel

    readonly property string konto: Quickshell.env("USER") || ""
    property string vollname: ""
    property string gruppen: ""
    property bool bildDa: false // erst laden, wenn es die Datei gibt (sonst warnt Image bei fehlendem ~/.face)
    readonly property string bild: Bild.pfad(Einstellungen.wert("anmeldung.avatarBild", "") || Quickshell.env("HOME") + "/.face")
    spacing: 6

    function lies() {
        abfrage.running = true;
    }
    Component.onCompleted: lies()
    onBildChanged: lies()
    Process {
        id: abfrage
        command: ["sh", "-c", 'getent passwd "$1" | cut -d: -f5 | cut -d, -f1; id -nG "$1"; [ -r "$2" ] && echo ja', "sh", wurzel.konto, wurzel.bild]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.split("\n");
                wurzel.vollname = (z[0] ?? "").trim();
                wurzel.gruppen = (z[1] ?? "").trim();
                wurzel.bildDa = (z[2] ?? "").trim() === "ja";
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 16
        Item {
            Layout.preferredWidth: 72
            Layout.preferredHeight: 72
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Optik.akzent
                Schrift {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready
                    text: (wurzel.vollname || wurzel.konto).charAt(0).toUpperCase()
                    groesse: 30
                    font.weight: Font.DemiBold
                    color: Optik.aufAkzent
                }
            }
            Image {
                id: foto
                anchors.fill: parent
                visible: false
                source: wurzel.bild !== "" && wurzel.bildDa ? Bild.url(wurzel.bild) : ""
                sourceSize: Qt.size(144, 144)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Rectangle {
                id: maske
                anchors.fill: parent
                radius: width / 2
                visible: false
                layer.enabled: true
            }
            MultiEffect {
                anchors.fill: parent
                visible: foto.status === Image.Ready
                source: foto
                maskEnabled: true
                maskSource: maske
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Schrift {
                text: wurzel.vollname || wurzel.konto
                groesse: Optik.gross + 5
                font.weight: Font.DemiBold
            }
            Schrift {
                leise: true
                text: Sprache.t("Konto ", "Account ") + wurzel.konto + (wurzel.gruppen.split(" ").indexOf("wheel") >= 0 ? Sprache.t(" · Verwalter", " · Administrator") : "")
            }
            Knopf {
                Layout.topMargin: 4
                symbol: "account_circle"
                text: Sprache.t("Profilbild wählen …", "Choose profile picture …")
                onGedrueckt: profilWahl.open()
            }
        }
    }
    FileDialog {
        id: profilWahl
        title: Sprache.t("Profilbild", "Profile picture")
        nameFilters: [Sprache.t("Bilder", "Pictures") + " (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: {
            Einstellungen.setze("anmeldung.avatarBild", decodeURIComponent(String(selectedFile).replace(/^file:\/\//, "")));
            Einstellungen.setze("anmeldung.avatar", "bild");
        }
    }

    Ueberschrift {
        text: Sprache.t("Name", "Name")
    }
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 44
        spacing: 8
        Suchfeld {
            id: namensFeld
            Layout.fillWidth: true
            symbol: "badge"
            hinweis: Sprache.t("Angezeigter Name", "Display name")
            text: wurzel.vollname
            onAngenommen: aendern.gedrueckt()
        }
        Knopf {
            id: aendern
            text: Sprache.t("Ändern …", "Change …")
            enabled: namensFeld.text.trim() !== "" && namensFeld.text.trim() !== wurzel.vollname && !/[:,=\n]/.test(namensFeld.text)
            onGedrueckt: {
                if (!enabled)
                    return;
                namensAenderung.running = true;
            }
        }
    }
    Process {
        id: namensAenderung
        command: ["kitty", "--title", Sprache.t("Name ändern", "Change name"), "-e", "chfn", "-f", namensFeld.text.trim(), wurzel.konto]
        onExited: wurzel.lies()
    }
    Schrift {
        Layout.fillWidth: true
        Layout.leftMargin: 44
        wrapMode: Text.Wrap
        leise: true
        groesse: Optik.klein
        text: Sprache.t("Erscheint auf Anmeldung und Sperre. Ein Terminal fragt nach deinem Passwort.", "Shown on the login and lock screen. A terminal asks for your password.")
    }

    Ueberschrift {
        text: Sprache.t("Sicherheit", "Security")
    }
    Zeile {
        symbol: "password"
        titel: Sprache.t("Passwort ändern", "Change password")
        zeile: Sprache.t("Im Terminal: erst das alte, dann zweimal das neue Passwort.", "In a terminal: first the old, then the new password twice.")
        Knopf {
            text: Sprache.t("Ändern …", "Change …")
            onGedrueckt: Quickshell.execDetached(["kitty", "--title", Sprache.t("Passwort ändern", "Change password"), "--hold", "-e", "passwd"])
        }
    }
    Zeile {
        symbol: "lock"
        titel: Sprache.t("Sperre und Anmeldung", "Lock and login")
        zeile: Sprache.t("Wann gesperrt wird und wie die Anmeldung aussieht.", "When to lock and how the login screen looks.")
        Knopf {
            text: Sprache.t("Öffnen", "Open")
            onGedrueckt: Flaechen.oeffne("einstellungen", "sperre")
        }
    }
}
