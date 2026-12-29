//@ pragma UseQApplication
//@ pragma AppId orchard-kamera
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.kamera

// Kamera: Webcam-Vorschau, Fotos, Serien und Videos. Das Bild gehört dem ganzen Fenster.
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
                    { id: "ausloesen", de: kamera.modus === "video" ? (kamera.nimmtAuf ? "Aufnahme beenden" : "Aufnahme starten") : kamera.modus === "serie" ? "Serie aufnehmen" : "Foto aufnehmen", en: kamera.modus === "video" ? (kamera.nimmtAuf ? "Stop Recording" : "Start Recording") : kamera.modus === "serie" ? "Take Burst" : "Take Photo", taste: "Leertaste", aus: !kamera.bereit },
                    { id: "pause", de: kamera.pausiert ? "Aufnahme fortsetzen" : "Aufnahme pausieren", en: kamera.pausiert ? "Resume Recording" : "Pause Recording", taste: "P", aus: !kamera.nimmtAuf },
                    { strich: true },
                    { id: "letzte", de: "Letzte Aufnahme öffnen", en: "Open Last Capture", aus: kamera.letzte === "" },
                    { id: "streifen", de: "Letzte Aufnahmen zeigen", en: "Show Recent Captures", haken: kamera.klappe === "streifen", aus: kamera.letzte === "" || !kamera.bereit },
                    { id: "loeschen", de: "Letzte Aufnahme in den Papierkorb", en: "Move Last Capture to Trash", aus: kamera.letzte === "" },
                    { id: "fotos", de: "Fotos öffnen", en: "Open Photos" }] },
            { id: "darstellung", punkte: [
                    { id: "modus.foto", de: "Foto", en: "Photo", taste: "F", haken: kamera.modus === "foto" },
                    { id: "modus.serie", de: "Serie", en: "Burst", taste: "S", haken: kamera.modus === "serie" },
                    { id: "modus.video", de: "Video", en: "Video", taste: "V", haken: kamera.modus === "video" },
                    { strich: true },
                    { id: "selbstausloeser", de: "Selbstauslöser: " + (kamera.ausloeser > 0 ? kamera.ausloeser + " s" : "aus"), en: "Self-timer: " + (kamera.ausloeser > 0 ? kamera.ausloeser + " s" : "off"), taste: "T" },
                    { id: "spiegeln", de: "Spiegeln", en: "Mirror", taste: "M", haken: kamera.spiegeln },
                    { id: "raster", de: "Raster", en: "Grid", taste: "G", haken: kamera.raster },
                    { id: "filter", de: "Filter", en: "Filters", taste: "L", haken: kamera.klappe === "filter", aus: !kamera.bildModus },
                    { id: "helligkeit", de: "Helligkeit …", en: "Brightness …", taste: "H", aus: !kamera.bildModus }] }
        ]
        onMenuePunkt: id => {
            if (id === "ausloesen")
                kamera.ausloesen();
            else if (id === "pause")
                kamera.pause();
            else if (id === "letzte")
                kamera.zeigeLetzte();
            else if (id === "streifen")
                kamera.schalteKlappe("streifen");
            else if (id === "loeschen")
                kamera.loesche(kamera.letzte);
            else if (id === "fotos")
                Quickshell.execDetached(["orchard-app", "fotos", kamera.fotoOrdner]);
            else if (id.startsWith("modus."))
                kamera.setzeModus(id.slice(6));
            else if (id === "selbstausloeser")
                Einstellungen.setze("kamera.selbstausloeser", kamera.ausloeser === 0 ? 3 : kamera.ausloeser === 3 ? 10 : 0);
            else if (id === "spiegeln")
                Einstellungen.setze("kamera.spiegeln", !kamera.spiegeln);
            else if (id === "raster")
                Einstellungen.setze("kamera.raster", !kamera.raster);
            else if (id === "filter")
                kamera.schalteKlappe("filter");
            else if (id === "helligkeit")
                kamera.schalteFeld("helligkeit");
        }
        Kamera {
            id: kamera
            anchors.fill: parent
            linksFrei: fenster.knoepfeBreite
        }
    }
}
