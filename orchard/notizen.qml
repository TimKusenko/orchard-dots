//@ pragma UseQApplication
//@ pragma AppId orchard-notizen
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.notizen

// Notizen: Markdown-Dateien in einem Ordner. Argument: eine Notiz, die gleich offen ist.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Notizen", "Notes")
        werkzeugleiste: false // Notizen hat links seine Liste und rechts den Kopf der Notiz
        einstellungsSeite: "programme"
        menues: [
            { id: "ablage", punkte: [
                    { id: "neu", de: "Neue Notiz", en: "New Note", taste: "Strg+N" },
                    { id: "heute", de: "Notiz für heute", en: "Today's Note", taste: "Strg+T" },
                    { id: "ordner", de: "Neuer Ordner", en: "New Folder" },
                    { strich: true },
                    { id: "import", de: "Markdown importieren …", en: "Import Markdown …" },
                    { id: "pdf", de: "Als PDF exportieren …", en: "Export as PDF …", taste: "Strg+P" },
                    { id: "md", de: "Als Markdown exportieren …", en: "Export as Markdown …" },
                    { id: "html", de: "Als Webseite exportieren …", en: "Export as Web Page …" },
                    { strich: true },
                    { id: "drucken", de: "Drucken", en: "Print" },
                    { strich: true },
                    { id: "verlauf", de: "Versionsverlauf …", en: "Version History …" }] },
            { id: "darstellung", punkte: [
                    { id: "gliederung", de: "Gliederung", en: "Outline", haken: Einstellungen.wert("notizen.gliederung", false) === true },
                    { id: "fokus", de: "Fokus-Modus", en: "Focus Mode", taste: "Strg+Umschalt+F", haken: notizen.fokus },
                    { id: "galerie", de: "Als Galerie", en: "As Gallery", haken: Einstellungen.wert("notizen.ansicht", "liste") === "galerie" },
                    { id: "einfach", de: "Einfache Ansicht (ohne Formatierung)", en: "Plain View (no formatting)", haken: notizen.offenSchlicht },
                    { strich: true },
                    { id: "nachZeit", de: "Nach Änderung sortieren", en: "Sort by Date Edited", haken: Einstellungen.wert("notizen.sortierung", "geaendert") !== "titel" },
                    { id: "nachTitel", de: "Nach Titel sortieren", en: "Sort by Title", haken: Einstellungen.wert("notizen.sortierung", "geaendert") === "titel" },
                    { strich: true },
                    { id: "geloescht", de: "Zuletzt gelöscht", en: "Recently Deleted" }] }
        ]
        onMenuePunkt: id => {
            if (id === "neu")
                notizen.neu();
            else if (id === "ordner")
                notizen.neuerOrdner(null);
            else if (id === "pdf" || id === "md" || id === "html")
                notizen.exportiere(id);
            else if (id === "heute")
                notizen.tagesnotiz();
            else if (id === "import")
                notizen.importieren();
            else if (id === "verlauf")
                notizen.zeigeVerlauf();
            else if (id === "drucken")
                notizen.drucke();
            else if (id === "einfach")
                notizen.setzeSchlicht(!notizen.offenSchlicht);
            else if (id === "fokus")
                notizen.fokus = !notizen.fokus;
            else if (id === "galerie")
                Einstellungen.setze("notizen.ansicht", Einstellungen.wert("notizen.ansicht", "liste") === "galerie" ? "liste" : "galerie");
            else if (id === "nachZeit" || id === "nachTitel")
                Einstellungen.setze("notizen.sortierung", id === "nachTitel" ? "titel" : "geaendert");
            else if (id === "geloescht")
                notizen.zeigePapierkorb();
            else if (id === "gliederung")
                Einstellungen.setze("notizen.gliederung", Einstellungen.wert("notizen.gliederung", false) !== true);
        }
        // Vor dem Beenden (AppFenster schließt mit Qt.quit) Ausstehendes speichern und den Absturz-Wächter leeren.
        onVisibleChanged: if (!visible)
            notizen.beenden()
        onGerufen: arg => {
            if (arg !== "") {
                notizen.argument = arg;
                notizen.lies();
            }
        }
        Notizen {
            id: notizen
            anchors.fill: parent
            argument: fenster.argument
            knopfTiefe: fenster.knoepfeTiefe
        }
    }
}
