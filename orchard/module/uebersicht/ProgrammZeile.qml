import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Ein laufendes Programm mit Prozessor- und Speicherverbrauch. Beenden braucht einen zweiten Klick.
Item {
    id: wurzel

    property var p: null
    property bool sicher: false
    readonly property var eintrag: p ? DesktopEntries.heuristicLookup(p.name) : null
    signal beenden

    HoverHandler {
        id: zeiger
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        radius: Math.min(height / 2, Optik.kartenRundung)
        color: wurzel.sicher ? Qt.alpha(Optik.warnung, 0.2) : zeiger.hovered ? Optik.beruehrt : "transparent"
    }
    IconImage {
        visible: wurzel.eintrag !== null
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 20
        source: visible ? Programme.symbol(wurzel.eintrag) : ""
    }
    Symbol {
        visible: wurzel.eintrag === null
        x: 9
        width: 20
        anchors.verticalCenter: parent.verticalCenter
        name: "terminal"
        color: Optik.leise
    }
    Schrift {
        x: 38
        width: parent.width - x - (wurzel.sicher ? 124 : 172)
        anchors.verticalCenter: parent.verticalCenter
        text: wurzel.eintrag?.name ?? wurzel.p?.name ?? ""
    }
    Schrift {
        visible: !wurzel.sicher
        anchors.right: parent.right
        anchors.rightMargin: 100
        anchors.verticalCenter: parent.verticalCenter
        text: System.menge(wurzel.p?.ram ?? 0)
        leise: true
        groesse: Optik.klein
        font.features: ({ tnum: 1 })
    }
    Schrift {
        visible: !wurzel.sicher
        anchors.right: parent.right
        anchors.rightMargin: 44
        anchors.verticalCenter: parent.verticalCenter
        text: ((wurzel.p?.cpu ?? 0) * 100).toLocaleString(Sprache.gebiet, "f", 1) + " %"
        font.weight: Font.DemiBold
        groesse: Optik.klein + 1
        font.features: ({ tnum: 1 })
    }
    Knopf {
        visible: wurzel.p?.eigen ?? false
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        height: 27
        radius: 13.5
        flach: !wurzel.sicher
        farbe: wurzel.sicher ? Optik.warnung : "transparent"
        symbol: wurzel.sicher ? "" : "close"
        symbolGroesse: 16
        text: wurzel.sicher ? Sprache.t("Beenden?", "Quit?") : ""
        opacity: wurzel.sicher || zeiger.hovered || activeFocus ? 1 : 0.5
        Accessible.name: (wurzel.sicher ? Sprache.t("Wirklich beenden: ", "Really quit: ") : Sprache.t("Beenden: ", "Quit: ")) + (wurzel.p?.name ?? "")
        onGedrueckt: wurzel.beenden()
    }
}
