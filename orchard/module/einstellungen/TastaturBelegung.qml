import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Tastatur: Belegungen (xkb) mit Variante, Reihenfolge und Hinzufügen per Suche.
// Leer heißt: wie das System (localectl). Mehrere Belegungen wechseln mit Alt+Umschalt.
ColumnLayout {
    id: wurzel

    readonly property var liste: Einstellungen.wert("tastatur.belegungen", []) ?? []
    property var alle: [] // [{ id, name }]
    property var varianten: [] // [{ id, belegung, name }]
    property bool sucht: false
    spacing: 4

    Process {
        running: true
        command: ["orchard-system", "tastaturen"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    wurzel.alle = d.belegungen ?? [];
                    wurzel.varianten = d.varianten ?? [];
                } catch (e) {}
            }
        }
    }
    function name(b, v) {
        const x = (v ? varianten.find(z => z.id === v && z.belegung === b) : alle.find(z => z.id === b));
        return x ? x.name : (b + (v ? " (" + v + ")" : ""));
    }
    function speichere(l) {
        Einstellungen.setze("tastatur.belegungen", l);
    }

    Zeile {
        visible: wurzel.liste.length === 0
        symbol: "keyboard"
        an: true
        titel: Sprache.t("Wie das System", "Same as the system")
        zeile: Sprache.t("Die Belegung aus der Einrichtung. Füge eine hinzu, um sie hier festzulegen.", "The layout from the installation. Add one to set it here.")
    }
    Repeater {
        model: wurzel.liste
        Zeile {
            id: zeile
            required property var modelData
            required property int index
            symbol: "keyboard"
            an: index === 0
            titel: wurzel.name(modelData.belegung, modelData.variante)
            zeile: index === 0 ? Sprache.t("Beim Start aktiv", "Active at start") : Sprache.t("Wechseln mit Alt+Umschalt", "Switch with Alt+Shift")
            Knopf {
                flach: true
                symbol: "arrow_upward"
                visible: zeile.index > 0
                Accessible.name: Sprache.t("Nach oben", "Move up")
                onGedrueckt: {
                    const l = wurzel.liste.slice();
                    [l[zeile.index - 1], l[zeile.index]] = [l[zeile.index], l[zeile.index - 1]];
                    wurzel.speichere(l);
                }
            }
            Knopf {
                flach: true
                symbol: "close"
                Accessible.name: Sprache.t("Entfernen", "Remove")
                onGedrueckt: wurzel.speichere(wurzel.liste.filter((_, i) => i !== zeile.index))
            }
        }
    }
    RowLayout {
        Layout.leftMargin: 44
        spacing: 8
        Knopf {
            visible: wurzel.liste.length < 4
            symbol: wurzel.sucht ? "expand_less" : "add"
            text: Sprache.t("Belegung hinzufügen", "Add layout")
            onGedrueckt: {
                wurzel.sucht = !wurzel.sucht;
                if (wurzel.sucht)
                    Qt.callLater(() => feld.feld.forceActiveFocus());
            }
        }
        Knopf {
            visible: wurzel.liste.length > 0
            text: Sprache.t("Wie das System", "Same as the system")
            onGedrueckt: wurzel.speichere([])
        }
    }
    ColumnLayout {
        visible: wurzel.sucht
        Layout.fillWidth: true
        Layout.leftMargin: 44
        spacing: 2
        Suchfeld {
            id: feld
            Layout.fillWidth: true
            hinweis: Sprache.t("Sprache oder Land, z. B. Deutsch, German, de", "Language or country, e.g. German, de")
        }
        Repeater {
            // Treffer aus Belegungen und Varianten; deutsche Suchwörter für die häufigsten.
            model: {
                const q = feld.text.trim().toLowerCase();
                if (q === "")
                    return wurzel.alle.filter(b => ["de", "us", "gb", "ch", "at", "fr"].indexOf(b.id) >= 0).map(b => ({ belegung: b.id, variante: "", name: b.name }));
                const de = { deutsch: "de", englisch: "us", schweiz: "ch", österreich: "at", französisch: "fr", spanisch: "es", italienisch: "it", russisch: "ru", türkisch: "tr", polnisch: "pl" };
                const kurz = Object.keys(de).filter(k => k.startsWith(q)).map(k => de[k]);
                const r = wurzel.alle.filter(b => b.id === q || kurz.indexOf(b.id) >= 0 || b.name.toLowerCase().indexOf(q) >= 0).map(b => ({ belegung: b.id, variante: "", name: b.name }));
                const v = wurzel.varianten.filter(x => x.name.toLowerCase().indexOf(q) >= 0 || kurz.indexOf(x.belegung) >= 0).map(x => ({ belegung: x.belegung, variante: x.id, name: x.name }));
                return r.concat(v).slice(0, 14);
            }
            Zeile {
                required property var modelData
                klickbar: true
                titel: modelData.name
                zeile: modelData.belegung + (modelData.variante ? " · " + modelData.variante : "")
                onGewaehlt: {
                    if (!wurzel.liste.some(x => x.belegung === modelData.belegung && (x.variante ?? "") === modelData.variante))
                        wurzel.speichere(wurzel.liste.concat([{ belegung: modelData.belegung, variante: modelData.variante }]));
                    wurzel.sucht = false;
                    feld.text = "";
                }
            }
        }
    }
}
