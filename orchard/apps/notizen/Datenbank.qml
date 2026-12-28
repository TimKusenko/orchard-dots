import QtQuick
import qs.dienste
import qs.bausteine

// Ordnerseite: die Seiten eines Ordners als kleine Datenbank. Spalten sind die Eigenschaften aus den
// Kopfdaten der Seiten („status: offen“ …). Ansichten: Tabelle (Zellen direkt bearbeitbar), Board
// (Spalten nach einer Eigenschaft, Karten ziehen ändert sie) und Galerie. Geschrieben wird über
// orchard-notizen eigenschaft (atomar) – die Seiten bleiben gewöhnliche Markdown-Dateien.
Item {
    id: db

    property string ordner: ""
    property var seiten: [] // Einträge aus der Liste (pfad, titel, symbol, eigen, anfang, zeit, bild)
    property var unterordner: []
    property string ansicht: "tabelle"
    property string gruppe: ""
    property string wurzelPfad: ""
    signal oeffne(string pfad)
    signal oeffneOrdner(string o)
    signal neu(string schluessel, string wert)
    signal setzeEigenschaft(string pfad, string schluessel, string wert)
    signal waehleAnsicht(string a)
    signal waehleGruppe(string k)
    signal neueEigenschaft

    readonly property var spalten: {
        const z = {};
        for (const s of seiten)
            for (const k in (s.eigen ?? {}))
                if (k !== "symbol" && k !== "titelbild" && k !== "tags")
                    z[k] = (z[k] ?? 0) + 1;
        return Object.keys(z).sort((a, b) => z[b] - z[a] || a.localeCompare(b)).slice(0, 8);
    }
    readonly property string gruppeJetzt: gruppe !== "" && spalten.indexOf(gruppe) >= 0 ? gruppe : spalten.indexOf("status") >= 0 ? "status" : spalten.length > 0 ? spalten[0] : ""
    readonly property var gruppen: {
        if (gruppeJetzt === "")
            return [];
        const l = [];
        for (const s of seiten) {
            const w = String((s.eigen ?? {})[gruppeJetzt] ?? "");
            if (w !== "" && l.indexOf(w) < 0)
                l.push(w);
        }
        return l.concat([""]);
    }
    readonly property real spalteB: 170

    // Kopf: Name des Ordners, Ansichten, neu
    Column {
        id: kopf
        x: 0
        width: parent.width
        spacing: 10
        Row {
            spacing: 12
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "folder_open"
                groesse: 40
                color: Optik.akzent
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: db.ordner.split("/").pop()
                groesse: 34
                font.weight: Font.Bold
                font.family: Optik.schriftKopf
            }
        }
        Schrift {
            text: Sprache.t("%1 Seiten · Eigenschaften stehen in den Kopfdaten jeder Seite", "%1 pages · properties live in each page's front matter").arg(db.seiten.length)
            leise: true
            groesse: Optik.klein
        }
        Item {
            width: parent.width
            height: 34
            Row {
                spacing: 2
                Repeater {
                    model: [["tabelle", "table_chart", Sprache.t("Tabelle", "Table")], ["board", "view_kanban", Sprache.t("Board", "Board")], ["galerie", "grid_view", Sprache.t("Galerie", "Gallery")]]
                    Knopf {
                        required property var modelData
                        height: 30
                        flach: db.ansicht !== modelData[0]
                        aktiv: db.ansicht === modelData[0]
                        symbol: modelData[1]
                        symbolGroesse: 16
                        text: modelData[2]
                        onGedrueckt: db.waehleAnsicht(modelData[0])
                    }
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 6
                Knopf {
                    visible: db.ansicht === "board" && db.spalten.length > 1
                    height: 30
                    flach: true
                    symbol: "view_column"
                    symbolGroesse: 16
                    text: Sprache.t("Nach: %1", "By: %1").arg(db.gruppeJetzt)
                    onGedrueckt: db.waehleGruppe(db.spalten[(db.spalten.indexOf(db.gruppeJetzt) + 1) % db.spalten.length])
                }
                Knopf {
                    height: 30
                    flach: true
                    symbol: "add_column_right"
                    symbolGroesse: 16
                    text: Sprache.t("Eigenschaft", "Property")
                    onGedrueckt: db.neueEigenschaft()
                }
                Knopf {
                    height: 30
                    aktiv: true
                    symbol: "add"
                    symbolGroesse: 16
                    text: Sprache.t("Neu", "New")
                    onGedrueckt: db.neu("", "")
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Optik.linie
        }
    }

    // Unterordner als Chips
    Flow {
        id: chips
        anchors.top: kopf.bottom
        anchors.topMargin: db.unterordner.length > 0 ? 10 : 0
        width: parent.width
        spacing: 6
        Repeater {
            model: db.unterordner
            Knopf {
                required property string modelData
                height: 30
                symbol: "folder"
                symbolGroesse: 16
                text: modelData.split("/").pop()
                onGedrueckt: db.oeffneOrdner(modelData)
            }
        }
    }

    // --- Tabelle ---
    Flickable {
        id: tabelle
        visible: db.ansicht === "tabelle"
        anchors.top: chips.bottom
        anchors.topMargin: 10
        anchors.bottom: parent.bottom
        width: parent.width
        contentWidth: Math.max(width, 280 + db.spalten.length * db.spalteB + 120)
        contentHeight: tabSpalte.height + 40
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: tabSpalte
            width: tabelle.contentWidth
            // Kopfzeile
            Row {
                height: 34
                Item {
                    width: 280
                    height: 34
                    Row {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Symbol {
                            name: "title"
                            groesse: 15
                            color: Optik.leise
                        }
                        Schrift {
                            text: Sprache.t("Name", "Name")
                            leise: true
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                        }
                    }
                }
                Repeater {
                    model: db.spalten
                    Item {
                        required property string modelData
                        width: db.spalteB
                        height: 34
                        Rectangle {
                            width: 1
                            height: parent.height
                            color: Optik.linie
                        }
                        Row {
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Symbol {
                                name: "notes"
                                groesse: 15
                                color: Optik.leise
                            }
                            Schrift {
                                text: parent.parent.modelData
                                leise: true
                                groesse: Optik.klein
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Repeater {
                model: db.seiten
                Item {
                    id: reihe
                    required property var modelData
                    width: tabSpalte.width
                    height: 38
                    Rectangle {
                        anchors.fill: parent
                        color: reiheMaus.containsMouse ? Qt.alpha(Optik.text, 0.04) : "transparent"
                    }
                    HoverHandler {
                        id: reiheMaus
                    }
                    Item {
                        width: 280
                        height: parent.height
                        Text {
                            id: reiheSymbol
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: (reihe.modelData.symbol ?? "") !== ""
                            text: reihe.modelData.symbol ?? ""
                            font.pixelSize: 16
                        }
                        Symbol {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !reiheSymbol.visible
                            name: "description"
                            groesse: 17
                            color: Optik.leise
                        }
                        Schrift {
                            x: 34
                            width: parent.width - 44
                            anchors.verticalCenter: parent.verticalCenter
                            text: reihe.modelData.titel
                            font.weight: Font.DemiBold
                            font.underline: nameMaus.containsMouse
                        }
                        MouseArea {
                            id: nameMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: db.oeffne(reihe.modelData.pfad)
                        }
                    }
                    Repeater {
                        model: db.spalten
                        Item {
                            id: zelle
                            required property string modelData
                            required property int index
                            readonly property string wert: String((reihe.modelData.eigen ?? {})[modelData] ?? "")
                            x: 280 + index * db.spalteB
                            width: db.spalteB
                            height: reihe.height
                            Rectangle {
                                width: 1
                                height: parent.height
                                color: Optik.linie
                            }
                            TextInput {
                                id: feld
                                x: 10
                                width: parent.width - 20
                                anchors.verticalCenter: parent.verticalCenter
                                text: zelle.wert
                                color: Optik.text
                                selectionColor: Optik.akzent
                                selectedTextColor: Optik.aufAkzent
                                font.family: Optik.schrift
                                font.pixelSize: Optik.gross
                                clip: true
                                selectByMouse: true
                                Accessible.name: zelle.modelData
                                onEditingFinished: if (text !== zelle.wert)
                                    db.setzeEigenschaft(reihe.modelData.pfad, zelle.modelData, text)
                                Keys.onEscapePressed: {
                                    text = zelle.wert;
                                    focus = false;
                                }
                            }
                        }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 1
                        color: Qt.alpha(Optik.linie, 0.6)
                    }
                }
            }
            Item {
                width: 280
                height: 38
                Row {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Symbol {
                        name: "add"
                        groesse: 17
                        color: neuMaus.containsMouse ? Optik.text : Optik.leise
                    }
                    Schrift {
                        text: Sprache.t("Neue Seite", "New page")
                        leise: !neuMaus.containsMouse
                    }
                }
                MouseArea {
                    id: neuMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: db.neu("", "")
                }
            }
        }
    }

    // --- Board ---
    Flickable {
        id: board
        visible: db.ansicht === "board"
        anchors.top: chips.bottom
        anchors.topMargin: 12
        anchors.bottom: parent.bottom
        width: parent.width
        contentWidth: boardReihe.width
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Schrift {
            visible: db.gruppeJetzt === ""
            width: board.width
            wrapMode: Text.Wrap
            text: Sprache.t("Für das Board braucht es eine Eigenschaft, z. B. „status“. Lege sie oben mit „Eigenschaft“ an.", "The board needs a property such as “status”. Add one above with “Property”.")
            leise: true
        }
        Row {
            id: boardReihe
            spacing: 12
            Repeater {
                model: db.gruppen
                Rectangle {
                    id: spalteB
                    required property string modelData
                    readonly property var karten: db.seiten.filter(s => String((s.eigen ?? {})[db.gruppeJetzt] ?? "") === modelData)
                    property bool zieht: false
                    z: zieht ? 5 : 0
                    width: 250
                    height: board.height - 4
                    radius: Optik.kartenRundung
                    color: ablageB.containsDrag ? Qt.alpha(Optik.akzent, 0.16) : Qt.alpha(Optik.text, Optik.dunkel ? 0.035 : 0.03)
                    DropArea {
                        id: ablageB
                        anchors.fill: parent
                        keys: ["karte"]
                        onDropped: d => {
                            if (d.source && d.source.pfad && d.source.wert !== spalteB.modelData)
                                db.setzeEigenschaft(d.source.pfad, db.gruppeJetzt, spalteB.modelData);
                            d.accept();
                        }
                    }
                    Row {
                        x: 12
                        y: 10
                        spacing: 8
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: kopfText.implicitWidth + 16
                            height: 24
                            radius: 12
                            color: Qt.alpha(spalteB.modelData === "" ? Optik.leise : Optik.akzent, 0.22)
                            Schrift {
                                id: kopfText
                                anchors.centerIn: parent
                                text: spalteB.modelData === "" ? Sprache.t("Ohne %1", "No %1").arg(db.gruppeJetzt) : spalteB.modelData
                                groesse: Optik.klein
                                font.weight: Font.DemiBold
                            }
                        }
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: String(spalteB.karten.length)
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    ListView {
                        x: 8
                        y: 44
                        width: parent.width - 16
                        height: parent.height - 52
                        clip: !spalteB.zieht
                        spacing: 8
                        model: spalteB.karten
                        boundsBehavior: Flickable.StopAtBounds
                        footer: Item {
                            width: ListView.view ? ListView.view.width : 0
                            height: 40
                            Row {
                                x: 6
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Symbol {
                                    name: "add"
                                    groesse: 16
                                    color: Optik.leise
                                }
                                Schrift {
                                    text: Sprache.t("Neu", "New")
                                    leise: true
                                    groesse: Optik.klein
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: db.neu(db.gruppeJetzt, spalteB.modelData)
                            }
                        }
                        delegate: Rectangle {
                            id: karte
                            required property var modelData
                            readonly property string pfad: modelData.pfad
                            readonly property string wert: spalteB.modelData
                            width: ListView.view.width
                            height: kartenSpalte.implicitHeight + 20
                            radius: 10
                            color: Rahmen.karte
                            border.width: 1
                            border.color: kartenMaus.containsMouse ? Qt.alpha(Optik.akzent, 0.6) : Optik.linie
                            Drag.active: kartenMaus.drag.active
                            Drag.keys: ["karte"]
                            Drag.hotSpot.x: 20
                            Drag.hotSpot.y: 20
                            Column {
                                id: kartenSpalte
                                x: 12
                                y: 10
                                width: parent.width - 24
                                spacing: 4
                                Schrift {
                                    width: parent.width
                                    text: ((karte.modelData.symbol ?? "") !== "" ? karte.modelData.symbol + "  " : "") + karte.modelData.titel
                                    font.weight: Font.DemiBold
                                }
                                Schrift {
                                    visible: text !== ""
                                    width: parent.width
                                    text: karte.modelData.anfang ?? ""
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 2
                                    elide: Text.ElideRight
                                    leise: true
                                    groesse: Optik.klein
                                }
                            }
                            MouseArea {
                                id: kartenMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                drag.target: karte
                                drag.threshold: 8
                                onPositionChanged: if (drag.active)
                                    spalteB.zieht = true
                                onReleased: {
                                    spalteB.zieht = false;
                                    if (drag.active)
                                        karte.Drag.drop();
                                    karte.x = 0;
                                    // Liste neu legt die Karte an ihren Platz
                                    karte.ListView.view.forceLayout();
                                }
                                onClicked: db.oeffne(karte.modelData.pfad)
                            }
                        }
                    }
                }
            }
        }
    }

    // --- Galerie ---
    Galerie {
        visible: db.ansicht === "galerie"
        anchors.top: chips.bottom
        anchors.topMargin: 12
        anchors.bottom: parent.bottom
        width: parent.width
        model: visible ? db.seiten : []
        wurzelPfad: db.wurzelPfad
        titelVon: n => ((n.symbol ?? "") !== "" ? n.symbol + "  " : "") + n.titel
        onOeffne: p => db.oeffne(p)
    }
}
