import QtQuick
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Eigenschaften; die Größe eines Ordners zählt der Helfer im Hintergrund zusammen.
Blatt {
    id: wurzel

    property var info: null
    property var summe: null
    property bool zaehlt: false
    property string meldung: ""
    property int anzahl: 0

    breite: 500
    titel: anzahl > 1 ? Sprache.t("%1 Einträge", "%1 items").arg(anzahl) : Pfad.zeige(info?.name ?? "")

    function zeige(pfade) {
        info = null;
        summe = null;
        meldung = "";
        anzahl = pfade.length;
        zaehlt = true;
        auf();
        ruf.rufe(["orchard-dateien", "info", "-"], Pfad.json({ pfade: pfade }));
    }
    onGeschlossen: ruf.abbrechen()

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.info)
                wurzel.info = o.info;
            if (o.summe)
                wurzel.summe = o.summe;
        }
        onFertig: (code, meldung) => {
            wurzel.zaehlt = false;
            wurzel.meldung = code === 0 ? "" : meldung;
        }
    }

    Repeater {
        model: {
            const i = wurzel.info, s = wurzel.summe, l = [];
            if (i) {
                l.push([Sprache.t("Ort", "Location"), Pfad.zeige(Pfad.eltern(i.pfad))]);
                if (i.typ)
                    l.push([Sprache.t("Art", "Kind"), i.typ]);
                if (i.link)
                    l.push([Sprache.t("Zeigt auf", "Points to"), Pfad.zeige(i.link)]);
                l.push([Sprache.t("Geändert", "Modified"), new Date(i.zeit * 1000).toLocaleString(Sprache.gebiet, Locale.ShortFormat)]);
                l.push([Sprache.t("Rechte", "Permissions"), i.rechte + "  ·  " + i.besitzer + " / " + i.gruppe]);
            }
            if (s)
                l.push([Sprache.t("Größe", "Size"), Pfad.groesse(s.bytes, Sprache.gebiet) + " (" + Number(s.bytes).toLocaleString(Sprache.gebiet, "f", 0) + " B)" + (s.dateien !== 1 || s.ordner > 0 ? "  ·  " + Sprache.t("%1 Dateien, %2 Ordner", "%1 files, %2 folders").arg(s.dateien).arg(s.ordner) : "") + (wurzel.zaehlt ? " …" : "")]);
            return l;
        }
        Item {
            id: zeile
            required property var modelData
            width: parent.width
            height: Math.max(22, wert.implicitHeight)
            Schrift {
                width: 100
                leise: true
                text: zeile.modelData[0]
            }
            Schrift {
                id: wert
                x: 110
                width: parent.width - 110
                wrapMode: Text.WrapAnywhere
                maximumLineCount: 5
                text: zeile.modelData[1]
            }
        }
    }
    Schrift {
        visible: wurzel.meldung !== ""
        width: parent.width
        wrapMode: Text.Wrap
        color: Optik.warnung
        text: wurzel.meldung
    }
    Knopf {
        anchors.right: parent.right
        text: Sprache.t("Schließen", "Close")
        onGedrueckt: wurzel.zu()
    }
}
