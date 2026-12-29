import QtQuick
import qs.dienste
import qs.bausteine

// Rückmeldung über dem Mini-Player. Gutes geht von selbst, Fehler bleiben bis zum Klick – oder bis wieder Musik läuft.
// Laufende Schritte (Spotify: „Lautsprecher startet …“) mit Kreisel; manche Fehler mit Knopf („Erneut“, „Freischalten“).
Rectangle {
    id: wurzel
    readonly property bool gut: Bibliothek.meldungGut
    readonly property bool schritt: Bibliothek.meldungSchritt
    readonly property string aktion: Bibliothek.meldungAktion
    readonly property real knopfBreite: aktion !== "" ? knopf.implicitWidth + 10 : 0
    visible: Bibliothek.meldung !== ""
    z: 60
    width: Math.min(parent.width - 48, schrift.implicitWidth + 80 + knopfBreite)
    height: schrift.height + 24
    radius: Math.min(height / 2, Optik.rundung)
    color: Optik.dunkel ? "#2b2d34" : "#ffffff"
    border.width: 1
    Accessible.role: Accessible.AlertMessage
    Accessible.name: schrift.text
    border.color: gut || schritt ? Optik.linie : Optik.warnung
    Symbol {
        id: zeichen
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        name: wurzel.schritt ? "progress_activity" : wurzel.gut ? "check_circle" : "error"
        color: wurzel.schritt ? Optik.akzent : wurzel.gut ? Optik.gut : Optik.warnung
        RotationAnimation on rotation {
            running: wurzel.visible && wurzel.schritt && Bewegung.an
            from: 0
            to: 360
            duration: 1100
            loops: Animation.Infinite
            onStopped: zeichen.rotation = 0
        }
    }
    Schrift {
        id: schrift
        x: 46
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.width - 80 - wurzel.knopfBreite
        text: Bibliothek.meldung
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Symbol {
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        name: "close"
        groesse: 16
        color: Optik.leise
        visible: !wurzel.schritt
    }
    MouseArea {
        anchors.fill: parent
        onClicked: if (!wurzel.schritt)
            Bibliothek.meldung = ""
    }
    Knopf {
        id: knopf
        visible: wurzel.aktion !== ""
        anchors.right: parent.right
        anchors.rightMargin: 38
        anchors.verticalCenter: parent.verticalCenter
        height: 30
        symbol: wurzel.aktion === "freischalten" ? "lock_open" : "refresh"
        text: wurzel.aktion === "freischalten" ? Sprache.t("Freischalten", "Unlock") : Sprache.t("Erneut", "Retry")
        onGedrueckt: Bibliothek.meldungKnopf()
    }
    Timer {
        running: wurzel.visible && wurzel.gut && !wurzel.schritt
        interval: 3500
        onTriggered: Bibliothek.meldung = ""
    }
    // Ein Fehler ohne Knopf („… lässt sich nicht abspielen, es geht weiter“) ist überholt, sobald wieder Musik
    // läuft: nach ein paar Sekunden Wiedergabe still weg, statt über dem nächsten Titel stehen zu bleiben.
    // Läuft nichts (etwa „angehalten“), bleibt er bis zum Klick. Der Zeitgeber läuft nur in genau diesem Fall.
    Timer {
        running: wurzel.visible && !wurzel.gut && !wurzel.schritt && wurzel.aktion === "" && Bibliothek.laeuft
        interval: 6000
        onTriggered: Bibliothek.meldung = ""
    }
    // Ein Schritt, auf den nichts mehr folgt (Dienst neu gestartet): nicht ewig kreiseln.
    Timer {
        running: wurzel.visible && wurzel.schritt
        interval: 60000
        onTriggered: Bibliothek.meldung = ""
    }
}
