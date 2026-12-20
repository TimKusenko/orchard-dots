import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Programm für diese Datei aussuchen; passende stehen oben.
Blatt {
    id: wurzel

    property var programme: []
    property bool laedt: false
    property var dann: null
    readonly property var treffer: programme.filter(p => p.name.toLowerCase().indexOf(feld.text.trim().toLowerCase()) >= 0)

    titel: Sprache.t("Öffnen mit", "Open with")

    function frage(pfad, aktion) {
        dann = aktion;
        programme = [];
        feld.text = "";
        laedt = true;
        auf();
        feld.feld.forceActiveFocus();
        ruf.rufe(["orchard-dateien", "programme", "-"], Pfad.json({ pfad: pfad }));
    }
    function los(p) {
        const f = dann;
        zu();
        f(p.id);
    }
    Ruf {
        id: ruf
        onZeile: o => wurzel.programme = o.programme ?? []
        onFertig: wurzel.laedt = false
    }

    Suchfeld {
        id: feld
        width: parent.width
        hinweis: Sprache.t("Programm suchen", "Find an app")
        onAngenommen: if (wurzel.treffer.length > 0)
            wurzel.los(wurzel.treffer[0])
    }
    ListView {
        width: parent.width
        height: Math.max(80, Math.min(300, wurzel.height - 190))
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.treffer
        delegate: Item {
            id: zeile
            required property var modelData
            width: ListView.view.width
            height: 40
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Rectangle {
                anchors.fill: parent
                radius: 10
                color: maus.containsMouse ? Optik.beruehrt : "transparent"
            }
            IconImage {
                x: 8
                anchors.verticalCenter: parent.verticalCenter
                implicitSize: 24
                source: zeile.modelData.bild.startsWith("/") ? Pfad.url(zeile.modelData.bild) : Quickshell.iconPath(zeile.modelData.bild, "application-x-executable")
                asynchronous: true
            }
            Schrift {
                x: 42
                width: parent.width - 42 - 10 - zusatz.implicitWidth
                height: parent.height
                text: Pfad.zeige(zeile.modelData.name)
            }
            Schrift {
                id: zusatz
                anchors.right: parent.right
                anchors.rightMargin: 8
                height: parent.height
                leise: true
                groesse: Optik.klein
                text: zeile.modelData.standard ? Sprache.t("Standard", "Default") : zeile.modelData.passt ? Sprache.t("passt", "fits") : ""
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: wurzel.los(zeile.modelData)
            }
        }
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.treffer.length === 0
            leise: true
            text: wurzel.laedt ? Sprache.t("Wird gesucht …", "Searching …") : Sprache.t("Kein Programm gefunden.", "No app found.")
        }
    }
}
