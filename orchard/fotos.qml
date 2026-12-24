//@ pragma UseQApplication
//@ pragma AppId orchard-fotos
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.fotos

// Fotos. Argument: ein Bild (Doppelklick in Dateien) oder ein Ordner.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Fotos", "Photos")
        implicitWidth: 1100
        implicitHeight: 720
        property string offen: argument
        seiten: [
            { id: "mediathek", symbol: "photo_library", de: "Mediathek", en: "Library" },
            { id: "bildschirmfotos", symbol: "screenshot_monitor", de: "Bildschirmfotos", en: "Screenshots" }
        ]
        // Ein von außen geöffneter Ordner steht über den Seiten; ein Klick auf eine Seite führt zurück.
        seitenTitel: offen !== "" ? offen.replace(/\/[^\/]*\.[A-Za-z0-9]{2,5}$/, "").replace(/^.*\//, "") : seite === "bildschirmfotos" ? Sprache.t("Bildschirmfotos", "Screenshots") : Sprache.t("Mediathek", "Library")
        onSeiteChanged: offen = ""
        // Beim Ansehen eines Bildes gehört ihm das ganze Fenster.
        leisteAus: fotos.betrachtet
        werkzeugleiste: !fotos.betrachtet
        aktionen: [
            Knopf {
                flach: true
                symbol: "zoom_out"
                Accessible.name: Sprache.t("Kleinere Vorschau", "Smaller previews")
                enabled: fotos.rasterGroesse > 100
                onGedrueckt: fotos.rasterGroesse -= 40
            },
            Knopf {
                flach: true
                symbol: "zoom_in"
                Accessible.name: Sprache.t("Größere Vorschau", "Larger previews")
                enabled: fotos.rasterGroesse < 300
                onGedrueckt: fotos.rasterGroesse += 40
            },
            Knopf {
                flach: true
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu einlesen", "Reload")
                onGedrueckt: fotos.lies()
            },
            Knopf {
                symbol: "folder_open"
                text: Sprache.t("Ordner …", "Folder …")
                visible: fenster.offen === ""
                onGedrueckt: fotos.ordnerWaehlen()
            }
        ]
        onGerufen: arg => {
            if (arg !== "")
                offen = arg;
        }
        Fotos {
            id: fotos
            anchors.fill: parent
            argument: fenster.offen
            seite: fenster.seite
        }
    }
}
