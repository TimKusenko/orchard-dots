import QtQuick
import qs.dienste
import qs.bausteine

// Ausgeschaltet: erklären, was passiert, und einschalten lassen.
Item {
    Column {
        anchors.centerIn: parent
        width: Math.min(520, parent.width - 60)
        spacing: 18
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "forum"
            groesse: 56
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Sprache.t("Assistent", "Assistant")
            groesse: Optik.gross + 12
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            lineHeight: 1.35
            leise: true
            groesse: Optik.gross + 1
            text: Sprache.t("Du schreibst mit einem Sprachmodell, das auf deinem Gerät, auf deinem eigenen Server oder bei einem Cloud-Anbieter läuft; eine Plakette zeigt immer, welches davon gilt. Deine Fragen gehen nur an den Anbieter, den du auswählst, und erst, wenn du sendest. Auf diesem Computer ändert der Assistent nichts, ohne dass du jeden einzelnen Schritt siehst und bestätigst.", "You chat with a language model that runs on your device, on your own server or at a cloud provider; a badge always shows which one it is. Your questions only go to the provider you choose, and only when you send them. The assistant changes nothing on this computer unless you see and confirm every single step.")
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Einschalten", "Turn on")
            symbol: "power_settings_new"
            aktiv: true
            onGedrueckt: Einstellungen.setze("assistent.an", true)
        }
    }
}
