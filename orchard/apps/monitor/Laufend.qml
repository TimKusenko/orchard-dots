import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "../dateien" as D
import "../gemeinsam" as G
import "Speicher.js" as Speicher

// Laufende Programme, gruppiert, wie eine Aktivitätsanzeige: Spaltenköpfe Name · Speicher · Prozessor,
// ein Klick sortiert, ein zweiter dreht die Reihenfolge. Beenden steht beim Überfahren und im Rechtsklick
// und fragt immer nach. Hört ein Programm nicht, bietet die nächste Rückfrage „Sofort beenden“ an.
Item {
    id: wurzel

    required property var messung
    property string filter: "" // Suche aus der Werkzeugleiste
    property string sortierung: "cpu"
    property string zeigen: "alle" // alle, orchard, andere
    property bool umgekehrt: false
    property string offen: "" // aufgeklappte Gruppe
    property var beendet: ({}) // schluessel → Zeit, für „Sofort beenden"
    property bool hintergrund: false
    // Die Liste wird alle 2 s neu gebaut: welche Zeile unter der Maus ist, merkt sich deshalb das Ganze.
    property string ueber: ""
    readonly property var liste: {
        const f = filter.trim().toLowerCase();
        const l = messung.gruppen.filter(g => (zeigen === "alle" || (zeigen === "orchard") === (g.orchard === true)) && (f === "" || name(g).toLowerCase().includes(f) || g.prozesse.some(p => p.name.toLowerCase().includes(f) || String(p.pid) === f)));
        const s = sortierung, u = umgekehrt ? -1 : 1;
        if (halten) {
            // Maus über der Liste: die Reihenfolge bleibt, nur die Zahlen laufen weiter.
            const i = g => {
                const k = stand.indexOf(g.schluessel);
                return k < 0 ? 1e9 : k;
            };
            l.sort((a, b) => i(a) - i(b));
        } else
            l.sort((a, b) => u * (s === "name" ? name(a).localeCompare(name(b)) : s === "ram" ? b.ram - a.ram : b.cpu - a.cpu || b.ram - a.ram));
        // Erst was man kennt, darunter eingeklappt der Rest. Gibt es nur den Rest, ist er gleich offen.
        const vorne = l.filter(g => g.orchard || eintrag(g) !== null), hinten = l.filter(g => !g.orchard && eintrag(g) === null);
        const auf = hintergrund || f !== "" || vorne.length === 0;
        return hinten.length === 0 ? vorne : vorne.concat([{ kopf: true, schluessel: "#", anzahl: hinten.length, auf: auf, name: "", cpu: 0, ram: 0, prozesse: [], eigen: false }], auf ? hinten : []);
    }
    property var stand: []
    readonly property bool halten: listenMaus.hovered && stand.length > 0
    // Erst nach dem Ändern merken: direkt im Signal hinge „liste“ an sich selbst (Bindungsschleife).
    onListeChanged: Qt.callLater(merke)
    function merke() {
        if (!halten)
            stand = liste.map(g => g.schluessel);
    }
    readonly property bool eng: width < 760
    readonly property real knopfBreite: eng ? 34 : 104
    // Spalten von rechts: Knopf, Prozessor, Speicher
    readonly property real spalteCpu: knopfBreite + 20
    readonly property real spalteRam: knopfBreite + 120

    Component.onCompleted: messung.programmeZeigen = true
    Component.onDestruction: messung.programmeZeigen = false

    function eintrag(g) {
        return DesktopEntries.heuristicLookup(g.name);
    }
    function name(g) {
        if (g.schale)
            return Sprache.t("Orchard-Oberfläche", "Orchard desktop shell");
        if (g.app)
            return eintrag(g)?.name ?? Speicher.name({ art: "app", id: g.name.replace(/^orchard-/, "") }, Sprache.deutsch);
        return eintrag(g)?.name ?? g.name;
    }
    // Zusammenfassung über der Liste: was zu sehen ist, zusammengezählt.
    readonly property var summe: {
        const l = liste.filter(g => !g.kopf);
        return { anzahl: l.length, ram: l.reduce((n, g) => n + g.ram, 0), cpu: l.reduce((n, g) => n + g.cpu, 0) };
    }
    function sortiere(nach) {
        stand = [];
        if (sortierung === nach)
            umgekehrt = !umgekehrt;
        else {
            sortierung = nach;
            umgekehrt = false;
        }
    }
    // Hat das Programm auf das erste Beenden nicht gehört, wird sofort beendet angeboten.
    function stur(g) {
        return (beendet[g.schluessel] ?? 0) > 0 && Date.now() - beendet[g.schluessel] > 3000;
    }
    function beenden(g, hart) {
        const n = name(g);
        rueckfrage.frage(hart ? Sprache.t("„%1“ sofort beenden?", "Force quit “%1”?").arg(n) : Sprache.t("„%1“ beenden?", "Quit “%1”?").arg(n), hart ? Sprache.t("Das Programm reagiert nicht. Nicht gespeicherte Arbeit geht verloren.", "The program is not responding. Unsaved work will be lost.") : Sprache.t("Nicht gespeicherte Arbeit kann verloren gehen.", "Unsaved work may be lost."), hart ? Sprache.t("Sofort beenden", "Force quit") : Sprache.t("Beenden", "Quit"), true, () => {
            wurzel.messung.beende(g, hart);
            const b = Object.assign({}, wurzel.beendet);
            b[g.schluessel] = Date.now();
            wurzel.beendet = b;
        });
    }

    // Filter: alles, nur Orchard (Oberfläche und Apps) oder nur andere Programme
    G.Segmente {
        id: filterLeiste
        x: 24
        y: 0
        knapp: wurzel.eng
        werte: [["alle", "Alle", "All", "apps"], ["orchard", "Orchard", "Orchard", "eco"], ["andere", "Andere", "Others", "widgets"]]
        wert: wurzel.zeigen
        onGewaehlt: id => {
            wurzel.zeigen = id;
            wurzel.stand = [];
        }
    }
    Schrift {
        anchors.right: parent.right
        anchors.rightMargin: 28
        anchors.verticalCenter: filterLeiste.verticalCenter
        width: parent.width - filterLeiste.width - 80
        horizontalAlignment: Text.AlignRight
        stufe: "klein"
        font.features: ({ tnum: 1 })
        visible: wurzel.summe.anzahl > 0
        text: Sprache.t("%1 Programme  ·  Speicher %2  ·  Prozessor %3 %", "%1 programs  ·  memory %2  ·  processor %3 %").arg(wurzel.summe.anzahl).arg(System.menge(wurzel.summe.ram)).arg((wurzel.summe.cpu * 100).toLocaleString(Sprache.gebiet, "f", 1))
    }
    Karte {
        anchors {
            fill: parent
            margins: 24
            topMargin: filterLeiste.height + 12
        }
        radius: Optik.kartenRundung + 4

        // Spaltenköpfe
        Item {
            id: koepfe
            x: 6
            y: 6
            width: parent.width - 12
            height: 34
            component Kopf: Item {
                id: kopf
                property string art
                property string text
                property bool rechts: true
                readonly property bool an: wurzel.sortierung === art
                width: beschriftung.implicitWidth + 22
                height: koepfe.height
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: kopf.rechts ? parent.right : undefined
                    layoutDirection: kopf.rechts ? Qt.RightToLeft : Qt.LeftToRight
                    spacing: 2
                    Schrift {
                        id: beschriftung
                        anchors.verticalCenter: parent.verticalCenter
                        text: kopf.text
                        stufe: "abschnitt"
                        font.weight: kopf.an ? Font.Bold : Font.DemiBold
                        color: kopf.an ? Optik.text : Optik.leise
                    }
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: kopf.an
                        name: (kopf.art === "name") !== wurzel.umgekehrt ? "arrow_upward" : "arrow_downward"
                        groesse: 14
                        color: Optik.text
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.sortiere(kopf.art)
                }
                Accessible.role: Accessible.ColumnHeader
                Accessible.name: text
            }
            Kopf {
                x: 62
                art: "name"
                rechts: false
                text: Sprache.t("Name", "Name")
            }
            Kopf {
                anchors.right: parent.right
                anchors.rightMargin: wurzel.spalteRam - 8
                art: "ram"
                text: Sprache.t("Speicher", "Memory")
            }
            Kopf {
                anchors.right: parent.right
                anchors.rightMargin: wurzel.spalteCpu - 8
                art: "cpu"
                text: Sprache.t("Prozessor", "Processor")
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Optik.linie
            }
        }

        // Leerzustand nur bauen, wenn er gebraucht wird (spart Speicher)
        Loader {
            anchors.centerIn: parent
            active: wurzel.liste.length === 0
            sourceComponent: G.Leer {
                width: Math.min(380, wurzel.width - 48)
                symbol: wurzel.messung.gruppen.length === 0 ? "hourglass_top" : "search_off"
                titel: wurzel.messung.gruppen.length === 0 ? Sprache.t("Misst …", "Measuring …") : Sprache.t("Nichts gefunden", "Nothing found")
                text: wurzel.messung.gruppen.length === 0 ? "" : wurzel.filter.trim() !== "" ? Sprache.t("Kein laufendes Programm passt zu „%1“.", "No running program matches “%1”.").arg(wurzel.filter.trim()) : Sprache.t("In dieser Auswahl läuft gerade nichts.", "Nothing is running in this selection.")
            }
        }
        ListView {
            id: ansicht
            anchors {
                fill: parent
                margins: 6
                topMargin: koepfe.y + koepfe.height + 2
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.liste
            HoverHandler {
                id: listenMaus
            }
            delegate: Column {
                id: zeile
                required property var modelData
                readonly property var g: modelData
                readonly property bool auf: wurzel.offen === g.schluessel
                width: ansicht.width
                Item {
                    visible: zeile.g.kopf === true
                    width: parent.width
                    height: visible ? 42 : 0
                    Symbol {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        name: zeile.g.auf ? "expand_more" : "chevron_right"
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
                        onClicked: wurzel.hintergrund = !zeile.g.auf
                    }
                }
                Item {
                    visible: zeile.g.kopf !== true
                    width: parent.width
                    height: visible ? 44 : 0
                    HoverHandler {
                        id: zeiger
                        onHoveredChanged: if (hovered)
                            wurzel.ueber = zeile.g.schluessel
                    }
                    readonly property bool drueber: wurzel.ueber === zeile.g.schluessel && listenMaus.hovered
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 1
                        radius: Optik.kartenRundung
                        color: parent.drueber ? Optik.beruehrt : "transparent"
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => {
                            if (e.button === Qt.RightButton) {
                                const p = mapToItem(wurzel, e.x, e.y), g = zeile.g;
                                menue.zeige(p.x, p.y, [
                                    { symbol: zeile.auf ? "unfold_less" : "unfold_more", text: zeile.auf ? Sprache.t("Prozesse verbergen", "Hide processes") : Sprache.t("Prozesse zeigen", "Show processes"), tun: () => wurzel.offen = zeile.auf ? "" : g.schluessel, aus: g.prozesse.length < 2 },
                                    null,
                                    { symbol: "close", text: Sprache.t("Beenden …", "Quit …"), tun: () => wurzel.beenden(g, false), aus: !g.eigen },
                                    { symbol: "dangerous", text: Sprache.t("Sofort beenden …", "Force quit …"), gefahr: true, tun: () => wurzel.beenden(g, true), aus: !g.eigen }
                                ], 240);
                            } else
                                wurzel.offen = zeile.auf ? "" : zeile.g.schluessel;
                        }
                    }
                    Symbol {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        name: zeile.auf ? "expand_more" : "chevron_right"
                        color: Optik.leise
                        visible: (zeile.g.prozesse?.length ?? 0) > 1
                    }
                    IconImage {
                        id: zeilenBild
                        x: 32
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 24
                        visible: !zeile.g.orchard || wurzel.eintrag(zeile.g) !== null
                        source: visible ? Programme.symbol(wurzel.eintrag(zeile.g), "application-x-executable") : ""
                    }
                    Symbol {
                        anchors.centerIn: zeilenBild
                        visible: !zeilenBild.visible
                        name: zeile.g.schale ? "dock_to_bottom" : "web_asset"
                        groesse: 22
                        color: Optik.akzent
                    }
                    Schrift {
                        x: 66
                        width: parent.width - x - wurzel.spalteRam - 20
                        anchors.verticalCenter: parent.verticalCenter
                        text: wurzel.name(zeile.g)
                        font.weight: Font.Medium
                        // Kennzeichen: gehört zu Orchard
                        Rectangle {
                            id: marke
                            anchors.left: parent.left
                            anchors.leftMargin: parent.implicitWidth + 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: zeile.g.orchard === true
                            width: visible ? markeText.implicitWidth + 12 : 0
                            height: 18
                            radius: 9
                            color: Qt.alpha(Optik.akzent, 0.16)
                            Schrift {
                                id: markeText
                                anchors.centerIn: parent
                                text: "Orchard"
                                stufe: "klein"
                                leise: false
                                groesse: Optik.klein - 1
                                font.weight: Font.DemiBold
                                color: Optik.akzent
                            }
                        }
                        Schrift {
                            anchors.left: parent.left
                            anchors.leftMargin: parent.implicitWidth + 8 + (marke.visible ? marke.width + 8 : 0)
                            anchors.verticalCenter: parent.verticalCenter
                            visible: zeile.g.prozesse.length > 1 && parent.implicitWidth + implicitWidth + 8 < parent.width
                            text: Sprache.t("%1 Prozesse", "%1 processes").arg(zeile.g.prozesse.length)
                            stufe: "klein"
                        }
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: wurzel.spalteRam
                        anchors.verticalCenter: parent.verticalCenter
                        text: System.menge(zeile.g.ram)
                        color: wurzel.sortierung === "ram" ? Optik.text : Optik.leise
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: wurzel.spalteCpu
                        anchors.verticalCenter: parent.verticalCenter
                        text: (zeile.g.cpu * 100).toLocaleString(Sprache.gebiet, "f", 1) + " %"
                        color: wurzel.sortierung === "cpu" ? Optik.text : Optik.leise
                        font.weight: wurzel.sortierung === "cpu" ? Font.DemiBold : Font.Normal
                        font.features: ({ tnum: 1 })
                    }
                    // Beenden nur beim Überfahren (oder mit der Tastatur erreicht), nie als Dauerknopf
                    Knopf {
                        visible: zeile.g.eigen && (parent.drueber || activeFocus)
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: wurzel.knopfBreite
                        height: 30
                        flach: true
                        symbol: "close"
                        symbolGroesse: 16
                        text: wurzel.eng ? "" : Sprache.t("Beenden", "Quit")
                        Accessible.name: Sprache.t("Beenden: ", "Quit: ") + wurzel.name(zeile.g)
                        onGedrueckt: wurzel.beenden(zeile.g, wurzel.stur(zeile.g))
                    }
                }
                Repeater {
                    model: zeile.auf && !zeile.g.kopf ? zeile.g.prozesse : []
                    Item {
                        required property var modelData
                        width: zeile.width
                        height: 30
                        Schrift {
                            x: 66
                            width: parent.width - x - wurzel.spalteRam - 20
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name + "   " + modelData.pid
                            stufe: "klein"
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: wurzel.spalteRam
                            anchors.verticalCenter: parent.verticalCenter
                            text: System.menge(modelData.ram)
                            stufe: "klein"
                            font.features: ({ tnum: 1 })
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: wurzel.spalteCpu
                            anchors.verticalCenter: parent.verticalCenter
                            text: (modelData.cpu * 100).toLocaleString(Sprache.gebiet, "f", 1) + " %"
                            stufe: "klein"
                            font.features: ({ tnum: 1 })
                        }
                    }
                }
            }
        }
    }
    D.Menue {
        id: menue
    }
    Rueckfrage {
        id: rueckfrage
    }
}
