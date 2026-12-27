import QtQuick
import qs.dienste
import qs.bausteine

// Kalender oder Liste bearbeiten: Name, Farbe, exportieren, löschen (bei Konten: Konto entfernen).
Blatt {
    id: wurzel

    required property var kal
    property var k: null
    property bool neu: false
    property bool liste: false
    property string farbe: "#3b82f6"
    readonly property var farben: ["#ef4444", "#f97316", "#f59e0b", "#eab308", "#22c55e", "#14b8a6", "#3b82f6", "#6366f1", "#a855f7", "#ec4899", "#8b5e3c", "#64748b"]

    titel: neu ? (liste ? Sprache.t("Neue Liste", "New list") : Sprache.t("Neuer Kalender", "New calendar")) : (k?.termine ? Sprache.t("Kalender", "Calendar") : Sprache.t("Liste", "List"))
    breite: 420
    function zeige(kalender, istNeu, istListe) {
        k = kalender;
        neu = istNeu;
        liste = istListe;
        name.text = kalender?.name ?? "";
        farbe = kalender?.farbe ?? farben[Math.floor(Math.random() * farben.length)];
        auf();
        name.eingabe.forceActiveFocus();
        name.eingabe.selectAll();
    }
    function speichern() {
        if (name.text.trim() === "")
            return;
        zu();
        if (neu)
            kal.ruf("kalender_neu", { name: name.text.trim(), farbe: farbe, art: liste ? "aufgaben" : "termine" });
        else
            kal.ruf("kalender_aendere", { id: k.id, name: name.text.trim(), farbe: farbe });
    }

    Feld {
        id: name
        width: parent.width
        hinweis: Sprache.t("Name", "Name")
        onFertig: if (activeFocus) wurzel.speichern()
    }
    Flow {
        width: parent.width
        spacing: 8
        Repeater {
            model: wurzel.farben
            Rectangle {
                required property string modelData
                width: 28
                height: 28
                radius: 14
                color: modelData
                border.width: wurzel.farbe.toLowerCase() === modelData ? 3 : 0
                border.color: Optik.text
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.farbe = parent.modelData
                }
            }
        }
    }
    Schrift {
        visible: !wurzel.neu && (wurzel.k?.konto ?? "") !== ""
        width: parent.width
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Gehört zum Konto „" + (wurzel.k?.kontoName ?? "") + "“. Name und Farbe gelten nur hier.", "Belongs to the account “" + (wurzel.k?.kontoName ?? "") + "”. Name and colour apply only here.")
    }
    Row {
        visible: !wurzel.neu
        spacing: 8
        Knopf {
            visible: wurzel.k?.termine ?? false
            symbol: "ios_share"
            text: Sprache.t("Exportieren (.ics)", "Export (.ics)")
            onGedrueckt: {
                wurzel.zu();
                wurzel.kal.exportiere(wurzel.k);
            }
        }
        Knopf {
            symbol: (wurzel.k?.konto ?? "") !== "" ? "link_off" : "delete"
            text: (wurzel.k?.konto ?? "") !== "" ? Sprache.t("Konto entfernen", "Remove account") : Sprache.t("Löschen", "Delete")
            onGedrueckt: {
                wurzel.zu();
                wurzel.kal.loescheKalender(wurzel.k);
            }
        }
    }
    knoepfe: [
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            aktiv: true
            text: wurzel.neu ? Sprache.t("Anlegen", "Create") : Sprache.t("Sichern", "Save")
            onGedrueckt: wurzel.speichern()
        }
    ]
}
