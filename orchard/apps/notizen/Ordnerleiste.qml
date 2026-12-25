import QtQuick
import qs.dienste
import qs.bausteine

// Linke Leiste der Notizen: Alle Notizen, Ordner (mit Unterordnern eingerückt) und Schlagwörter.
Flickable {
    id: wurzel

    property var alle: []
    property var ordnerListe: []
    property string filter: ""
    property string schlagwort: ""
    signal waehleOrdner(string o)
    signal waehleSchlagwort(string s)
    signal neuerOrdner
    signal ordnerMenue(string o, real x, real y)
    property bool papierkorbAn: false
    signal waehlePapierkorb

    // Anzahl je Ordner (mit Unterordnern) und je Schlagwort
    readonly property var zahlen: {
        const o = {}, s = {};
        for (const n of alle) {
            let teile = n.ordner ? n.ordner.split("/") : [];
            for (let i = 1; i <= teile.length; i++) {
                const k = teile.slice(0, i).join("/");
                o[k] = (o[k] ?? 0) + 1;
            }
            for (const t of n.tags ?? [])
                s[t] = (s[t] ?? 0) + 1;
        }
        return { ordner: o, tags: s };
    }
    readonly property var schlagwoerter: Object.keys(zahlen.tags).sort((a, b) => zahlen.tags[b] - zahlen.tags[a] || a.localeCompare(b)).slice(0, 40)

    clip: true
    contentHeight: spalte.height + 20
    boundsBehavior: Flickable.StopAtBounds

    component Kopf: Item {
        id: kopf
        property string text: ""
        property bool plus: false
        signal plusGedrueckt
        width: spalte.width
        height: 34
        Schrift {
            x: 10
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            text: kopf.text
            leise: true
            groesse: Optik.klein
            font.weight: Font.DemiBold
        }
        Knopf {
            visible: kopf.plus
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 28
            height: 28
            flach: true
            symbol: "create_new_folder"
            symbolGroesse: 16
            Accessible.name: Sprache.t("Neuer Ordner", "New folder")
            onGedrueckt: kopf.plusGedrueckt()
        }
    }

    Column {
        id: spalte
        x: 10
        width: parent.width - 20
        spacing: 2
        LeistenZeile {
            width: spalte.width
            symbol: "sticky_note_2"
            text: Sprache.t("Alle Notizen", "All notes")
            zusatz: String(wurzel.alle.length)
            an: wurzel.filter === "" && wurzel.schlagwort === "" && !wurzel.papierkorbAn
            onGewaehlt: wurzel.waehleOrdner("")
        }
        Kopf {
            text: Sprache.t("Ordner", "Folders")
            plus: true
            onPlusGedrueckt: wurzel.neuerOrdner()
        }
        Repeater {
            model: wurzel.ordnerListe
            LeistenZeile {
                required property string modelData
                readonly property int tiefe: modelData.split("/").length - 1
                x: tiefe * 14
                width: spalte.width - x
                symbol: "folder"
                text: modelData.split("/").pop()
                zusatz: String(wurzel.zahlen.ordner[modelData] ?? 0)
                an: wurzel.filter === modelData && wurzel.schlagwort === "" && !wurzel.papierkorbAn
                onGewaehlt: wurzel.waehleOrdner(modelData)
                onRechts: (x, y) => {
                    const p = mapToItem(wurzel, x, y);
                    wurzel.ordnerMenue(modelData, p.x, p.y);
                }
            }
        }
        Schrift {
            visible: wurzel.ordnerListe.length === 0
            x: 10
            width: spalte.width - 20
            text: Sprache.t("Noch keine Ordner", "No folders yet")
            leise: true
            groesse: Optik.klein
            height: 28
        }
        Kopf {
            visible: wurzel.schlagwoerter.length > 0
            text: Sprache.t("Schlagwörter", "Tags")
        }
        Repeater {
            model: wurzel.schlagwoerter
            LeistenZeile {
                required property string modelData
                width: spalte.width
                symbol: "tag"
                text: modelData
                zusatz: String(wurzel.zahlen.tags[modelData] ?? 0)
                an: wurzel.schlagwort === modelData && !wurzel.papierkorbAn
                onGewaehlt: wurzel.waehleSchlagwort(wurzel.schlagwort === modelData ? "" : modelData)
            }
        }
        Item {
            width: 1
            height: 10
        }
        LeistenZeile {
            width: spalte.width
            symbol: "delete"
            text: Sprache.t("Zuletzt gelöscht", "Recently deleted")
            an: wurzel.papierkorbAn
            onGewaehlt: wurzel.waehlePapierkorb()
        }
    }
}
