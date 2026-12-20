import QtQuick
import qs.dienste
import qs.bausteine

// Solange die Infrastruktur aus ist: was sie tut und ein Knopf zum Einschalten.
Item {
    Column {
        anchors.centerIn: parent
        width: Math.min(480, parent.width - 48)
        spacing: 14
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "hub"
            groesse: 52
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Infrastruktur ist ausgeschaltet", "Infrastructure is turned off")
            groesse: Optik.gross + 8
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Behält deine Server, Dienste und Steckdosen im Blick und meldet sich, wenn etwas nicht stimmt. Netzordner liegen wie normale Ordner bereit, und du kannst den Bildschirm auf Handy oder Tablet holen.\n\nGeprüft werden nur Geräte, die du selbst einträgst, und zwar alle paar Minuten und nur lesend. Nach außen öffnet sich nichts, bevor du es einschaltest.", "Keeps an eye on your servers, services and smart plugs and tells you when something is wrong. Network folders are there like normal folders, and you can bring the screen to your phone or tablet.\n\nOnly devices you add yourself are checked, every few minutes and read-only. Nothing is opened to the outside before you turn it on.")
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            leise: true
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Einschalten", "Turn on")
            aktiv: true
            onGedrueckt: Infra.schalte(true)
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Die Seite „Netzwerk“ geht auch ohne.", "The “Network” page works without it.")
            horizontalAlignment: Text.AlignHCenter
            leise: true
            groesse: Optik.klein
        }
    }
}
