import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Unterordner auswählen, die auch ohne Netz da sein sollen.
Blatt {
    id: wurzel

    property var o: ({})
    property string ort: ""
    property var unterordner: []
    property var gewaehlt: []
    property bool automatisch: true
    property bool laedt: false
    signal fertig

    function oeffne(ordner) {
        o = ordner;
        gewaehlt = ordner.offline ?? [];
        automatisch = ordner.auto !== false;
        auf();
        gehe("");
    }
    function gehe(p) {
        ort = p;
        unterordner = [];
        laedt = true;
        fehler = "";
        Infra.tue(["ordner-inhalt", o.id, p], null, (ok, l, m) => {
            if (ort !== p)
                return;
            laedt = false;
            if (ok)
                unterordner = l;
            else
                fehler = m;
        });
    }
    function um(p) {
        gewaehlt = gewaehlt.indexOf(p) >= 0 ? gewaehlt.filter(x => x !== p) : gewaehlt.filter(x => !x.startsWith(p + "/")).concat([p]);
    }
    titel: Sprache.t("Offline verfügbar", "Available offline")
    zusatz: o.name ?? ""

    Hinweis {
        text: Sprache.t("Die gewählten Ordner werden vom Netzspeicher auf den Laptop kopiert, nie zurück. Was du in der Kopie änderst, kommt nicht auf den Netzspeicher und wird beim nächsten Auffrischen ersetzt. Ersetztes und Fehlendes bleibt in ~/Netz-Offline/.aufbewahrt liegen.", "The chosen folders are copied from the storage to the laptop, never back. Changes you make in the copy do not reach the storage and are replaced on the next refresh. Replaced and missing files stay in ~/Netz-Offline/.aufbewahrt.")
    }
    Flow {
        Layout.fillWidth: true
        visible: wurzel.gewaehlt.length > 0
        spacing: 6
        Repeater {
            model: wurzel.gewaehlt
            Knopf {
                required property string modelData
                symbol: "close"
                text: modelData
                aktiv: true
                onGedrueckt: wurzel.um(modelData)
            }
        }
    }
    RowLayout {
        Knopf {
            symbol: "arrow_upward"
            flach: true
            enabled: wurzel.ort !== ""
            Accessible.name: Sprache.t("Eine Ebene höher", "One level up")
            onGedrueckt: wurzel.gehe(wurzel.ort.split("/").slice(0, -1).join("/"))
        }
        Schrift {
            Layout.fillWidth: true
            text: (wurzel.o.name ?? "") + (wurzel.ort ? "/" + wurzel.ort : "")
            elide: Text.ElideMiddle
            font.weight: Font.DemiBold
        }
    }
    ListView {
        id: liste
        Layout.fillWidth: true
        Layout.preferredHeight: 220
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: wurzel.unterordner
        delegate: RowLayout {
            id: z
            required property var modelData
            readonly property string ueber: wurzel.gewaehlt.find(p => modelData.pfad.startsWith(p + "/")) ?? ""
            width: ListView.view.width - 12
            height: 36
            Knopf {
                Layout.preferredWidth: 36
                enabled: z.ueber === ""
                symbol: z.ueber !== "" || wurzel.gewaehlt.indexOf(z.modelData.pfad) >= 0 ? "check_box" : "check_box_outline_blank"
                flach: true
                Accessible.name: z.modelData.name
                onGedrueckt: wurzel.um(z.modelData.pfad)
            }
            Symbol {
                name: "folder"
                color: Optik.akzent
            }
            Schrift {
                Layout.fillWidth: true
                text: z.modelData.name
            }
            Knopf {
                symbol: "chevron_right"
                flach: true
                Accessible.name: z.modelData.name + Sprache.t(" öffnen", ": open")
                onGedrueckt: wurzel.gehe(z.modelData.pfad)
            }
        }
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.unterordner.length === 0 && wurzel.fehler === ""
            leise: true
            text: wurzel.laedt ? Sprache.t("Einen Moment …", "One moment …") : Sprache.t("Hier gibt es keine Unterordner.", "There are no subfolders here.")
        }
    }
    RowLayout {
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Von selbst auffrischen (höchstens alle 12 Stunden, am Netzteil)", "Refresh by itself (every 12 hours at most, on mains power)")
            wrapMode: Text.Wrap
        }
        Schalter {
            an: wurzel.automatisch
            name: Sprache.t("Von selbst auffrischen", "Refresh by itself")
            onUmgeschaltet: neu => wurzel.automatisch = neu
        }
    }
    fuss: [
        Item {
            Layout.fillWidth: true
        },
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            text: Sprache.t("Übernehmen", "Apply")
            aktiv: true
            onGedrueckt: Infra.tue(["ordner-speichere"], Object.assign({}, wurzel.o, { offline: wurzel.gewaehlt, auto: wurzel.automatisch }), (ok, l, m) => {
                if (!ok) {
                    wurzel.fehler = m;
                    return;
                }
                wurzel.zu();
                wurzel.fertig();
            })
        }
    ]
}
