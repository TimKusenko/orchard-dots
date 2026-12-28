import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Eigenschaften: oben Bild oder Symbol mit Name und Art, darunter die Angaben in zwei Gruppen.
// Die Größe eines Ordners zählt der Helfer im Hintergrund zusammen.
Blatt {
    id: wurzel

    property var info: null
    property var summe: null
    property bool zaehlt: false
    property string meldung: ""
    property int anzahl: 0
    property string erster: ""
    readonly property string heim: Quickshell.env("HOME") || ""
    readonly property bool mitBild: anzahl === 1 && info !== null && info.art === "bild" && !erster.startsWith("archiv:")

    breite: 520
    titel: ""

    function kurz(p) {
        return Pfad.zeige(heim !== "" && Pfad.in_(p, heim) ? "~" + p.slice(heim.length) : p);
    }
    function zeit(s) {
        return new Date(s * 1000).toLocaleString(Sprache.gebiet, Sprache.t("dddd, d. MMMM yyyy, HH:mm", "dddd d MMMM yyyy, HH:mm"));
    }
    // „image/jpeg“ → „Bild (JPEG)“; die genaue Angabe steht klein daneben.
    function artText(i) {
        if (i.art === "ordner")
            return Sprache.t("Ordner", "Folder");
        if (i.art === "link")
            return Sprache.t("Verknüpfung", "Link");
        const haupt = { bild: Sprache.t("Bild", "Image"), video: Sprache.t("Video", "Video"), musik: Sprache.t("Musik", "Audio"), text: Sprache.t("Text", "Text"), pdf: Sprache.t("PDF-Dokument", "PDF document"), archiv: Sprache.t("Archiv", "Archive"), dokument: Sprache.t("Dokument", "Document"), programm: Sprache.t("Programm", "Program") }[i.art] ?? Sprache.t("Datei", "File");
        const m = /\.([A-Za-z0-9]{1,6})$/.exec(i.name);
        return m ? haupt + " (" + m[1].toUpperCase() + ")" : haupt;
    }

    function zeige(pfade) {
        info = null;
        summe = null;
        meldung = "";
        anzahl = pfade.length;
        erster = pfade[0] ?? "";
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

    // --- Kopf: Bild oder Symbol, Name, Art ---
    Item {
        width: parent.width
        height: 76
        Rectangle {
            id: bildRahmen
            width: 76
            height: 76
            radius: 14
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.04)
            border.width: 1
            border.color: Optik.kartenLinie
            Ordnerbild {
                visible: wurzel.anzahl === 1 && wurzel.info?.art === "ordner"
                anchors.centerIn: parent
                groesse: 48
                farbe: Optik.akzent
            }
            Symbol {
                visible: !(wurzel.anzahl === 1 && wurzel.info?.art === "ordner") && vorschau.status !== Image.Ready
                anchors.centerIn: parent
                name: wurzel.anzahl > 1 ? "library_add_check" : Pfad.symbol(wurzel.info?.art ?? "")
                groesse: 38
                color: wurzel.anzahl > 1 ? Optik.akzent : Optik.leise
            }
            Image {
                id: vorschau
                anchors.fill: parent
                anchors.margins: 6
                source: wurzel.mitBild ? Pfad.url(wurzel.erster) : ""
                sourceSize: Qt.size(128, 128)
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                cache: false
                autoTransform: true
            }
        }
        Column {
            anchors {
                left: bildRahmen.right
                right: parent.right
                leftMargin: 16
                verticalCenter: parent.verticalCenter
            }
            spacing: 4
            Schrift {
                width: parent.width
                stufe: "ueberschrift"
                font.weight: Font.Bold
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                text: wurzel.anzahl > 1 ? Sprache.t("%1 Einträge", "%1 items").arg(wurzel.anzahl) : Pfad.zeige(wurzel.info?.name ?? "")
            }
            Schrift {
                width: parent.width
                stufe: "klein"
                text: {
                    const i = wurzel.info, s = wurzel.summe;
                    if (wurzel.anzahl > 1 || !i)
                        return s ? Pfad.groesse(s.bytes, Sprache.gebiet) + (wurzel.zaehlt ? " …" : "") : "";
                    return wurzel.artText(i) + (s ? "  ·  " + Pfad.groesse(s.bytes, Sprache.gebiet) + (wurzel.zaehlt ? " …" : "") : "");
                }
            }
        }
    }
    Rectangle {
        width: parent.width
        height: 1
        color: Optik.linie
    }

    // --- Angaben ---
    Repeater {
        model: {
            const i = wurzel.info, s = wurzel.summe, l = [];
            if (i) {
                l.push([Sprache.t("Art", "Kind"), wurzel.artText(i) + (i.typ ? "  ·  " + i.typ : "")]);
                if (i.link)
                    l.push([Sprache.t("Zeigt auf", "Points to"), Pfad.zeige(i.link)]);
                l.push([Sprache.t("Ort", "Where"), wurzel.kurz(Pfad.eltern(i.pfad))]);
            }
            if (s)
                l.push([Sprache.t("Größe", "Size"), Pfad.groesse(s.bytes, Sprache.gebiet) + " (" + Number(s.bytes).toLocaleString(Sprache.gebiet, "f", 0) + " B)" + (wurzel.zaehlt ? " …" : "")]);
            if (s && (s.dateien !== 1 || s.ordner > 0))
                l.push([Sprache.t("Inhalt", "Contents"), Sprache.t("%1 Dateien, %2 Ordner", "%1 files, %2 folders").arg(s.dateien).arg(s.ordner)]);
            if (i && (i.masse ?? []).length === 2)
                l.push([Sprache.t("Maße", "Dimensions"), i.masse[0] + " × " + i.masse[1] + " " + Sprache.t("Pixel", "pixels")]);
            if (i) {
                l.push([Sprache.t("Geändert", "Modified"), wurzel.zeit(i.zeit)]);
                if (i.zugriff)
                    l.push([Sprache.t("Geöffnet", "Opened"), wurzel.zeit(i.zugriff)]);
                l.push([Sprache.t("Rechte", "Permissions"), i.rechte + "  ·  " + i.besitzer + " / " + i.gruppe]);
            }
            return l;
        }
        Item {
            id: zeile
            required property var modelData
            width: parent.width
            height: Math.max(22, wert.implicitHeight)
            Schrift {
                width: 100
                stufe: "klein"
                text: zeile.modelData[0]
            }
            Schrift {
                id: wert
                x: 110
                width: parent.width - 110
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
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
        aktiv: true
        text: Sprache.t("Fertig", "Done")
        onGedrueckt: wurzel.zu()
    }
}
