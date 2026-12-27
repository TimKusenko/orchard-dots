//@ pragma UseQApplication
//@ pragma AppId orchard-kamera
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.kamera

// Kamera: Webcam-Vorschau, Fotos und Videos. Das Bild gehört dem ganzen Fenster.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Kamera", "Camera")
        einstellungsSeite: "kamera"
        implicitWidth: 960
        implicitHeight: 660
        minimumSize: Qt.size(520, 420)
        werkzeugleiste: false
        knoepfeMitte: 28
        menues: [
            { id: "ablage", punkte: [
                    { id: "ausloesen", de: kamera.modus === "video" ? (kamera.nimmtAuf ? "Aufnahme beenden" : "Aufnahme starten") : "Foto aufnehmen", en: kamera.modus === "video" ? (kamera.nimmtAuf ? "Stop Recording" : "Start Recording") : "Take Photo", taste: "Leertaste" },
                    { id: "letzte", de: "Letzte Aufnahme öffnen", en: "Open Last Capture", aus: kamera.letzte === "" },
                    { id: "fotos", de: "Fotos öffnen", en: "Open Photos" }] },
            { id: "darstellung", punkte: [
                    { id: "modus.foto", de: "Foto", en: "Photo", taste: "F", haken: kamera.modus === "foto" },
                    { id: "modus.video", de: "Video", en: "Video", taste: "V", haken: kamera.modus === "video" },
                    { strich: true },
                    { id: "spiegeln", de: "Spiegeln", en: "Mirror", haken: Einstellungen.wert("kamera.spiegeln", true) === true },
                    { id: "raster", de: "Raster", en: "Grid", haken: Einstellungen.wert("kamera.raster", false) === true },
                    { id: "filter", de: "Filter", en: "Filters", haken: kamera.filterOffen }] }
        ]
        onMenuePunkt: id => {
            if (id === "ausloesen")
                kamera.ausloesen();
            else if (id === "letzte")
                kamera.zeigeLetzte();
            else if (id === "fotos")
                Quickshell.execDetached(["orchard-app", "fotos", kamera.fotoOrdner]);
            else if (id.startsWith("modus.") && !kamera.nimmtAuf)
                kamera.modus = id.slice(6);
            else if (id === "spiegeln")
                Einstellungen.setze("kamera.spiegeln", !Einstellungen.wert("kamera.spiegeln", true));
            else if (id === "raster")
                Einstellungen.setze("kamera.raster", !Einstellungen.wert("kamera.raster", false));
            else if (id === "filter")
                kamera.filterOffen = !kamera.filterOffen;
        }
        Kamera {
            id: kamera
            anchors.fill: parent
            linksFrei: fenster.knoepfeBreite
        }
    }
}
