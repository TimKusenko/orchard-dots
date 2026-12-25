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
                    { id: "ordner", de: "Neuer Ordner", en: "New Folder" },
                    { strich: true },
                    { id: "pdf", de: "Als PDF exportieren …", en: "Export as PDF …", taste: "Strg+P" },
                    { id: "md", de: "Als Markdown exportieren …", en: "Export as Markdown …" }] },
            { id: "darstellung", punkte: [{ id: "gliederung", de: "Gliederung", en: "Outline", haken: Einstellungen.wert("notizen.gliederung", false) === true }] }
        ]
        onMenuePunkt: id => {
            if (id === "neu")
                notizen.neu();
            else if (id === "ordner")
                notizen.neuerOrdner(null);
            else if (id === "pdf" || id === "md")
                notizen.exportiere(id);
            else if (id === "gliederung")
                Einstellungen.setze("notizen.gliederung", Einstellungen.wert("notizen.gliederung", false) !== true);
        }
        // Vor dem Beenden (AppFenster schließt mit Qt.quit) Ausstehendes noch speichern.
        onVisibleChanged: if (!visible)
            notizen.sofort()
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
