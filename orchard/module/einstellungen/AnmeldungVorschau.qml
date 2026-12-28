import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.sperre

// Verkleinerte, echte Ansicht von Anmeldung und Sperre mit allen Einstellungen dieser Seite – live.
// Nur zum Ansehen: keine Eingabe, keine Abfragen; die Sperre zeigt Beispiel-Mitteilungen und -Musik.
ColumnLayout {
    id: wurzel
    spacing: 12
    property bool sperre: false // Startansicht: Sperre statt Anmeldung

    function pfad(url) {
        return decodeURIComponent(String(url).replace(/^file:\/\//, ""));
    }

    Rectangle {
        id: rahmen
        Layout.preferredWidth: Math.min(wurzel.width, 520)
        Layout.preferredHeight: Math.round(Layout.preferredWidth * 768 / 1366)
        radius: Math.max(8, Optik.kartenRundung - 2)
        color: Optik.grund
        clip: true
        Sperransicht {
            width: 1366
            height: 768
            scale: rahmen.width / 1366
            transformOrigin: Item.TopLeft
            vorschau: true
            login: !wurzel.sperre
            name: Quickshell.env("USER") || ""
        }
        // Der Rahmen rundet die Ecken nicht mit ab; eine feine Linie verbirgt die Kante.
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1
            border.color: Optik.linie
        }
    }
    Row {
        spacing: 6
        Knopf {
            height: 30
            text: Sprache.t("Sperre", "Lock screen")
            aktiv: wurzel.sperre
            onGedrueckt: wurzel.sperre = true
        }
        Knopf {
            height: 30
            text: Sprache.t("Anmeldung", "Login screen")
            aktiv: !wurzel.sperre
            onGedrueckt: wurzel.sperre = false
        }
        // Öffnet die echte Sperransicht bildschirmfüllend zum Bearbeiten (nur entsperrt, Sperre.qml).
        Knopf {
            height: 30
            aktiv: true
            symbol: "edit"
            text: Sprache.t("Anpassen", "Customise")
            onGedrueckt: Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "sperre", "anpassen"])
        }
        Knopf {
            height: 30
            flach: true
            symbol: "lock"
            text: Sprache.t("Jetzt sperren", "Lock now")
            onGedrueckt: Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "sperre", "sperren"])
        }
    }
    Schrift {
        Layout.fillWidth: true
        text: Sprache.t("Gilt für den Anmeldebildschirm und die Sperre. Der Anmeldebildschirm übernimmt Änderungen nach wenigen Sekunden.", "Applies to the login screen and the lock screen. The login screen picks up changes after a few seconds.")
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
    }
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Knopf {
            symbol: "image"
            text: Sprache.t("Bild wählen …", "Choose picture …")
            onGedrueckt: bildWahl.open()
        }
        Knopf {
            symbol: "account_circle"
            text: Sprache.t("Profilbild wählen …", "Choose profile picture …")
            onGedrueckt: profilWahl.open()
        }
    }
    FileDialog {
        id: bildWahl
        title: Sprache.t("Bild für Anmeldung und Sperre", "Picture for login and lock screen")
        nameFilters: [Sprache.t("Bilder", "Pictures") + " (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: {
            Einstellungen.setze("anmeldung.bild", wurzel.pfad(selectedFile));
            Einstellungen.setze("anmeldung.hintergrund", "eigen");
        }
    }
    FileDialog {
        id: profilWahl
        title: Sprache.t("Profilbild", "Profile picture")
        nameFilters: [Sprache.t("Bilder", "Pictures") + " (*.jpg *.jpeg *.png *.webp)"]
        onAccepted: {
            Einstellungen.setze("anmeldung.avatarBild", wurzel.pfad(selectedFile));
            Einstellungen.setze("anmeldung.avatar", "bild");
        }
    }
}
