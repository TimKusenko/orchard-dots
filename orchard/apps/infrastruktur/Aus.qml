import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Erster Schritt der Einrichtung, solange die Infrastruktur aus ist: was sie tut und Einschalten.
Schritt {
    breite: 480
    nummer: 1
    von: 3
    symbol: "hub"
    frage: Sprache.t("Infrastruktur einrichten", "Set up infrastructure")
    text: Sprache.t("Behält deine Server, Dienste und Steckdosen im Blick und meldet sich, wenn etwas nicht stimmt. Netzordner liegen wie normale Ordner bereit, und du kannst den Bildschirm auf Handy oder Tablet holen.", "Keeps an eye on your servers, services and smart plugs and tells you when something is wrong. Network folders are there like normal folders, and you can bring the screen to your phone or tablet.")
    haupt: Sprache.t("Einschalten", "Turn on")
    hauptSymbol: "power_settings_new"
    onWeiter: Infra.schalte(true)
    neben: Sprache.t("Nur Netzwerk ansehen", "Just look at the network")

    Karte {
        width: parent.width
        implicitHeight: hinweis.implicitHeight + 28
        Schrift {
            id: hinweis
            x: 14
            y: 14
            width: parent.width - 28
            text: Sprache.t("Geprüft werden nur Geräte, die du selbst einträgst, alle paar Minuten und nur lesend. Nach außen öffnet sich nichts, bevor du es einschaltest. Die Seite „Netzwerk“ geht auch ohne.", "Only devices you add yourself are checked, every few minutes and read-only. Nothing is opened to the outside before you turn it on. The “Network” page works without it.")
            leise: true
            groesse: Optik.klein
            lineHeight: 1.2
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
}
