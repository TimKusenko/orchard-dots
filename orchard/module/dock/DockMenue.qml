import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Rechtsklickmenü eines Programms im Dock.
PopupWindow {
    id: menue

    required property var dock
    required property Item boden
    property var teil: null
    readonly property var m: teil?.modelData ?? null
    readonly property var laufend: teil?.laufend ?? []

    function zeige(t) {
        teil = t;
        visible = true;
    }
    function tue(was) {
        visible = false;
        was();
    }

    readonly property real mitte: teil ? (dock.hoch ? boden.y + teil.y + teil.height / 2 : boden.x + teil.x + teil.width / 2) : 0
    anchor.window: dock
    anchor.rect.x: dock.lage === "links" ? boden.x + boden.width + 8 : dock.lage === "rechts" ? boden.x - width - 8 : mitte - width / 2
    anchor.rect.y: dock.hoch ? mitte - height / 2 : boden.y - height - 8
    implicitWidth: 236
    implicitHeight: spalte.implicitHeight + 16
    color: "transparent"
    grabFocus: true

    HoverHandler {
        id: drauf
    }
    Timer {
        // Vergessene Menüs verschwinden von selbst.
        interval: 2500
        running: menue.visible && !drauf.hovered && !menue.dock.beruehrt
        onTriggered: menue.visible = false
    }

    property real auf: visible ? 1 : 0
    Behavior on auf {
        enabled: menue.visible
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }

    Item {
        anchors.fill: parent
        opacity: menue.auf
        scale: 0.95 + 0.05 * menue.auf
        transformOrigin: menue.dock.lage === "links" ? Item.Left : menue.dock.lage === "rechts" ? Item.Right : Item.Bottom
        Flaeche {
            anchors.fill: parent
            radius: Math.min(Optik.rundung, 24)
            deckung: Math.max(0.5, Optik.deckung)
            ortX: menue.anchor.rect.x + (menue.dock.lage === "rechts" ? menue.dock.modelData.width - menue.dock.width : 0)
            ortY: menue.anchor.rect.y + (menue.dock.hoch ? Flaechen.obenBelegt : menue.dock.modelData.height - Flaechen.untenBelegt - menue.dock.height)
            schirmB: menue.dock.modelData.width
            schirmH: menue.dock.modelData.height
        }
        Column {
            id: spalte
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 2
            Schrift {
                width: parent.width
                height: 26
                leftPadding: 12
                leise: true
                groesse: Optik.klein
                text: menue.m?.name ?? ""
            }
            Repeater {
                model: menue.laufend
                MenueZeile {
                    required property var modelData
                    width: spalte.width
                    symbol: modelData.activated ? "radio_button_checked" : "web_asset"
                    text: modelData.title || menue.m.name
                    onGedrueckt: menue.tue(() => modelData.activate())
                }
            }
            Rectangle {
                visible: menue.laufend.length > 0
                x: 12
                width: parent.width - 24
                height: 1
                color: Optik.linie
            }
            MenueZeile {
                visible: !!menue.m?.eintrag
                width: spalte.width
                symbol: "add"
                text: menue.laufend.length > 0 ? Sprache.t("Neues Fenster", "New window") : Sprache.t("Öffnen", "Open")
                onGedrueckt: menue.tue(() => Programme.starte(menue.m.eintrag))
            }
            MenueZeile {
                visible: !!menue.m?.eintrag
                width: spalte.width
                symbol: menue.m?.angeheftet ? "keep_off" : "keep"
                text: menue.m?.angeheftet ? Sprache.t("Lösen", "Unpin") : Sprache.t("Anheften", "Pin")
                onGedrueckt: menue.tue(() => menue.dock.hefte(menue.m))
            }
            MenueZeile {
                visible: menue.laufend.length > 0
                width: spalte.width
                symbol: "close"
                warnt: true
                text: menue.laufend.length > 1 ? Sprache.t("Alle Fenster schließen", "Close all windows") : Sprache.t("Schließen", "Close")
                onGedrueckt: menue.tue(() => menue.laufend.forEach(f => f.close()))
            }
        }
    }
}
