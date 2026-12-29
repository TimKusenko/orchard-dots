import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

// Infobereich rechts (Strg+I): großes Vorschaubild und das Wichtigste zur Auswahl – ohne Auswahl zum Ordner selbst.
// Bildmaße und die Zahl der Einträge eines Ordners holt der Helfer kurz nach dem Wählen (nicht bei jedem Pfeildruck).
Item {
    id: wurzel

    required property var ordner
    property var steckbrief: ({})
    readonly property var g: ordner.gewaehlt
    readonly property var e: g.length === 1 ? g[0] : null
    readonly property string ganz: e ? ordner.ganz(e) : ""
    readonly property bool echt: !ordner.archiv && !ordner.netz && !ganz.startsWith("archiv:")
    readonly property bool mitBild: e !== null && e.art === "bild" && echt && e.groesse > 0 && e.groesse < 40e6
    readonly property var arten: ({
            ordner: Sprache.t("Ordner", "Folder"),
            bild: Sprache.t("Bild", "Image"),
            video: Sprache.t("Video", "Video"),
            musik: Sprache.t("Musik", "Audio"),
            text: Sprache.t("Text", "Text"),
            pdf: Sprache.t("PDF-Dokument", "PDF document"),
            archiv: Sprache.t("Archiv", "Archive"),
            dokument: Sprache.t("Dokument", "Document"),
            programm: Sprache.t("Programm", "Program"),
            kaputt: Sprache.t("Link ins Leere", "Broken link"),
            besonders: Sprache.t("Gerätedatei", "Special file"),
            datei: Sprache.t("Datei", "File")
        })
    signal oeffne(var eintrag)
    signal zeigeVorschau
    signal zeigeEigenschaften

    // Art mit Endung, wie man sie kennt: „Bild (JPG)“
    function artText(x) {
        const a = arten[x.art] ?? arten.datei, m = /\.([A-Za-z0-9]{1,6})$/.exec(x.name);
        return x.art !== "ordner" && m ? a + " (" + m[1].toUpperCase() + ")" : a;
    }

    // Pfad zum Lesen: der persönliche Ordner als „~“
    readonly property string heim: Quickshell.env("HOME") || ""
    function kurz(p) {
        return Pfad.zeige(heim !== "" && Pfad.in_(p, heim) ? "~" + p.slice(heim.length) : p);
    }
    onGanzChanged: {
        steckbrief = {};
        frage.abbrechen();
        if (ganz !== "" && echt && (e.art === "ordner" || e.art === "bild"))
            warte.restart();
        else
            warte.stop();
    }
    Timer {
        id: warte
        interval: 220 // einmalig nach dem Wählen; beim schnellen Durchblättern startet nichts
        onTriggered: frage.rufe(["orchard-dateien", "steckbrief", "-"], Pfad.json({ pfad: wurzel.ganz, versteckt: wurzel.ordner.zeigeVersteckte }))
    }
    Ruf {
        id: frage
        onZeile: o => {
            if (o.steckbrief)
                wurzel.steckbrief = o.steckbrief;
        }
    }

    Rectangle {
        // feine Trennlinie zur Ansicht
        width: 1
        height: parent.height
        color: Optik.linie
    }

    Flickable {
        id: blatt
        anchors.fill: parent
        anchors.leftMargin: 1
        contentHeight: spalte.height + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            x: 18
            y: 16
            width: blatt.width - 36
            spacing: 6

            // --- Bild ---
            Item {
                width: parent.width
                height: Math.min(190, parent.width * 0.78)
                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)
                    border.width: 1
                    border.color: Optik.kartenLinie
                }
                Ordnerbild {
                    visible: wurzel.g.length <= 1 && (wurzel.e === null || wurzel.e.art === "ordner")
                    anchors.centerIn: parent
                    groesse: Math.round(parent.height * 0.56)
                    farbe: Farbe.farbe(wurzel.e ? (wurzel.e.farbe ?? "") : (wurzel.ordner.anpassung.farbe ?? ""), Optik.akzent, Optik.dunkel)
                    symbol: wurzel.e ? (wurzel.e.symbol ?? "") : (wurzel.ordner.anpassung.symbol ?? "")
                }
                Symbol {
                    visible: wurzel.g.length > 1 || wurzel.e !== null && wurzel.e.art !== "ordner" && bild.status !== Image.Ready
                    anchors.centerIn: parent
                    name: wurzel.g.length > 1 ? "library_add_check" : Pfad.symbol(wurzel.e?.art ?? "")
                    groesse: Math.round(parent.height * 0.42)
                    color: wurzel.g.length > 1 ? Optik.akzent : Optik.leise
                }
                Rectangle {
                    visible: bild.status === Image.Ready
                    anchors.centerIn: parent
                    width: bild.paintedWidth + 2
                    height: bild.paintedHeight + 2
                    radius: 4
                    color: "transparent"
                    border.width: 1
                    border.color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
                    z: 1
                }
                Image {
                    id: bild
                    anchors.fill: parent
                    anchors.margins: 12
                    source: wurzel.mitBild ? Pfad.url(wurzel.ganz) : ""
                    sourceSize: Qt.size(400, 300)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    autoTransform: true
                }
            }
            Item {
                width: 1
                height: 6
            }
            // --- Name und Art ---
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                stufe: "ueberschrift"
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 3
                text: wurzel.g.length > 1 ? Sprache.t("%1 Einträge", "%1 items").arg(wurzel.g.length) : wurzel.e ? Pfad.zeige(wurzel.e.name) : wurzel.ordner.papierkorb ? Sprache.t("Papierkorb", "Trash") : wurzel.ordner.pfad === wurzel.heim ? Sprache.t("Persönlicher Ordner", "Home") : Pfad.zeige(Pfad.name(wurzel.ordner.archiv ? wurzel.ordner.archivDatei : wurzel.ordner.pfad))
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                stufe: "klein"
                text: {
                    const g = wurzel.g;
                    if (g.length > 1) {
                        const b = g.reduce((s, x) => s + x.groesse, 0), o = g.filter(x => x.art === "ordner").length;
                        return [o > 0 ? Sprache.t("%1 Ordner", "%1 folders").arg(o) : "", g.length - o > 0 ? Sprache.t("%1 Dateien", "%1 files").arg(g.length - o) : "", b > 0 ? Pfad.groesse(b, Sprache.gebiet) : ""].filter(t => t !== "").join("  ·  ");
                    }
                    if (wurzel.e)
                        return wurzel.artText(wurzel.e) + (wurzel.e.art !== "ordner" ? "  ·  " + Pfad.groesse(wurzel.e.groesse, Sprache.gebiet) : "");
                    return (wurzel.ordner.liste.length === 1 ? Sprache.t("1 Eintrag", "1 item") : Sprache.t("%1 Einträge", "%1 items").arg(wurzel.ordner.liste.length)) + (wurzel.ordner.frei > 0 && !wurzel.ordner.papierkorb ? "  ·  " + Sprache.t("%1 frei", "%1 free").arg(Pfad.groesse(wurzel.ordner.frei, Sprache.gebiet)) : "");
                }
            }
            // --- Knöpfe ---
            Row {
                visible: wurzel.e !== null && !wurzel.ordner.papierkorb
                anchors.horizontalCenter: parent.horizontalCenter
                topPadding: 6
                spacing: 6
                Knopf {
                    symbol: "open_in_new"
                    text: Sprache.t("Öffnen", "Open")
                    onGedrueckt: wurzel.oeffne(wurzel.e)
                }
                Knopf {
                    visible: wurzel.e !== null && wurzel.e.art !== "ordner"
                    symbol: "visibility"
                    Accessible.name: Sprache.t("Vorschau (Leertaste)", "Preview (Space)")
                    onGedrueckt: wurzel.zeigeVorschau()
                }
                Knopf {
                    symbol: "info"
                    Accessible.name: Sprache.t("Eigenschaften", "Properties")
                    onGedrueckt: wurzel.zeigeEigenschaften()
                }
            }
            Item {
                width: 1
                height: 10
            }
            // --- Angaben ---
            Schrift {
                visible: angaben.count > 0
                stufe: "abschnitt"
                text: Sprache.t("Informationen", "Information")
            }
            Rectangle {
                visible: angaben.count > 0
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Repeater {
                id: angaben
                model: {
                    const x = wurzel.e, s = wurzel.steckbrief, l = [];
                    if (wurzel.g.length > 1 || (!x && (wurzel.ordner.sammlung || wurzel.ordner.papierkorb)))
                        return l;
                    if (!x) {
                        l.push([Sprache.t("Ort", "Where"), wurzel.kurz(wurzel.ordner.archiv ? Pfad.eltern(wurzel.ordner.archivDatei) : Pfad.eltern(wurzel.ordner.pfad))]);
                        l.push([Sprache.t("Zugriff", "Access"), wurzel.ordner.archiv ? Sprache.t("Archiv, nur lesen", "Archive, read-only") : wurzel.ordner.schreibbar ? Sprache.t("Lesen und schreiben", "Read and write") : Sprache.t("Nur lesen", "Read-only")]);
                        return l;
                    }
                    l.push([Sprache.t("Art", "Kind"), wurzel.artText(x)]);
                    if (x.art === "ordner" && s.inhalt !== undefined)
                        l.push([Sprache.t("Inhalt", "Contents"), s.inhalt === 1 ? Sprache.t("1 Eintrag", "1 item") : Sprache.t("%1 Einträge", "%1 items").arg(s.inhalt)]);
                    if (x.art !== "ordner")
                        l.push([Sprache.t("Größe", "Size"), Pfad.groesse(x.groesse, Sprache.gebiet)]);
                    if (s.masse)
                        l.push([Sprache.t("Maße", "Dimensions"), s.masse[0] + " × " + s.masse[1] + " px"]);
                    if (x.zeit)
                        l.push([x.ursprung !== undefined ? Sprache.t("Gelöscht", "Deleted") : Sprache.t("Geändert", "Modified"), wurzel.ordner.datum(x.zeit)]);
                    const wo = x.ursprung ? Pfad.eltern(x.ursprung) : Pfad.eltern(wurzel.ganz);
                    l.push([x.ursprung ? Sprache.t("Lag in", "Was in") : Sprache.t("Ort", "Where"), wurzel.kurz(wo)]);
                    return l;
                }
                Item {
                    id: angabe
                    required property var modelData
                    width: spalte.width
                    height: Math.max(26, wert.implicitHeight + 8)
                    Schrift {
                        id: schild
                        width: 76
                        height: 26
                        stufe: "klein"
                        text: angabe.modelData[0]
                    }
                    Schrift {
                        id: wert
                        x: 82
                        y: (26 - Math.min(implicitHeight, 26)) / 2
                        width: parent.width - 82
                        stufe: "klein"
                        leise: false
                        verticalAlignment: Text.AlignTop
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 3
                        text: angabe.modelData[1]
                    }
                }
            }
            // --- Markierungen ---
            Item {
                visible: (wurzel.e?.tags ?? []).length > 0
                width: parent.width
                height: 32
                Flow {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    spacing: 6
                    Repeater {
                        model: wurzel.e?.tags ?? []
                        Rectangle {
                            id: tag
                            required property string modelData
                            width: tagName.implicitWidth + 30
                            height: 24
                            radius: 12
                            color: Qt.alpha(Farbe.farbe(modelData, Optik.akzent, Optik.dunkel), 0.18)
                            Rectangle {
                                x: 8
                                anchors.verticalCenter: parent.verticalCenter
                                width: 9
                                height: 9
                                radius: 4.5
                                color: Farbe.farbe(tag.modelData, Optik.akzent, Optik.dunkel)
                            }
                            Schrift {
                                id: tagName
                                x: 22
                                anchors.verticalCenter: parent.verticalCenter
                                stufe: "klein"
                                leise: false
                                text: Sprache.t(Farbe.de(tag.modelData), Farbe.en(tag.modelData))
                            }
                        }
                    }
                }
            }
        }
    }
}
