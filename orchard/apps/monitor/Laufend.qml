import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Laufende Programme, gruppiert. Beenden braucht einen zweiten Klick; ein Doppelklick zählt nicht.
// Hört ein Programm nicht, bietet derselbe Knopf danach „Erzwingen" an.
Item {
    id: wurzel

    required property var messung
    property string sortierung: "cpu"
    property string offen: "" // aufgeklappte Gruppe
    property string sicher: "" // wartet auf den zweiten Klick; solange hält die Liste still
    property bool hart: false
    property real seit: 0
    property var beendet: ({}) // schluessel → Zeit, für „Erzwingen"
    property var liste: []
    readonly property var neu: {
        const f = suche.text.trim().toLowerCase();
        const l = messung.gruppen.filter(g => f === "" || name(g).toLowerCase().includes(f) || g.prozesse.some(p => p.name.toLowerCase().includes(f) || String(p.pid) === f));
        const s = sortierung;
        l.sort((a, b) => s === "name" ? name(a).localeCompare(name(b)) : s === "ram" ? b.ram - a.ram : b.cpu - a.cpu || b.ram - a.ram);
        // Erst was man kennt, darunter eingeklappt der Rest.
        const vorne = l.filter(g => eintrag(g) !== null), hinten = l.filter(g => eintrag(g) === null);
        return hinten.length === 0 ? vorne : vorne.concat([{ kopf: true, schluessel: "#", anzahl: hinten.length, name: "", cpu: 0, ram: 0, prozesse: [], eigen: false }], hintergrund || f !== "" ? hinten : []);
    }
    property bool hintergrund: false
    readonly property bool eng: width < 760
    readonly property real knopfBreite: eng ? 34 : 120
    onNeuChanged: if (sicher === "")
        liste = neu

    Component.onCompleted: {
        messung.programmeZeigen = true;
        suche.feld.forceActiveFocus();
    }
    Component.onDestruction: messung.programmeZeigen = false

    function eintrag(g) {
        return DesktopEntries.heuristicLookup(g.name);
    }
    function name(g) {
        return eintrag(g)?.name ?? g.name;
    }
    function klick(g) {
        const hart_ = (beendet[g.schluessel] ?? 0) > 0 && Date.now() - beendet[g.schluessel] > 3000;
        if (sicher !== g.schluessel) {
            seit = Date.now();
            sicher = g.schluessel;
            hart = hart_;
            vergiss.restart();
            return;
        }
        if (Date.now() - seit < 400) // ein Doppelklick ist keine Bestätigung
            return;
        messung.beende(g, hart);
        const b = Object.assign({}, beendet);
        b[g.schluessel] = Date.now();
        beendet = b;
        sicher = "";
    }
    Timer {
        id: vergiss
        interval: 3500
        onTriggered: wurzel.sicher = ""
    }

    Suchfeld {
        id: suche
        x: 16
        y: 14
        width: Math.min(320, parent.width - sortierer.width - 48)
        hinweis: Sprache.t("Programm suchen", "Search programs")
        Keys.onEscapePressed: text = ""
    }
    Row {
        id: sortierer
        anchors.right: parent.right
        anchors.rightMargin: 16
        anchors.verticalCenter: suche.verticalCenter
        spacing: 4
        Repeater {
            model: [["cpu", "Prozessor", "Processor"], ["ram", "Speicher", "Memory"], ["name", "Name", "Name"]]
            Knopf {
                required property var modelData
                height: 32
                flach: wurzel.sortierung !== modelData[0]
                aktiv: wurzel.sortierung === modelData[0]
                text: Sprache.t(modelData[1], modelData[2])
                onGedrueckt: wurzel.sortierung = modelData[0]
            }
        }
    }

    Karte {
        anchors {
            fill: parent
            topMargin: 62
            margins: 16
        }
        radius: Optik.kartenRundung + 4
        Schrift {
            anchors.centerIn: parent
            visible: wurzel.liste.length === 0
            leise: true
            text: wurzel.messung.gruppen.length === 0 ? Sprache.t("Misst …", "Measuring …") : Sprache.t("Nichts gefunden", "Nothing found")
        }
        ListView {
            id: ansicht
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.liste
            delegate: Column {
                id: zeile
                required property var modelData
                readonly property var g: modelData
                readonly property bool auf: wurzel.offen === g.schluessel
                readonly property bool frage: wurzel.sicher === g.schluessel
                width: ansicht.width
                Item {
                    visible: zeile.g.kopf === true
                    width: parent.width
                    height: visible ? 46 : 0
                    Symbol {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        name: wurzel.hintergrund ? "expand_more" : "chevron_right"
                        color: Optik.leise
                    }
                    Schrift {
                        x: 32
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.t("Im Hintergrund", "In the background") + "  ·  " + (zeile.g.anzahl ?? 0)
                        leise: true
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: wurzel.hintergrund = !wurzel.hintergrund
                    }
                }
                Item {
                    visible: zeile.g.kopf !== true
                    width: parent.width
                    height: visible ? 46 : 0
                    HoverHandler {
                        id: zeiger
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Optik.kartenRundung
                        color: zeile.frage ? Qt.alpha(Optik.warnung, 0.2) : zeiger.hovered ? Optik.beruehrt : "transparent"
                    }
                    MouseArea {
                        anchors.fill: parent
                        onClicked: wurzel.offen = zeile.auf ? "" : zeile.g.schluessel
                    }
                    Symbol {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        name: zeile.auf ? "expand_more" : "chevron_right"
                        color: Optik.leise
                        visible: (zeile.g.prozesse?.length ?? 0) > 1
                    }
                    IconImage {
                        id: bild
                        x: 32
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 26
                        source: Programme.symbol(wurzel.eintrag(zeile.g), "application-x-executable")
                    }
                    Schrift {
                        x: 68
                        width: parent.width - x - wurzel.knopfBreite - 200
                        anchors.verticalCenter: parent.verticalCenter
                        text: wurzel.name(zeile.g) + (zeile.g.prozesse.length > 1 ? "  " : "")
                        font.weight: Font.Medium
                        Schrift {
                            anchors.left: parent.left
                            anchors.leftMargin: parent.implicitWidth
                            anchors.verticalCenter: parent.verticalCenter
                            visible: zeile.g.prozesse.length > 1 && parent.implicitWidth + implicitWidth < parent.width
                            text: Sprache.t("%1 Prozesse", "%1 processes").arg(zeile.g.prozesse.length)
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: wurzel.knopfBreite + 110
                        anchors.verticalCenter: parent.verticalCenter
                        text: System.menge(zeile.g.ram)
                        leise: wurzel.sortierung !== "ram"
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: wurzel.knopfBreite + 24
                        anchors.verticalCenter: parent.verticalCenter
                        text: (zeile.g.cpu * 100).toLocaleString(Sprache.gebiet, "f", 1) + " %"
                        font.weight: Font.DemiBold
                        leise: wurzel.sortierung !== "cpu"
                        font.features: ({ tnum: 1 })
                    }
                    Knopf {
                        visible: zeile.g.eigen
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: zeile.frage ? Math.max(wurzel.knopfBreite, 110) : wurzel.knopfBreite
                        height: 30
                        flach: !zeile.frage
                        farbe: zeile.frage ? Optik.warnung : "transparent"
                        symbol: zeile.frage ? "" : "close"
                        symbolGroesse: 16
                        text: zeile.frage ? (wurzel.hart ? Sprache.t("Erzwingen?", "Force?") : Sprache.t("Beenden?", "Quit?")) : wurzel.eng ? "" : Sprache.t("Beenden", "Quit")
                        opacity: zeile.frage || zeiger.hovered || activeFocus ? 1 : 0.55
                        Accessible.name: Sprache.t("Beenden: ", "Quit: ") + wurzel.name(zeile.g)
                        onGedrueckt: wurzel.klick(zeile.g)
                    }
                }
                Repeater {
                    model: zeile.auf && !zeile.g.kopf ? zeile.g.prozesse : []
                    Item {
                        required property var modelData
                        width: zeile.width
                        height: 30
                        Schrift {
                            x: 68
                            width: parent.width - x - wurzel.knopfBreite - 200
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name + "   " + modelData.pid
                            leise: true
                            groesse: Optik.klein + 1
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: wurzel.knopfBreite + 110
                            anchors.verticalCenter: parent.verticalCenter
                            text: System.menge(modelData.ram)
                            leise: true
                            groesse: Optik.klein + 1
                            font.features: ({ tnum: 1 })
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: wurzel.knopfBreite + 24
                            anchors.verticalCenter: parent.verticalCenter
                            text: (modelData.cpu * 100).toLocaleString(Sprache.gebiet, "f", 1) + " %"
                            leise: true
                            groesse: Optik.klein + 1
                            font.features: ({ tnum: 1 })
                        }
                    }
                }
            }
        }
    }
}
