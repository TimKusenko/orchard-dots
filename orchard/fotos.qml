//@ pragma UseQApplication
//@ pragma AppId orchard-fotos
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
        property string seite: "mediathek"
        einstellungsSeite: "programme"
        eigeneLeiste: true
        suche: !fotos.betrachtet && fotos.seite !== "duplikate"
        suchHinweis: Sprache.t("Fotos durchsuchen", "Search photos")
        leiste: [
            Schrift {
                x: 20
                y: 16
                width: parent.width - 40
                height: 28
                text: fenster.titel
                stufe: "titel"
            },
            Leiste {
                anchors {
                    fill: parent
                    topMargin: 58
                    bottomMargin: 8
                }
                fotos: fotos
                seite: fenster.offen !== "" ? "" : fenster.seite
                onGewaehlt: s => {
                    fenster.offen = "";
                    fenster.seite = s;
                }
                onNeuesAlbum: fotos.neuesAlbum([])
                onAlbumMenue: (name, x, y) => {
                    const p = mapToItem(fotos, x, y);
                    fotos.albumBearbeiten(name, p.x, p.y);
                }
            }
        ]
        readonly property var seitenNamen: ({ mediathek: ["Mediathek", "Library"], favoriten: ["Favoriten", "Favourites"], bildschirmfotos: ["Bildschirmfotos", "Screenshots"], duplikate: ["Duplikate", "Duplicates"] })
        // Ein von außen geöffneter Ordner steht über den Seiten; ein Klick auf eine Seite führt zurück.
        seitenTitel: fotos.waehlt ? (fotos.gewaehltZahl === 0 ? Sprache.t("Bilder auswählen", "Select pictures") : fotos.gewaehltZahl === 1 ? Sprache.t("1 Bild ausgewählt", "1 picture selected") : Sprache.t("%1 Bilder ausgewählt", "%1 pictures selected").arg(fotos.gewaehltZahl)) : offen !== "" ? offen.replace(/\/[^\/]*\.[A-Za-z0-9]{2,5}$/, "").replace(/^.*\//, "") : seite.startsWith("album:") ? seite.slice(6) : seite.startsWith("ordner:") ? seite.slice(7) : Sprache.t(...(seitenNamen[seite] ?? seitenNamen.mediathek))
        // Beim Ansehen eines Bildes gehört ihm das ganze Fenster.
        leisteAus: fotos.betrachtet
        werkzeugleiste: !fotos.betrachtet
        menues: [
            { id: "ablage", punkte: [
                    { id: "album", de: "Neues Album …", en: "New Album …" },
                    { id: "ordner", de: "Bilderordner wählen …", en: "Choose Pictures Folder …" }] },
            { id: "darstellung", punkte: [
                    { id: "jahre", de: "Jahre", en: "Years", haken: fotos.gliederung === "jahre" },
                    { id: "monate", de: "Monate", en: "Months", haken: fotos.gliederung === "monate" },
                    { id: "tage", de: "Tage", en: "Days", haken: fotos.gliederung === "tage" },
                    { strich: true },
                    { id: "neu", de: "Neueste zuerst", en: "Newest First", haken: fotos.sortierung !== "alt" },
                    { id: "alt", de: "Älteste zuerst", en: "Oldest First", haken: fotos.sortierung === "alt" },
                    { strich: true },
                    { id: "groesser", de: "Größere Vorschau", en: "Larger Previews", taste: "Strg++" },
                    { id: "kleiner", de: "Kleinere Vorschau", en: "Smaller Previews", taste: "Strg+-" },
                    { strich: true },
                    { id: "alle", de: "Alle auswählen", en: "Select All", taste: "Strg+A" }] }
        ]
        onMenuePunkt: id => {
            if (id === "album")
                fotos.neuesAlbum([]);
            else if (id === "ordner")
                fotos.ordnerWaehlen();
            else if (id === "jahre" || id === "monate" || id === "tage")
                Einstellungen.setze("fotos.gliederung", id);
            else if (id === "neu" || id === "alt")
                Einstellungen.setze("fotos.sortierung", id);
            else if (id === "groesser" && fotos.rasterGroesse < 300)
                fotos.rasterGroesse += 40;
            else if (id === "kleiner" && fotos.rasterGroesse > 100)
                fotos.rasterGroesse -= 40;
            else if (id === "alle")
                fotos.waehleAlle();
        }
        aktionen: [
            // Während etwas ausgewählt ist: was man mit der Auswahl tun kann
            Knopf {
                visible: fotos.waehlt
                enabled: fotos.gewaehltZahl > 0
                flach: true
                symbol: "favorite"
                Accessible.name: Sprache.t("Favorit umschalten (F)", "Toggle favourite (F)")
                onGedrueckt: fotos.favorit(fotos.gewaehlte())
            },
            Knopf {
                id: albumKnopf
                visible: fotos.waehlt
                enabled: fotos.gewaehltZahl > 0
                flach: true
                symbol: "photo_album"
                text: Sprache.t("Zu Album", "Add to album")
                onGedrueckt: {
                    const p = albumKnopf.mapToItem(fotos, 0, albumKnopf.height + 4);
                    fotos.albumMenue(fotos.gewaehlte(), p.x, p.y);
                }
            },
            Knopf {
                visible: fotos.waehlt && fotos.seite.startsWith("album:")
                enabled: fotos.gewaehltZahl > 0
                flach: true
                symbol: "remove_circle_outline"
                Accessible.name: Sprache.t("Aus diesem Album entfernen", "Remove from this album")
                onGedrueckt: {
                    fotos.sammlung.heraus(fotos.seite.slice(6), fotos.gewaehlte());
                    fotos.waehleNichts();
                }
            },
            Knopf {
                visible: fotos.waehlt
                enabled: fotos.gewaehltZahl > 0
                flach: true
                symbol: "delete"
                Accessible.name: Sprache.t("In den Papierkorb (Entf)", "Move to trash (Del)")
                onGedrueckt: fotos.wegwerfen(fotos.gewaehlte())
            },
            Knopf {
                visible: fotos.waehlt
                text: Sprache.t("Fertig", "Done")
                onGedrueckt: fotos.waehleNichts()
            },
            // Sonst: Gliederung, Größe, Auswählen
            Wahlleiste {
                visible: !fotos.waehlt && fotos.seite !== "duplikate" && fenster.width > 860
                anchors.verticalCenter: parent.verticalCenter
                werte: [["jahre", "Jahre", "Years"], ["monate", "Monate", "Months"], ["tage", "Tage", "Days"]]
                wert: fotos.gliederung
                onGewaehlt: w => Einstellungen.setze("fotos.gliederung", w)
            },
            Knopf {
                visible: !fotos.waehlt && fotos.seite === "duplikate" && fotos.duplikatZahl > 0
                symbol: "delete_sweep"
                text: Sprache.t("Alle entfernen (%1)", "Remove all (%1)").arg(fotos.duplikatZahl)
                onGedrueckt: fotos.raeumeAlle()
            },
            Knopf {
                visible: !fotos.waehlt
                flach: true
                symbol: "zoom_out"
                Accessible.name: Sprache.t("Kleinere Vorschau", "Smaller previews")
                enabled: fotos.rasterGroesse > 100
                onGedrueckt: fotos.rasterGroesse -= 40
            },
            Knopf {
                visible: !fotos.waehlt
                flach: true
                symbol: "zoom_in"
                Accessible.name: Sprache.t("Größere Vorschau", "Larger previews")
                enabled: fotos.rasterGroesse < 300
                onGedrueckt: fotos.rasterGroesse += 40
            },
            Knopf {
                visible: !fotos.waehlt
                flach: true
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu einlesen", "Reload")
                onGedrueckt: fotos.seite === "duplikate" ? fotos.sucheDuplikate() : fotos.lies()
            },
            Knopf {
                visible: !fotos.waehlt && fotos.alle.length > 0
                text: Sprache.t("Auswählen", "Select")
                onGedrueckt: fotos.waehlModus = true
            }
        ]
        // Enter in der Suche geht ins Raster, zum ersten Treffer
        Connections {
            target: fenster.suchfeld
            function onAngenommen() {
                fotos.insRaster();
            }
        }
        onGerufen: arg => {
            if (arg !== "")
                offen = arg;
        }
        Fotos {
            id: fotos
            anchors.fill: parent
            argument: fenster.offen
            seite: fenster.seite
            suche: fenster.suchText
            onSucheLeeren: fenster.suchText = ""
            onSucheGewuenscht: if (fenster.suche)
                fenster.suchfeld.feld.forceActiveFocus()
            knopfBreite: fenster.knoepfeBreite
            onSeiteWechseln: s => {
                fenster.offen = "";
                fenster.seite = s;
            }
        }
    }
}
