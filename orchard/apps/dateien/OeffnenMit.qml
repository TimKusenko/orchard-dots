import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Programm für diese Datei aussuchen; passende stehen oben. „Immer damit öffnen" macht die Wahl zum
// Standard für diese Dateiart (xdg-mime, nur für diesen Nutzer).
Blatt {
    id: wurzel

    property var programme: []
    property bool laedt: false
    property var dann: null
    property string typ: ""
    property bool immer: false
    readonly property var treffer: programme.filter(p => p.name.toLowerCase().indexOf(feld.text.trim().toLowerCase()) >= 0)

    titel: Sprache.t("Öffnen mit", "Open with")

    function frage(pfad, aktion) {
        dann = aktion;
        programme = [];
        feld.text = "";
        typ = "";
        immer = false;
        laedt = true;
        auf();
        feld.feld.forceActiveFocus();
        ruf.rufe(["orchard-dateien", "programme", "-"], Pfad.json({ pfad: pfad }));
    }
    function los(p) {
        const f = dann;
        if (immer && typ !== "" && !p.standard)
            merken.rufe(["orchard-dateien", "standard", "-"], Pfad.json({ typ: typ, id: p.id }));
        zu();
        f(p.id);
    }
    Ruf {
        id: ruf
        onZeile: o => {
            wurzel.programme = o.programme ?? [];
            wurzel.typ = o.typ ?? "";
        }
        onFertig: wurzel.laedt = false
    }
    Ruf {
        id: merken
        reihe: true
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
            visible: wurzel.treffer.length === 0 && !wurzel.laedt || wurzel.laedt && wurzel.programme.length === 0
            leise: true
            text: wurzel.laedt ? Sprache.t("Wird gesucht …", "Searching …") : Sprache.t("Kein Programm gefunden.", "No app found.")
        }
    }
    Item {
        width: parent.width
        height: 36
        visible: wurzel.typ !== "" && wurzel.typ !== "inode/directory"
        Schrift {
            anchors.left: parent.left
            anchors.right: schalter.left
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Immer damit öffnen", "Always open with it")
            wrapMode: Text.NoWrap
        }
        Schalter {
            id: schalter
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            an: wurzel.immer
            name: Sprache.t("Immer damit öffnen", "Always open with it")
            onUmgeschaltet: neu => wurzel.immer = neu
        }
    }
    Schrift {
        width: parent.width
        visible: wurzel.immer
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
        text: Sprache.t("Alle Dateien der Art „%1“ öffnen sich dann mit dem gewählten Programm.", "All files of type “%1” then open with the chosen app.").arg(wurzel.typ)
    }
}
