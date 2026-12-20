import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Womit soll der Assistent antworten? Jeder Weg ist eine Karte, die sich aufklappt.
// Verbunden wird erst auf Knopfdruck, gesendet erst, wenn ein Anbieter gewählt ist.
Flickable {
    id: wurzel

    required property var leitung
    property bool wartet: false // im Feld steht schon eine Frage
    property string auf: ""
    readonly property string gewaehlt: Ki.gewaehlt
    signal fertig

    readonly property var wege: {
        const l = leitung.anbieter.filter(a => a.art !== "claude" && a.art !== "codex" || a.vorhanden);
        const eigene = l.filter(a => a.art === "eigen");
        return l.filter(a => a.art === "ollama").concat(eigene, [{ id: "neu", art: "neu", name: Sprache.t("Eigener Server", "Your own server"), lokal: true }], l.filter(a => a.art !== "ollama" && a.art !== "eigen"));
    }

    contentHeight: spalte.implicitHeight + 24
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    Column {
        id: spalte
        y: 14
        width: parent.width
        spacing: 8
        Schrift {
            width: parent.width
            text: Sprache.t("Womit soll er antworten?", "What should answer?")
            groesse: Optik.gross + 6
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            bottomPadding: 6
            text: wurzel.wartet && !Ki.bereit ? Sprache.t("Deine Frage bleibt unten stehen. Sie geht erst weg, wenn du hier gewählt hast und dann auf Senden drückst.", "Your question stays below. It only leaves once you have chosen here and then press send.") : Ki.bereit ? Sprache.t("Hier wechselst du den Anbieter. Die Knöpfe unten antworten auch ohne KI.", "Switch the provider here. The buttons below answer without AI, too.") : Sprache.t("Bis du hier wählst, wird nichts gesendet. Die Knöpfe unten antworten auch ohne KI.", "Nothing is sent until you choose here. The buttons below answer without AI, too.")
        }
        Repeater {
            model: wurzel.wege.map(w => w.id)
            Weg {
                required property string modelData
                width: spalte.width
                a: wurzel.wege.find(w => w.id === modelData) ?? ({})
                leitung: wurzel.leitung
                offen: wurzel.auf === modelData
                gewaehlt: wurzel.gewaehlt === modelData
                // Die aufgeklappte Karte rückt ganz ins Bild.
                onHeightChanged: if (offen && mapToItem(wurzel, 0, height).y > wurzel.height)
                    wurzel.contentY += Math.min(mapToItem(wurzel, 0, height).y - wurzel.height + 8, mapToItem(wurzel, 0, 0).y)
                onUm: wurzel.auf = offen ? "" : modelData
                onAngelegt: id => wurzel.auf = id
                onFertig: wurzel.fertig()
            }
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            topPadding: 4
            groesse: Optik.klein
            text: Sprache.t("Adressen ändern, Tunnel und Ordner: im Assistenten als App. Soll er auf dem Computer etwas tun, fragt er dort vor jedem Schritt.", "Change addresses, tunnels and folders in the assistant app. If it should do something on the computer, it asks there before every step.")
        }
    }
}
