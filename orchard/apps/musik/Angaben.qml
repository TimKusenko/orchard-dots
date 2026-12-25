import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// „Angaben“ in „Läuft gerade“: wer den Titel geschrieben und produziert hat, Album, Jahr, Format –
// bei Musik aus dem Netz aus MusicBrainz – und darunter ähnliche Künstler.
Flickable {
    id: wurzel

    readonly property var t: Bibliothek.titel
    readonly property string kennung: t?.id ?? ""
    readonly property bool netz: (t?.quelle ?? "") === "netz"
    property var g: ({})
    property var kuenstler: null
    property bool sucht: false

    function lade() {
        g = {};
        kuenstler = null;
        if (kennung === "" || kennung.startsWith("radio:"))
            return;
        const k = kennung;
        if (netz) {
            sucht = true;
            Bibliothek.rufe("angaben", { id: k }, o => {
                if (!wurzel || k !== wurzel.kennung)
                    return;
                wurzel.sucht = false;
                if (o.fehler === undefined)
                    wurzel.g = o;
            });
        }
        const kid = t?.kuenstler_id ?? "";
        if (kid !== "")
            Bibliothek.rufe("kuenstler", { id: kid }, o => {
                if (wurzel && k === wurzel.kennung && o.fehler === undefined)
                    wurzel.kuenstler = o;
            });
    }
    onKennungChanged: lade()
    Component.onCompleted: lade()

    readonly property var zeilen: {
        const t = wurzel.t, g = wurzel.g;
        if (!t)
            return [];
        const z = [];
        z.push([Sprache.t("Künstler", "Artist"), t.kuenstler ?? ""]);
        if (t.album)
            z.push([Sprache.t("Album", "Album"), t.album]);
        const jahr = g.erschienen ? String(g.erschienen).slice(0, 4) : (t.jahr || "");
        if (jahr)
            z.push([Sprache.t("Jahr", "Year"), String(jahr)]);
        for (const [k, de, en] of [["songwriter", "Songwriter", "Songwriters"], ["komponist", "Komposition", "Composers"], ["texter", "Text", "Lyrics"], ["produzent", "Produktion", "Producers"], ["arrangeur", "Arrangement", "Arrangement"], ["mischung", "Mischung", "Mixing"], ["mastering", "Mastering", "Mastering"]])
            if ((g[k] ?? []).length)
                z.push([Sprache.t(de, en), g[k].join(", ")]);
        if (wurzel.netz)
            z.push([Sprache.t("Quelle", "Source"), Sprache.t("Ton: YouTube · Angaben: Katalog, MusicBrainz", "Audio: YouTube · Details: catalogue, MusicBrainz")]);
        else if (t.endung)
            z.push([Sprache.t("Format", "Format"), String(t.endung).toUpperCase() + (t.bitrate ? " · " + t.bitrate + " kbit/s" : "")]);
        return z.filter(x => x[1] !== "");
    }

    clip: true
    contentHeight: spalte.height + 30
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    Column {
        id: spalte
        width: wurzel.width - 12
        spacing: 12

        Repeater {
            model: wurzel.zeilen
            Column {
                required property var modelData
                width: spalte.width
                spacing: 2
                Schrift {
                    text: parent.modelData[0]
                    leise: true
                    groesse: Optik.klein
                }
                Schrift {
                    width: parent.width
                    text: parent.modelData[1]
                    groesse: Optik.gross + 1
                    font.weight: Font.Medium
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                }
            }
        }
        Sucht {
            visible: wurzel.sucht
            text: Sprache.t("Angaben werden gesucht …", "Looking up details …")
        }
        Item {
            width: 1
            height: 6
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Ähnliche Künstler", "Similar artists")
            alben: wurzel.kuenstler?.aehnlich ?? []
            art: "kuenstler"
            kachel: 96
        }
        Knopf {
            visible: (wurzel.t?.kuenstler_id ?? "") !== ""
            height: 34
            symbol: "person"
            text: Sprache.t("Mehr von %1", "More by %1").arg(wurzel.t?.kuenstler ?? "")
            onGedrueckt: Ansicht.oeffne("kuenstler", wurzel.t.kuenstler_id)
        }
    }
}
