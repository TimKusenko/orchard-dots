//@ pragma UseQApplication
//@ pragma AppId orchard-vorschau
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.vorschau

// Vorschau: PDFs und Bilder ansehen, markieren, unterschreiben, ausfüllen, Seiten ordnen. Argument: eine Datei.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Vorschau", "Preview")
        seitenTitel: vorschau.pfad === "" ? titel : (vorschau.geaendert ? "● " : "") + vorschau.name
        implicitWidth: 1080
        implicitHeight: 740
        einstellungsSeite: "vorschau"
        // Schließen mit ungesicherten Markierungen/Bearbeitungen fragt erst (AppFenster).
        ungesichert: vorschau.geaendert
        ungesichertName: vorschau.name
        onSichernGewuenscht: vorschau.sichern("")
        readonly property bool pdf: vorschau.art === "pdf"
        readonly property bool bild: vorschau.art === "bild"
        suche: pdf
        suchHinweis: Sprache.t("Im PDF suchen", "Search the PDF")
        onSuchTextChanged: vorschau.suchText = suchText
        suchfeld.feld.Keys.onReturnPressed: e => vorschau.weiterTreffer(e.modifiers & Qt.ShiftModifier ? -1 : 1)
        suchfeld.feld.Keys.onEnterPressed: vorschau.weiterTreffer(1)
        aktionen: [
            Schrift {
                visible: fenster.pdf && vorschau.suchText.trim().length >= 2
                anchors.verticalCenter: parent.verticalCenter
                leise: true
                groesse: Optik.klein
                text: vorschau.treffer.length === 0 ? Sprache.t("Nichts gefunden", "Not found") : Sprache.t("%1 von %2", "%1 of %2").arg(vorschau.trefferStelle + 1).arg(vorschau.treffer.length)
            },
            Knopf {
                visible: fenster.pdf && vorschau.treffer.length > 1
                flach: true
                symbol: "keyboard_arrow_up"
                Accessible.name: Sprache.t("Vorige Fundstelle", "Previous match")
                onGedrueckt: vorschau.weiterTreffer(-1)
            },
            Knopf {
                visible: fenster.pdf && vorschau.treffer.length > 1
                flach: true
                symbol: "keyboard_arrow_down"
                Accessible.name: Sprache.t("Nächste Fundstelle", "Next match")
                onGedrueckt: vorschau.weiterTreffer(1)
            },
            Knopf {
                visible: fenster.pdf && vorschau.seiten.length > 1
                flach: true
                aktiv: vorschau.seitenleiste
                symbol: "view_sidebar"
                Accessible.name: Sprache.t("Miniaturen", "Thumbnails")
                onGedrueckt: Einstellungen.setze("vorschau.seitenleiste", !vorschau.seitenleiste)
            },
            Knopf {
                visible: fenster.pdf
                flach: true
                symbol: "zoom_out"
                Accessible.name: Sprache.t("Verkleinern", "Zoom out")
                onGedrueckt: vorschau.zoomeUm(1 / 1.2)
            },
            Knopf {
                visible: fenster.pdf
                flach: true
                text: Math.round(vorschau.massstab * 100 / 1.333) + " %"
                Accessible.name: Sprache.t("Zoom zurücksetzen", "Reset zoom")
                onGedrueckt: vorschau.zoom = 1
            },
            Knopf {
                visible: fenster.pdf
                flach: true
                symbol: "zoom_in"
                Accessible.name: Sprache.t("Vergrößern", "Zoom in")
                onGedrueckt: vorschau.zoomeUm(1.2)
            },
            Knopf {
                visible: fenster.pdf
                flach: true
                symbol: "rotate_right"
                Accessible.name: Sprache.t("Seite drehen", "Rotate page")
                onGedrueckt: vorschau.dreheSeite(vorschau.aktuelleSeite, 90)
            },
            Knopf {
                visible: fenster.bild
                flach: true
                symbol: "rotate_left"
                Accessible.name: Sprache.t("Nach links drehen", "Rotate left")
                onGedrueckt: vorschau.bildTeil.bb.drehe(-90)
            },
            Knopf {
                visible: fenster.bild
                flach: true
                symbol: "rotate_right"
                Accessible.name: Sprache.t("Nach rechts drehen", "Rotate right")
                onGedrueckt: vorschau.bildTeil.bb.drehe(90)
            },
            Knopf {
                visible: fenster.bild
                flach: true
                symbol: "flip"
                Accessible.name: Sprache.t("Spiegeln", "Flip")
                onGedrueckt: vorschau.bildTeil.bb.spiegle()
            },
            Knopf {
                visible: fenster.bild
                flach: true
                symbol: "photo_size_select_large"
                Accessible.name: Sprache.t("Größe ändern", "Adjust size")
                onGedrueckt: vorschau.bildTeil.groesse()
            },
            Knopf {
                visible: vorschau.art !== ""
                flach: true
                aktiv: vorschau.markieren
                symbol: "edit"
                Accessible.name: Sprache.t("Markieren", "Markup")
                onGedrueckt: vorschau.markieren = !vorschau.markieren
            },
            Knopf {
                visible: fenster.bild
                flach: true
                symbol: "ios_share"
                Accessible.name: Sprache.t("Exportieren", "Export")
                onGedrueckt: vorschau.bildTeil.exportieren()
            },
            Knopf {
                visible: vorschau.geaendert
                aktiv: true
                symbol: "save"
                text: Sprache.t("Sichern", "Save")
                onGedrueckt: vorschau.sichern("")
            }
        ]
        menues: [
            { id: "ablage", punkte: [
                    { id: "oeffnen", de: "Öffnen …", en: "Open …", taste: "Strg+O" },
                    { strich: true },
                    { id: "sichern", de: "Sichern", en: "Save", taste: "Strg+S", aus: !vorschau.geaendert },
                    { id: "kopie", de: "Als Kopie sichern", en: "Save as Copy", taste: "Strg+Umschalt+S", aus: !vorschau.geaendert },
                    { id: "export", de: "Exportieren …", en: "Export …", aus: !fenster.bild },
                    { id: "einfuegen", de: "Seiten aus PDF einfügen …", en: "Insert Pages from PDF …", aus: !fenster.pdf },
                    { strich: true },
                    { id: "zeigen", de: "In Dateien zeigen", en: "Show in Files", aus: vorschau.pfad === "" }] },
            { id: "darstellung", punkte: [
                    { id: "leiste", de: "Miniaturen", en: "Thumbnails", haken: vorschau.seitenleiste, aus: !fenster.pdf },
                    { strich: true },
                    { id: "groesser", de: "Vergrößern", en: "Zoom In", taste: "Strg++" },
                    { id: "kleiner", de: "Verkleinern", en: "Zoom Out", taste: "Strg+-" },
                    { id: "zoom1", de: "Passende Größe", en: "Zoom to Fit", taste: "Strg+0" }] },
            { id: "werkzeuge", de: "Werkzeuge", en: "Tools", punkte: [
                    { id: "markieren", de: "Markierleiste", en: "Markup Toolbar", haken: vorschau.markieren },
                    { strich: true },
                    { id: "w.markieren", de: "Hervorheben", en: "Highlight", aus: !fenster.pdf },
                    { id: "w.text", de: "Text", en: "Text" },
                    { id: "w.notiz", de: "Notiz", en: "Note", aus: !fenster.pdf },
                    { id: "w.rechteck", de: "Rechteck", en: "Rectangle" },
                    { id: "w.pfeil", de: "Pfeil", en: "Arrow" },
                    { id: "w.stift", de: "Zeichnen", en: "Draw" },
                    { id: "w.unterschrift", de: "Unterschrift …", en: "Signature …" },
                    { strich: true },
                    { id: "drehen", de: "Nach rechts drehen", en: "Rotate Right" },
                    { id: "loeschen", de: "Seite löschen", en: "Delete Page", aus: !fenster.pdf || vorschau.seiten.length <= 1 }] }
        ]
        onMenuePunkt: id => {
            if (id === "oeffnen")
                vorschau.oeffneWahl();
            else if (id === "sichern")
                vorschau.sichern("");
            else if (id === "kopie")
                vorschau.sichern("kopie");
            else if (id === "export")
                vorschau.bildTeil.exportieren();
            else if (id === "einfuegen")
                vorschau.einfuegenWahl(vorschau.seiten.length);
            else if (id === "zeigen")
                Quickshell.execDetached(["orchard-app", "dateien", vorschau.pfad]);
            else if (id === "leiste")
                Einstellungen.setze("vorschau.seitenleiste", !vorschau.seitenleiste);
            else if (id === "groesser")
                fenster.bild ? vorschau.bildTeil.bb.zoomeUm(1.25) : vorschau.zoomeUm(1.2);
            else if (id === "kleiner")
                fenster.bild ? vorschau.bildTeil.bb.zoomeUm(0.8) : vorschau.zoomeUm(1 / 1.2);
            else if (id === "zoom1")
                fenster.bild ? vorschau.bildTeil.bb.zoom = 1 : vorschau.zoom = 1;
            else if (id === "markieren")
                vorschau.markieren = !vorschau.markieren;
            else if (id.startsWith("w.")) {
                vorschau.markieren = true;
                fenster.bild ? (id === "w.unterschrift" ? vorschau.bildTeil.unterschreiben() : vorschau.bildTeil.bb.waehleWerkzeug(id.slice(2))) : vorschau.waehleWerkzeug(id.slice(2));
            } else if (id === "drehen")
                fenster.bild ? vorschau.bildTeil.bb.drehe(90) : vorschau.dreheSeite(vorschau.aktuelleSeite, 90);
            else if (id === "loeschen")
                vorschau.loescheSeite(vorschau.aktuelleSeite);
            else if (id === "bearbeiten.undo")
                fenster.bild ? vorschau.bildTeil.bb.zurueck() : vorschau.zurueck();
            else if (id === "bearbeiten.copy")
                fenster.bild ? vorschau.bildTeil.bb.kopieren() : vorschau.kopiereAuswahl();
            else if (id === "bearbeiten.delete")
                fenster.bild ? vorschau.bildTeil.bb.entferne(vorschau.bildTeil.bb.gewaehlt) : vorschau.loescheGewaehltes();
        }
        onGerufen: arg => {
            if (arg !== "")
                vorschau.oeffne(arg);
        }
        Vorschau {
            id: vorschau
            anchors.fill: parent
            focus: true
            onSichernAbgebrochen: fenster.sichernAbgebrochen()
            Component.onCompleted: if (fenster.argument !== "")
                oeffne(fenster.argument)
        }
    }
}
