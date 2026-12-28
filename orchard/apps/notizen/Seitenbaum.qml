import QtQuick
import qs.dienste
import qs.bausteine

// Seitenleiste der Notizen als Seitenbaum: Favoriten, zuletzt geöffnet, dann alle Seiten – Ordner sind
// aufklappbare Seiten mit Unterseiten, Notizen lassen sich in einen Ordner ziehen. Darunter Schlagwörter.
// Lang wird nur gerechnet, was sich ändert; die Zeilen stehen in einer ListView (auch bei Tausenden flüssig).
Item {
    id: wurzel

    property var alle: []
    property var ordnerListe: []
    property var angeheftet: []
    property var zuletzt: []
    property var aufgeklappt: []
    property string offen: "" // offene Notiz
    property string ordnerOffen: "" // offene Ordnerseite (Datenbank-Ansicht)
    property string schlagwort: ""
    property bool listeAn: false
    signal oeffne(string pfad)
    signal oeffneOrdner(string ordner)
    signal klappe(string ordner)
    signal neuIn(string ordner)
    signal notizMenue(var notiz, real x, real y)
    signal ordnerMenue(string ordner, real x, real y)
    signal verschiebeNach(string pfad, string ordner)
    signal waehleSchlagwort(string t)
    signal alleZeigen
    signal heute
    signal vorlagen(real x, real y)

    readonly property var nachPfad: {
        const m = {};
        for (const n of alle)
            m[n.pfad] = n;
        return m;
    }
    // Notizen je Ordner, nach Titel
    readonly property var jeOrdner: {
        const m = {};
        for (const n of alle)
            (m[n.ordner] = m[n.ordner] || []).push(n);
        for (const k in m)
            m[k].sort((a, b) => a.titel.localeCompare(b.titel, Sprache.gebiet, { numeric: true }));
        return m;
    }
    // Unterordner je Ordner
    readonly property var kinder: {
        const m = {};
        for (const o of ordnerListe) {
            const i = o.lastIndexOf("/"), oben = i < 0 ? "" : o.slice(0, i);
            (m[oben] = m[oben] || []).push(o);
        }
        return m;
    }
    readonly property var schlagwoerter: {
        const s = {};
        for (const n of alle)
            for (const t of n.tags ?? [])
                s[t] = (s[t] ?? 0) + 1;
        return Object.keys(s).sort((a, b) => s[b] - s[a] || a.localeCompare(b)).slice(0, 30).map(t => ({ t: t, n: s[t] }));
    }
    property bool schlagwoerterAuf: true

    readonly property var zeilen: {
        const l = [];
        l.push({ art: "aktion", id: "heute", symbol: "today", text: Sprache.t("Heute", "Today") });
        l.push({ art: "aktion", id: "alle", symbol: "view_agenda", text: Sprache.t("Alle Notizen", "All notes"), zusatz: String(alle.length) });
        l.push({ art: "aktion", id: "vorlagen", symbol: "auto_awesome_mosaic", text: Sprache.t("Vorlagen", "Templates") });
        const fav = angeheftet.map(p => nachPfad[p]).filter(n => !!n);
        if (fav.length > 0) {
            l.push({ art: "kopf", text: Sprache.t("Favoriten", "Favourites") });
            for (const n of fav)
                l.push({ art: "notiz", n: n, tiefe: 0 });
        }
        const zl = zuletzt.map(p => nachPfad[p]).filter(n => !!n && angeheftet.indexOf(n.pfad) < 0).slice(0, 5);
        if (zl.length > 0) {
            l.push({ art: "kopf", text: Sprache.t("Zuletzt geöffnet", "Recently opened") });
            for (const n of zl)
                l.push({ art: "notiz", n: n, tiefe: 0 });
        }
        l.push({ art: "kopf", text: Sprache.t("Seiten", "Pages"), plus: true, ziel: "" });
        const zweig = (ordner, tiefe) => {
            for (const o of kinder[ordner] ?? []) {
                const auf = aufgeklappt.indexOf(o) >= 0;
                l.push({ art: "ordner", o: o, tiefe: tiefe, auf: auf, zahl: (jeOrdner[o] ?? []).length + (kinder[o] ?? []).length });
                if (auf && tiefe < 12)
                    zweig(o, tiefe + 1);
            }
            for (const n of jeOrdner[ordner] ?? [])
                l.push({ art: "notiz", n: n, tiefe: tiefe });
            if (ordner !== "" && (kinder[ordner] ?? []).length === 0 && (jeOrdner[ordner] ?? []).length === 0)
                l.push({ art: "leer", tiefe: tiefe });
        };
        zweig("", 0);
        if (schlagwoerter.length > 0) {
            l.push({ art: "kopf", text: Sprache.t("Schlagwörter", "Tags"), klapp: true });
            if (schlagwoerterAuf)
                for (const s of schlagwoerter)
                    l.push({ art: "tag", t: s.t, zahl: s.n });
        }
        return l;
    }

    // Beim Ziehen: Bild der Seite unter der Maus
    Rectangle {
        id: geist
        property string pfad: ""
        property string text: ""
        property bool zieht: false
        z: 100
        visible: zieht
        Drag.active: zieht
        width: Math.min(220, geistText.implicitWidth + 24)
        height: 28
        radius: 8
        color: Qt.alpha(Optik.akzent, 0.9)
        Drag.keys: ["notiz"]
        Drag.hotSpot.x: 12
        Drag.hotSpot.y: 14
        Schrift {
            id: geistText
            x: 12
            width: parent.width - 24
            anchors.verticalCenter: parent.verticalCenter
            text: geist.text
            color: Optik.aufAkzent
            groesse: Optik.klein + 1
        }
    }

    ListView {
        id: liste
        anchors.fill: parent
        clip: true
        model: wurzel.zeilen
        boundsBehavior: Flickable.StopAtBounds
        reuseItems: false
        delegate: Item {
            id: zeile
            required property var modelData
            required property int index
            readonly property var d: modelData
            readonly property bool istNotiz: d.art === "notiz"
            readonly property bool istOrdner: d.art === "ordner"
            readonly property bool an: istNotiz ? d.n.pfad === wurzel.offen && wurzel.ordnerOffen === "" : istOrdner ? d.o === wurzel.ordnerOffen : d.art === "tag" ? d.t === wurzel.schlagwort : d.art === "aktion" && d.id === "alle" && wurzel.listeAn
            width: ListView.view.width
            height: d.art === "kopf" ? (index === 0 ? 30 : 38) : d.art === "leer" ? 26 : 30

            // Abschnittskopf
            Schrift {
                visible: zeile.d.art === "kopf"
                x: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                text: zeile.d.text ?? ""
                leise: true
                groesse: Optik.klein
                font.weight: Font.DemiBold
            }
            Symbol {
                visible: zeile.d.art === "kopf" && zeile.d.klapp === true && kopfMaus.containsMouse
                x: 12 + kopfBreite.implicitWidth + 4
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                name: wurzel.schlagwoerterAuf ? "expand_more" : "chevron_right"
                groesse: 15
                color: Optik.leise
                Schrift {
                    id: kopfBreite
                    visible: false
                    text: zeile.d.text ?? ""
                    groesse: Optik.klein
                    font.weight: Font.DemiBold
                }
            }
            MouseArea {
                id: kopfMaus
                visible: zeile.d.art === "kopf"
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: zeile.d.klapp ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (zeile.d.klapp)
                    wurzel.schlagwoerterAuf = !wurzel.schlagwoerterAuf
            }
            Knopf {
                visible: zeile.d.art === "kopf" && zeile.d.plus === true
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 2
                width: 26
                height: 26
                flach: true
                symbol: "add"
                symbolGroesse: 17
                Accessible.name: Sprache.t("Neue Seite", "New page")
                onGedrueckt: wurzel.neuIn("")
            }
            // Ziel zum Ablegen: „Seiten“ = oberste Ebene, ein Ordner = hinein
            DropArea {
                id: ablage
                anchors.fill: parent
                enabled: zeile.istOrdner || zeile.d.art === "kopf" && zeile.d.plus === true
                keys: ["notiz"]
                onDropped: d => {
                    wurzel.verschiebeNach(geist.pfad, zeile.istOrdner ? zeile.d.o : "");
                    d.accept();
                }
            }
            Schrift {
                visible: zeile.d.art === "leer"
                x: 14 + 16 * (zeile.d.tiefe ?? 0) + 22
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Keine Seiten darin", "No pages inside")
                leise: true
                groesse: Optik.klein
            }

            // Zeile für Aktion, Ordner, Notiz, Schlagwort
            Rectangle {
                visible: zeile.d.art !== "kopf" && zeile.d.art !== "leer"
                anchors.fill: parent
                anchors.leftMargin: 6
                anchors.rightMargin: 6
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                radius: 7
                color: ablage.containsDrag ? Qt.alpha(Optik.akzent, 0.3) : zeile.an ? Qt.alpha(Optik.text, Optik.dunkel ? 0.1 : 0.07) : maus.containsMouse ? Qt.alpha(Optik.text, Optik.dunkel ? 0.055 : 0.04) : "transparent"
                border.width: ablage.containsDrag ? 1 : 0
                border.color: Optik.akzent

                readonly property real einzug: 8 + 16 * (zeile.d.tiefe ?? 0)
                // Aufklapp-Pfeil (Ordner)
                Item {
                    id: pfeil
                    x: parent.einzug
                    width: 20
                    height: parent.height
                    visible: zeile.istOrdner
                    Symbol {
                        anchors.centerIn: parent
                        name: zeile.d.auf ? "expand_more" : "chevron_right"
                        groesse: 17
                        color: pfeilMaus.containsMouse ? Optik.text : Optik.leise
                    }
                    MouseArea {
                        id: pfeilMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: wurzel.klappe(zeile.d.o)
                    }
                }
                // Symbol der Seite: eigenes Zeichen aus den Kopfdaten oder ein schlichtes Bild
                Item {
                    id: zeichen
                    x: zeile.istOrdner ? pfeil.x + pfeil.width : parent.einzug + (zeile.istNotiz ? 20 : 2)
                    width: 22
                    height: parent.height
                    Text {
                        anchors.centerIn: parent
                        visible: zeile.istNotiz && (zeile.d.n.symbol ?? "") !== ""
                        text: zeile.istNotiz ? (zeile.d.n.symbol ?? "") : ""
                        font.pixelSize: 15
                    }
                    Symbol {
                        anchors.centerIn: parent
                        visible: !(zeile.istNotiz && (zeile.d.n.symbol ?? "") !== "")
                        name: zeile.istOrdner ? (zeile.d.auf ? "folder_open" : "folder") : zeile.istNotiz ? "description" : zeile.d.art === "tag" ? "tag" : (zeile.d.symbol ?? "")
                        groesse: 17
                        voll: zeile.an
                        color: zeile.an ? Optik.text : Optik.leise
                    }
                }
                Schrift {
                    anchors.left: zeichen.right
                    anchors.leftMargin: 6
                    anchors.right: knoepfe.visible ? knoepfe.left : zahl.left
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    text: zeile.istNotiz ? zeile.d.n.titel : zeile.istOrdner ? zeile.d.o.split("/").pop() : zeile.d.art === "tag" ? zeile.d.t : (zeile.d.text ?? "")
                    font.weight: zeile.an ? Font.DemiBold : Font.Medium
                    color: zeile.an || maus.containsMouse ? Optik.text : Qt.alpha(Optik.text, 0.82)
                    groesse: Optik.klein + 2
                }
                Schrift {
                    id: zahl
                    visible: !knoepfe.visible && (zeile.d.zusatz ?? zeile.d.zahl ?? "") !== "" && !zeile.istOrdner
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: String(zeile.d.zusatz ?? zeile.d.zahl ?? "")
                    leise: true
                    groesse: Optik.klein
                }
                // Beim Überfahren: Mehr und (bei Ordnern) neue Seite darin
                Row {
                    id: knoepfe
                    visible: (maus.containsMouse || mehrK.beruehrt || plusK.beruehrt) && (zeile.istNotiz || zeile.istOrdner)
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    Knopf {
                        id: mehrK
                        width: 24
                        height: 24
                        flach: true
                        symbol: "more_horiz"
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Mehr", "More")
                        onGedrueckt: {
                            const p = mapToItem(wurzel, 0, height + 2);
                            if (zeile.istNotiz)
                                wurzel.notizMenue(zeile.d.n, p.x, p.y);
                            else
                                wurzel.ordnerMenue(zeile.d.o, p.x, p.y);
                        }
                    }
                    Knopf {
                        id: plusK
                        visible: zeile.istOrdner
                        width: 24
                        height: 24
                        flach: true
                        symbol: "add"
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Neue Seite darin", "New page inside")
                        onGedrueckt: wurzel.neuIn(zeile.d.o)
                    }
                }
                MouseArea {
                    id: maus
                    z: -1
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    drag.target: zeile.istNotiz ? geist : null
                    drag.threshold: 8
                    onPressed: e => {
                        if (!zeile.istNotiz)
                            return;
                        const p = mapToItem(wurzel, e.x, e.y);
                        geist.pfad = zeile.d.n.pfad;
                        geist.text = zeile.d.n.titel;
                        geist.x = p.x - 12;
                        geist.y = p.y - 14;
                    }
                    onPositionChanged: if (drag.active && zeile.istNotiz && !geist.zieht)
                        geist.zieht = true
                    onReleased: {
                        if (geist.zieht)
                            geist.Drag.drop();
                        geist.zieht = false;
                    }
                    onCanceled: geist.zieht = false
                    onClicked: e => {
                        const p = mapToItem(wurzel, e.x, e.y);
                        if (e.button === Qt.RightButton) {
                            if (zeile.istNotiz)
                                wurzel.notizMenue(zeile.d.n, p.x, p.y);
                            else if (zeile.istOrdner)
                                wurzel.ordnerMenue(zeile.d.o, p.x, p.y);
                            return;
                        }
                        if (zeile.istNotiz)
                            wurzel.oeffne(zeile.d.n.pfad);
                        else if (zeile.istOrdner)
                            wurzel.oeffneOrdner(zeile.d.o);
                        else if (zeile.d.art === "tag")
                            wurzel.waehleSchlagwort(zeile.d.t === wurzel.schlagwort ? "" : zeile.d.t);
                        else if (zeile.d.id === "heute")
                            wurzel.heute();
                        else if (zeile.d.id === "alle")
                            wurzel.alleZeigen();
                        else if (zeile.d.id === "vorlagen")
                            wurzel.vorlagen(p.x, p.y);
                    }
                }
            }
        }
    }
}
