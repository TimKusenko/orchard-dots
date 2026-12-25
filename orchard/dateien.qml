//@ pragma UseQApplication
//@ pragma AppId orchard-dateien
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.dateien

// Dateien: der eigene Dateimanager. Argument: ein Ordner oder eine Datei, die dann markiert ist.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Dateien", "Files")
        // Dateien bringt Seitenleiste (Orte) und Werkzeugleiste (Pfad, Suche oben rechts) selbst mit,
        // in denselben Maßen wie der gemeinsame Rahmen.
        werkzeugleiste: false
        einstellungsSeite: "dateien"
        menues: [
            { id: "ablage", punkte: [
                    { id: "neuerOrdner", de: "Neuer Ordner", en: "New Folder", taste: "Strg+Umschalt+N" },
                    { id: "neueDatei", de: "Neue Datei", en: "New File" }] },
            { id: "darstellung", punkte: [{ id: "versteckte", de: "Versteckte Dateien zeigen", en: "Show Hidden Files", taste: "Strg+H", haken: Einstellungen.wert("dateien.versteckt", false) === true }] }
        ]
        // Bearbeiten wirkt auf die markierten Dateien, wenn kein Textfeld den Fokus hat.
        onMenuePunkt: id => {
            if (id === "neuerOrdner" || id === "neueDatei")
                dateien.neuerEintrag(id === "neueDatei");
            else if (id === "versteckte")
                Einstellungen.setze("dateien.versteckt", Einstellungen.wert("dateien.versteckt", false) !== true);
            else if (id === "bearbeiten.copy" || id === "bearbeiten.cut")
                dateien.kopieren(id === "bearbeiten.cut");
            else if (id === "bearbeiten.paste")
                dateien.einfuegen();
            else if (id === "bearbeiten.undo")
                dateien.rueckgaengig();
        }
        onGerufen: arg => {
            if (arg !== "")
                dateien.oeffneOrt(arg);
        }
        Dateien {
            id: dateien
            anchors.fill: parent
            sichtbar: fenster.backingWindowVisible
            argument: fenster.argument
            knopfTiefe: fenster.knoepfeTiefe
        }
    }
}
