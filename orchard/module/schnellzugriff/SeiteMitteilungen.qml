import QtQuick
import QtQuick.Layouts
import qs.dienste

ColumnLayout {
    id: wurzel

    signal zurueck
    spacing: 8
    Kopf {
        titel: Sprache.t("Mitteilungen", "Notifications")
        onZurueck: wurzel.zurueck()
    }
    Eintrag {
        symbol: "do_not_disturb_on"
        text: Sprache.t("Nicht stören", "Do not disturb")
        an: Mitteilungen.ruhe
        zeile: Sprache.t("Nur Dringendes wird eingeblendet", "Only urgent ones pop up")
        onGewaehlt: Einstellungen.setze("mitteilungen.ruhe", !Mitteilungen.ruhe)
    }
    Hinweis {
        visible: Mitteilungen.verlauf.length === 0
        symbol: "notifications_off"
        text: Sprache.t("Nichts Neues.", "Nothing new.")
    }
    Verlauf {
        Layout.fillWidth: true
        mitTitel: false
        hoechstens: 50
    }
}
