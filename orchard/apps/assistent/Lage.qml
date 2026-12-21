import QtQuick
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Zustand der eigenen Geräte nach festen Regeln, ohne KI. Liest nur, was der Wächter der Infrastruktur geschrieben hat.
Item {
    id: wurzel

    property var lage: null
    readonly property var auffaellig: (lage?.geraete ?? []).filter(g => g.warnungen.length > 0 || g.fehler !== "" || !g.bereit)
    signal frage(string text)

    function lade() {
        ruf.rufe(["orchard-ki", "lage"]);
    }
    function alter(s) {
        return s === null || s === undefined ? Sprache.t("unbekannt", "unknown") : s < 120 ? Sprache.t("gerade eben", "just now") : s < 7200 ? Sprache.t("vor %1 Minuten", "%1 minutes ago").arg(Math.round(s / 60)) : s < 172800 ? Sprache.t("vor %1 Stunden", "%1 hours ago").arg(Math.round(s / 3600)) : Sprache.t("vor %1 Tagen", "%1 days ago").arg(Math.round(s / 86400));
    }
    function beschreibe(g) {
        const l = g.warnungen.slice();
        if (g.fehler !== "")
            l.unshift(g.fehler);
        if (l.length === 0 && !g.bereit)
            l.push(Sprache.t("Nicht erreichbar", "Not reachable"));
        return l;
    }
    Component.onCompleted: lade()

    Ruf {
        id: ruf
        onZeile: o => wurzel.lage = o.lage
    }
    // Kein Abfragen im Takt: neu gelesen wird nur, wenn sich die Datei ändert.
    FileView {
        path: Einstellungen.zustandOrdner + "/infrastruktur.json"
        watchChanges: true
        preload: false
        printErrors: false
        onFileChanged: wurzel.lade()
    }

    Schrift {
        // Der Titel steht in der Werkzeugleiste des Fensters.
        id: kopf
        x: 24
        y: 0
        height: 0
        visible: false
        text: Sprache.t("Lage", "Status")
        groesse: Optik.gross + 9
        font.weight: Font.Bold
    }
    Schrift {
        id: zeit
        anchors {
            left: kopf.left
            top: kopf.bottom
            topMargin: 4
        }
        visible: (wurzel.lage?.geraete.length ?? 0) > 0
        leise: true
        text: Sprache.t("Gemessen ", "Measured ") + wurzel.alter(wurzel.lage?.alter) + Sprache.t(", ohne KI", ", without AI")
    }
    Row {
        anchors {
            right: parent.right
            rightMargin: 24
            top: parent.top
        }
        spacing: 8
        Knopf {
            symbol: "refresh"
            Accessible.name: Sprache.t("Neu laden", "Reload")
            onGedrueckt: wurzel.lade()
        }
        Knopf {
            visible: wurzel.auffaellig.length > 0
            symbol: "forum"
            text: Sprache.t("Assistent fragen", "Ask the assistant")
            aktiv: true
            onGedrueckt: wurzel.frage(Sprache.t("Auf meinen Geräten gibt es diese Warnungen. Was bedeuten sie, und was sollte ich zuerst prüfen?", "My devices show these warnings. What do they mean, and what should I check first?") + "\n\n" + wurzel.auffaellig.map(g => "- " + g.name + (g.art !== "" ? " (" + g.art + ")" : "") + ": " + wurzel.beschreibe(g).join("; ")).join("\n"))
        }
    }
    ListView {
        id: liste
        anchors {
            top: zeit.bottom
            topMargin: 18
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 24
        }
        spacing: 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // Auffälliges zuerst
        model: wurzel.auffaellig.concat((wurzel.lage?.geraete ?? []).filter(g => !wurzel.auffaellig.includes(g)))
        delegate: Karte {
            id: karte
            required property var modelData
            readonly property var meldungen: wurzel.beschreibe(modelData)
            width: ListView.view.width
            height: spalte.implicitHeight + 24
            Symbol {
                x: 14
                y: 12
                name: karte.meldungen.length === 0 ? "check_circle" : karte.modelData.bereit ? "warning" : "error"
                groesse: 20
                color: karte.meldungen.length === 0 ? Optik.gut : Optik.warnung
            }
            Column {
                id: spalte
                x: 46
                y: 12
                width: parent.width - 60
                spacing: 4
                Schrift {
                    width: parent.width
                    text: karte.modelData.name + (karte.modelData.art !== "" ? "  ·  " + karte.modelData.art : "")
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: karte.meldungen
                    Schrift {
                        required property string modelData
                        width: spalte.width
                        text: modelData
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        leise: true
                    }
                }
            }
        }
    }
    Schrift {
        anchors.centerIn: liste
        width: Math.min(420, liste.width)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        visible: wurzel.lage !== null && liste.count === 0
        leise: true
        text: Sprache.t("Hier erscheinen Warnungen deiner Server und Geräte, sobald die Infrastruktur eingerichtet ist.", "Warnings from your servers and devices appear here once the infrastructure is set up.")
    }
}
