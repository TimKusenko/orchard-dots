import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.sperre

// Verkleinerte, echte Ansicht von Anmeldung und Sperre mit allen Einstellungen dieser Seite.
// Nur zum Ansehen: keine Eingabe, keine Musik, keine Abfragen.
ColumnLayout {
    id: wurzel
    spacing: 12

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
            login: true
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
