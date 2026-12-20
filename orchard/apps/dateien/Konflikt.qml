import QtQuick
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Gleicher Name am Ziel: fragt nacheinander für jeden Eintrag. Schließen heißt überspringen.
// fertig(wahl) liefert { ersetzen: [quellen], beide: [quellen] }.
Blatt {
    id: wurzel

    property var liste: []
    property int stelle: 0
    property var wahl: ({})
    property bool alle: false
    readonly property var k: liste[stelle] ?? null
    readonly property bool zweiOrdner: k !== null && k.neu.ordner && k.alt.ordner
    readonly property bool gemischt: k !== null && k.neu.ordner !== k.alt.ordner
    signal fertig(var wahl)

    breite: 520
    titel: k ? Sprache.t("„%1“ gibt es hier schon", "“%1” already exists here").arg(Pfad.zeige(k.name)) : ""

    function frage(l) {
        liste = l;
        stelle = 0;
        wahl = { ersetzen: [], beide: [] };
        alle = false;
        auf();
        weglassen.forceActiveFocus();
    }
    function antwort(a) {
        const bis = alle ? liste.length : stelle + 1;
        for (let i = stelle; i < bis; i++) {
            const e = liste[i];
            // „Für alle" ersetzt nie einen Ordner, nach dem nicht einzeln gefragt wurde.
            if (a === "ersetzen" && i > stelle && (e.neu.ordner || e.alt.ordner)) {
                stelle = i;
                alle = false;
                return;
            }
            if (a !== "")
                wahl[a].push(e.quelle);
        }
        if (bis < liste.length) {
            stelle = bis;
            weglassen.forceActiveFocus();
            return;
        }
        zu();
    }
    onGeschlossen: fertig(wahl)

    component Seite: Karte {
        property string kopf
        property var d: ({})
        width: (parent.width - 10) / 2
        height: 74
        Column {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 3
            Schrift {
                text: parent.parent.kopf
                leise: true
                groesse: Optik.klein
            }
            Schrift {
                text: parent.parent.d?.ordner ? Sprache.t("Ordner", "Folder") : Pfad.groesse(parent.parent.d?.groesse ?? 0, Sprache.gebiet)
            }
            Schrift {
                text: new Date((parent.parent.d?.zeit ?? 0) * 1000).toLocaleString(Sprache.gebiet, Locale.ShortFormat)
                leise: true
                groesse: Optik.klein
            }
        }
    }
    Row {
        width: parent.width
        spacing: 10
        Seite {
            kopf: Sprache.t("Schon da", "Already here")
            d: wurzel.k?.alt
        }
        Seite {
            kopf: Sprache.t("Kommt neu", "Incoming")
            d: wurzel.k?.neu
        }
    }
    Schrift {
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        text: wurzel.zweiOrdner ? Sprache.t("Zusammenführen legt beide Inhalte in einen Ordner. Dateien mit gleichem Namen werden dabei ersetzt, alles andere bleibt.", "Merging puts both contents into one folder. Files with the same name are replaced, everything else stays.") : wurzel.gemischt ? Sprache.t("Ein Ordner und eine Datei können sich nicht ersetzen.", "A folder and a file cannot replace each other.") : Sprache.t("Beim Ersetzen ist die alte Datei weg.", "Replacing removes the old file.")
    }
    Row {
        visible: wurzel.stelle < wurzel.liste.length - 1
        spacing: 10
        Schalter {
            an: wurzel.alle
            name: beschriftung.text
            onUmgeschaltet: neu => wurzel.alle = neu
        }
        Schrift {
            id: beschriftung
            height: 25
            text: Sprache.t("Für alle übrigen %1 genauso", "Same for the remaining %1").arg(wurzel.liste.length - wurzel.stelle - 1)
        }
    }
    Flow {
        width: parent.width
        spacing: 8
        Knopf {
            id: weglassen
            text: Sprache.t("Überspringen", "Skip")
            onGedrueckt: wurzel.antwort("")
        }
        Knopf {
            text: Sprache.t("Beide behalten", "Keep both")
            aktiv: true
            onGedrueckt: wurzel.antwort("beide")
        }
        Knopf {
            visible: !wurzel.gemischt
            text: wurzel.zweiOrdner ? Sprache.t("Zusammenführen", "Merge") : Sprache.t("Ersetzen", "Replace")
            farbe: Optik.warnung
            onGedrueckt: wurzel.antwort("ersetzen")
        }
    }
}
