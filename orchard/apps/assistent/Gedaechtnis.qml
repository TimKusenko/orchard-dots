import QtQuick
import qs.dienste
import qs.bausteine

// Einstellungen → Assistent → Gemerktes: was der Assistent über dich weiß (selbst gelernt oder auf Wunsch), änderbar und löschbar.
// Gelesen wird beim Öffnen; kein Zeitgeber.
Item {
    id: wurzel

    property var eintraege: []
    implicitHeight: spalte.implicitHeight
    Component.onCompleted: ruf.rufe(["orchard-ki", "gedaechtnis"])

    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (o.gedaechtnis)
                wurzel.eintraege = o.gedaechtnis;
        }
    }
    Column {
        id: spalte
        width: parent.width
        spacing: 6
        Schrift {
            visible: wurzel.eintraege.length === 0
            text: Sprache.t("Noch nichts gemerkt. Erzähl ihm etwas über dich, z. B. „Ich heiße …“ oder „Merk dir, dass ich vegetarisch esse.“", "Nothing remembered yet. Say for example “Remember that I am vegetarian.”")
            leise: true
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Repeater {
            model: wurzel.eintraege
            Rectangle {
                id: zeile
                required property var modelData
                width: spalte.width
                height: 40
                radius: 10
                color: Optik.erhoben
                // Antippen und ändern; Enter speichert. Geheimnisse lehnt der Helfer ab.
                TextInput {
                    x: 12
                    width: parent.width - 60
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    text: zeile.modelData.text
                    color: Optik.text
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    clip: true
                    selectByMouse: true
                    onAccepted: if (text.trim() !== "" && text !== zeile.modelData.text)
                        ruf.rufe(["orchard-ki", "gedaechtnis-setze", zeile.modelData.id], text)
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.rightMargin: 48
                    anchors.verticalCenter: parent.verticalCenter
                    visible: zeile.modelData.quelle === "auto"
                    text: Sprache.t("selbst gelernt", "learned")
                    groesse: Optik.klein
                    leise: true
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    flach: true
                    symbol: "delete"
                    Accessible.name: Sprache.t("Vergessen", "Forget")
                    onGedrueckt: ruf.rufe(["orchard-ki", "gedaechtnis", "vergiss", zeile.modelData.id])
                }
            }
        }
        Knopf {
            visible: wurzel.eintraege.length > 1
            flach: true
            symbol: "delete_sweep"
            text: Sprache.t("Alles vergessen", "Forget everything")
            onGedrueckt: ruf.rufe(["orchard-ki", "gedaechtnis", "leeren"])
        }
    }
}
