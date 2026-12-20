import QtQuick
import qs.dienste
import qs.bausteine

// Sperren und Schlafen gehen sofort; was Programme beendet, fragt nach: Der zweite Druck bestätigt.
Klappe {
    id: fenster

    readonly property var tasten: [
        { tat: "sperren", symbol: "lock", text: Sprache.t("Sperren", "Lock"), hinweis: Sprache.t("Alles läuft weiter, nur der Bildschirm ist zu", "Everything keeps running, only the screen is locked"), da: Einstellungen.wert("sperre.an", true) },
        { tat: "schlafen", symbol: "bedtime", text: Sprache.t("Schlafen", "Sleep"), hinweis: Sprache.t("Spart Strom und ist sofort wieder da", "Saves power and is back instantly"), da: true },
        { tat: "abmelden", symbol: "logout", text: Sprache.t("Abmelden", "Log out"), hinweis: Sprache.t("Beendet alle Programme und zeigt den Login", "Closes all apps and shows the login"), fragt: true, da: true },
        { tat: "neustart", symbol: "restart_alt", text: Sprache.t("Neustart", "Restart"), hinweis: Sprache.t("Beendet alle Programme und startet neu", "Closes all apps and restarts"), fragt: true, da: true },
        { tat: "ausschalten", symbol: "power_settings_new", text: Sprache.t("Ausschalten", "Shut down"), hinweis: Sprache.t("Beendet alle Programme und schaltet aus", "Closes all apps and turns the computer off"), fragt: true, da: true }
    ].filter(t => t.da)
    readonly property var gewaehlt: {
        for (let i = 0; i < knoepfe.count; i++)
            if (knoepfe.itemAt(i)?.activeFocus)
                return knoepfe.itemAt(i);
        return null;
    }

    name: "ausschalten"
    lage: "mitte"
    schleier: true
    breite: reihe.width + 56
    hoehe: 28 + 124 + 18 + 22 + 22 + (andere.implicitHeight > 0 ? andere.implicitHeight + 18 : 0)
    onGeoeffnet: {
        for (let i = 0; i < knoepfe.count; i++)
            knoepfe.itemAt(i).scharf = false;
        Qt.callLater(() => knoepfe.itemAt(0)?.forceActiveFocus());
    }

    Row {
        id: reihe
        anchors.horizontalCenter: parent.horizontalCenter
        y: 28
        spacing: 10
        Repeater {
            id: knoepfe
            model: fenster.tasten
            RundeTaste {
                required property var modelData
                required property int index
                focus: index === 0 // gilt beim ersten Öffnen, später setzt ihn onGeoeffnet
                symbol: modelData.symbol
                text: modelData.text
                hinweis: modelData.hinweis
                fragt: modelData.fragt ?? false
                // Die Knöpfe kommen nacheinander herein.
                opacity: fenster.offen ? Math.max(0, Math.min(1, fenster.auf * 1.8 - index * 0.16)) : 1
                Keys.onDownPressed: if (andere.visible)
                    andere.forceActiveFocus()
                onBestaetigt: {
                    Flaechen.schliesse();
                    if (modelData.tat === "sperren")
                        Energie.sperren();
                    else
                        Energie.tue(modelData.tat);
                }
            }
        }
    }
    Schrift {
        id: zeile
        anchors.top: reihe.bottom
        anchors.topMargin: 18
        width: parent.width
        height: 22
        horizontalAlignment: Text.AlignHCenter
        readonly property bool scharf: fenster.gewaehlt?.scharf ?? false
        leise: !scharf
        color: scharf ? Optik.warnung : Optik.leise
        font.weight: scharf ? Font.DemiBold : Font.Normal
        text: scharf ? Sprache.t("Noch einmal drücken zum Bestätigen", "Press again to confirm") : fenster.gewaehlt?.hinweis ?? ""
    }
    AndereSysteme {
        id: andere
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: zeile.bottom
        anchors.topMargin: 14
        width: reihe.width
        height: implicitHeight
        aktiv: fenster.offen
        onGewaehlt: Flaechen.schliesse()
    }
}
