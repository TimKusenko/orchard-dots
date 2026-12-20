import QtQuick
import qs.dienste
import qs.bausteine

// Rückfragen des Helfers. Hier wird nur eine beantwortet: ob ein bisher lokales Gespräch in die Cloud darf.
// Alles andere gehört in die App und wird hier abgelehnt.
Karte {
    id: wurzel

    property var leitung: null
    readonly property var f: leitung?.frage ?? null
    readonly property bool erlaubt: f !== null && f.werkzeug === "verlauf_senden"
    onFChanged: if (f !== null && f.werkzeug !== "verlauf_senden")
        Qt.callLater(leitung.antworte, f.id, false)

    visible: erlaubt
    height: spalte.implicitHeight + 28
    Column {
        id: spalte
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 8
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            font.weight: Font.DemiBold
            text: Sprache.t("Dieses Gespräch an die Cloud senden?", "Send this conversation to the cloud?")
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            text: Sprache.t("Bisher blieb es lokal. Es enthält %1 Nachrichten und geht als Ganzes an %2.", "So far it stayed local. It contains %1 messages and goes to %2 as a whole.").arg(wurzel.f?.anzahl ?? 0).arg(wurzel.f?.name ?? "")
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Nicht senden", "Do not send")
                onGedrueckt: wurzel.leitung.antworte(wurzel.f.id, false)
            }
            Knopf {
                text: Sprache.t("Senden", "Send")
                aktiv: true
                onGedrueckt: wurzel.leitung.antworte(wurzel.f.id, true)
            }
        }
    }
}
