import QtQuick
import qs.dienste
import qs.bausteine

// Updates auf einen Blick: Zahl, Größe, ein Knopf (derselbe Lauf wie in den Einstellungen). Einzelheiten dort.
Item {
    id: wurzel

    readonly property int n: Aktualisierung.anzahl
    readonly property bool da: Aktualisierung.stand !== null

    MouseArea {
        anchors.fill: parent
        onClicked: Flaechen.oeffne("einstellungen", "aktualisierung")
    }
    Rectangle {
        id: kreis
        x: 14
        y: 14
        width: 46
        height: 46
        radius: 23
        color: wurzel.n > 0 || Aktualisierung.laeuft ? Optik.akzent : Optik.beruehrt
        Symbol {
            id: kreisBild
            anchors.centerIn: parent
            name: Aktualisierung.sucht || Aktualisierung.laeuft ? "progress_activity" : wurzel.n > 0 ? "download" : wurzel.da ? "check" : "update"
            groesse: 24
            voll: true
            color: wurzel.n > 0 || Aktualisierung.laeuft ? Optik.aufAkzent : Aktualisierung.fehler.length === 0 && wurzel.da ? Optik.gut : Optik.text
            RotationAnimation on rotation {
                running: (Aktualisierung.sucht || Aktualisierung.laeuft) && Bewegung.an && wurzel.visible
                from: 0
                to: 360
                duration: 1100
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    kreisBild.rotation = 0
            }
        }
    }
    Column {
        anchors {
            left: kreis.right
            leftMargin: 12
            right: parent.right
            rightMargin: 14
            verticalCenter: kreis.verticalCenter
        }
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.n > 0 ? Sprache.t(wurzel.n === 1 ? "1 Update" : wurzel.n + " Updates", wurzel.n === 1 ? "1 update" : wurzel.n + " updates") : wurzel.da ? Sprache.t("Alles aktuell", "Up to date") : Sprache.t("Updates", "Updates")
            groesse: Optik.gross + 4
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            leise: true
            groesse: Optik.klein
            text: Aktualisierung.laeuft ? Sprache.t("Wird aktualisiert", "Updating") + (Aktualisierung.prozent > 0 ? " · " + Aktualisierung.prozent + " %" : " …") : Aktualisierung.sucht ? Sprache.t("Sucht …", "Checking …") : !wurzel.da ? Sprache.t("Noch nicht gesucht", "Not checked yet") : (Aktualisierung.laden > 0 && wurzel.n > 0 ? System.menge(Aktualisierung.laden) + " · " : "") + Aktualisierung.wann(Aktualisierung.stand.zeit)
        }
    }
    Row {
        x: 14
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        spacing: 8
        Knopf {
            height: 30
            visible: !Aktualisierung.laeuft
            aktiv: wurzel.n > 0
            enabled: !Aktualisierung.sucht
            symbol: wurzel.n > 0 ? "download" : "refresh"
            text: wurzel.n > 0 ? Sprache.t("Aktualisieren", "Update") : Sprache.t("Suchen", "Check")
            // Nur AUR: das braucht das Terminal, also zur Seite mit der Erklärung.
            onGedrueckt: wurzel.n === 0 ? Aktualisierung.suche() : wurzel.n === Aktualisierung.aur.length ? Flaechen.oeffne("einstellungen", "aktualisierung") : Aktualisierung.starte(false)
        }
        // Kurz, damit es auch in schmalen Karten passt; Einzelheiten stehen auf der Seite.
        Row {
            visible: Aktualisierung.neustart !== ""
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "restart_alt"
                groesse: 16
                color: Optik.warnung
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                color: Optik.warnung
                groesse: Optik.klein
                text: Sprache.t("Neustart", "Restart")
            }
        }
    }
}
