import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Baukasten für die Leiste: Bausteine zwischen Links, Mitte und Rechts ziehen, hinzufügen, entfernen.
// Mit der Tastatur: Pfeile verschieben den gewählten Baustein, Entf nimmt ihn heraus.
Item {
    id: wurzel

    property string seite: "links" // hierhin kommt, was man unten anklickt
    property int nr: -1 // gewählter Baustein in dieser Spalte
    readonly property var gewaehlt: nr >= 0 ? Teile.teil(liste(seite)[nr] ?? "") : null
    property var zug: null // { kennung, seite, nr } solange gezogen wird; seite "" = aus dem Vorrat
    property point zeiger
    property string zielSeite: ""
    property int zielNr: 0
    readonly property int zeile: 36

    implicitHeight: inhalt.implicitHeight
    implicitWidth: 560

    function liste(s) {
        return Teile.gueltig(Teile.wert(s));
    }
    function waehle(s, i) {
        seite = s;
        nr = i;
    }
    function setze(s, l) {
        Einstellungen.setze("leiste." + s, l);
    }
    function fuegeEin(id, s, i) {
        const l = liste(s);
        const wo = i ?? l.length;
        l.splice(wo, 0, Teile.neueKennung(id));
        setze(s, l);
        waehle(s, wo);
    }
    function entferne(s, i) {
        const l = liste(s);
        l.splice(i, 1);
        setze(s, l);
        waehle(s, Math.min(i, l.length - 1));
    }
    function verschiebe(von, i, nach, j) {
        const a = liste(von);
        const k = a.splice(i, 1)[0];
        if (k === undefined)
            return;
        if (von === nach) {
            const wo = Math.max(0, Math.min(a.length, j > i ? j - 1 : j));
            a.splice(wo, 0, k);
            setze(von, a);
            waehle(von, wo);
        } else {
            const b = liste(nach);
            const wo = Math.max(0, Math.min(b.length, j));
            b.splice(wo, 0, k);
            setze(von, a);
            setze(nach, b);
            waehle(nach, wo);
        }
    }
    function hoch(um) {
        const n = nr + um;
        if (nr >= 0 && n >= 0 && n < liste(seite).length)
            verschiebe(seite, nr, seite, um > 0 ? n + 1 : n);
    }
    function nachbar(um) {
        const namen = Teile.seiten.map(s => s[0]);
        const n = namen[namen.indexOf(seite) + um];
        if (nr >= 0 && n !== undefined)
            verschiebe(seite, nr, n, Math.min(nr, liste(n).length));
    }
    // Danach behält der Baustein die Tastatur, auch wenn er in einer anderen Spalte neu entsteht.
    function taste(k) {
        if (k === Qt.Key_Up || k === Qt.Key_Down)
            hoch(k === Qt.Key_Down ? 1 : -1);
        else if (k === Qt.Key_Left || k === Qt.Key_Right)
            nachbar(k === Qt.Key_Right ? 1 : -1);
        else if (k === Qt.Key_Delete)
            entferne(seite, nr);
        else
            return false;
        Qt.callLater(() => {
            for (let i = 0; i < spalten.count; i++)
                if (spalten.itemAt(i).name === seite)
                    spalten.itemAt(i).zeileBei(nr)?.forceActiveFocus();
        });
        return true;
    }

    function ziehe(was, punkt) {
        zug = was;
        zeiger = punkt;
        zielSeite = "";
        for (let i = 0; i < spalten.count; i++) {
            const s = spalten.itemAt(i);
            const p = s.mapFromItem(wurzel, punkt.x, punkt.y);
            if (p.x >= -5 && p.x < s.width + 5 && p.y >= -20 && p.y < s.height + 20) {
                zielSeite = s.name;
                zielNr = Math.max(0, Math.min(liste(s.name).length, Math.round((p.y - s.oben) / zeile)));
            }
        }
    }
    function lasse() {
        const z = zug;
        zug = null;
        if (!z || zielSeite === "")
            return;
        if (z.seite === "")
            fuegeEin(z.kennung, zielSeite, zielNr);
        else
            verschiebe(z.seite, z.nr, zielSeite, zielNr);
    }

    component Griff: MouseArea {
        property var was
        property point start
        property bool zieht: false
        signal getippt
        hoverEnabled: true
        preventStealing: true // sonst nimmt die Seite das Ziehen zum Verschieben
        cursorShape: zieht ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: e => start = Qt.point(e.x, e.y)
        onPositionChanged: e => {
            if (pressed && (zieht || Math.abs(e.x - start.x) + Math.abs(e.y - start.y) > 7)) {
                zieht = true;
                wurzel.ziehe(was, mapToItem(wurzel, e.x, e.y));
            }
        }
        onReleased: {
            if (zieht)
                wurzel.lasse();
            else
                getippt();
            zieht = false;
        }
        onCanceled: {
            zieht = false;
            wurzel.zug = null;
        }
    }
    component Titel: Schrift {
        font.weight: Font.DemiBold
        groesse: Optik.gross + 1
    }

    Column {
        id: inhalt
        width: parent.width
        spacing: 12

        Titel {
            text: Sprache.t("Vorlagen", "Presets")
        }
        Grid {
            id: vorlagen
            width: parent.width
            columns: width < 460 ? 2 : 4
            spacing: 10
            Repeater {
                model: Teile.vorlagen
                LeistenBild {
                    required property var modelData
                    width: (vorlagen.width - (vorlagen.columns - 1) * 10) / vorlagen.columns
                    vorlage: modelData
                }
            }
        }

        Item {
            width: parent.width
            height: 34
            Titel {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Bausteine", "Items")
            }
            Knopf {
                anchors.right: parent.right
                height: 30
                flach: true
                symbol: "undo"
                text: Sprache.t("Zurücksetzen", "Reset")
                onGedrueckt: {
                    for (const s of Teile.seiten)
                        Einstellungen.zuruecksetzen("leiste." + s[0]);
                    wurzel.nr = -1;
                }
            }
        }
        Row {
            id: reihe
            spacing: 10
            width: parent.width
            readonly property int hoechste: Math.max(8, ...Teile.seiten.map(s => wurzel.liste(s[0]).length))
            Repeater {
                id: spalten
                model: Teile.seiten
                Karte {
                    id: spalte
                    required property var modelData
                    readonly property string name: modelData[0]
                    readonly property real oben: 42
                    readonly property var drin: wurzel.liste(name)
                    readonly property bool ziel: wurzel.zug ? wurzel.zielSeite === name : wurzel.seite === name
                    function zeileBei(i) {
                        return zeilen.itemAt(i);
                    }
                    width: (reihe.width - 20) / 3
                    height: oben + reihe.hoechste * wurzel.zeile + 8
                    border.width: ziel ? 2 : 1
                    border.color: ziel ? Optik.akzent : Optik.kartenLinie

                    MouseArea {
                        anchors.fill: parent
                        onClicked: wurzel.waehle(spalte.name, -1)
                    }
                    Schrift {
                        x: 14
                        height: spalte.oben
                        text: Sprache.t(spalte.modelData[1], spalte.modelData[2])
                        font.weight: Font.Bold
                        color: spalte.ziel ? Optik.akzent : Optik.text
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: 14
                        height: spalte.oben
                        text: spalte.drin.length
                        leise: true
                        groesse: Optik.klein
                    }
                    Schrift {
                        visible: spalte.drin.length === 0
                        y: spalte.oben
                        width: parent.width
                        height: wurzel.zeile * 3
                        horizontalAlignment: Text.AlignHCenter
                        leise: true
                        groesse: Optik.klein
                        text: Sprache.t("Hierher ziehen", "Drop here")
                    }
                    Column {
                        y: spalte.oben
                        x: 6
                        width: parent.width - 12
                        Repeater {
                            id: zeilen
                            model: ScriptModel {
                                values: spalte.drin
                            }
                            Item {
                                id: zeile
                                required property string modelData
                                required property int index
                                readonly property var teil: Teile.teil(modelData)
                                readonly property bool an: wurzel.seite === spalte.name && wurzel.nr === index
                                width: parent?.width ?? 0
                                height: wurzel.zeile
                                opacity: wurzel.zug && wurzel.zug.seite === spalte.name && wurzel.zug.nr === index ? 0.3 : 1
                                activeFocusOnTab: true
                                onActiveFocusChanged: if (activeFocus)
                                    wurzel.waehle(spalte.name, index)
                                Accessible.role: Accessible.ListItem
                                Accessible.name: Sprache.t(teil.de, teil.en)
                                Keys.onPressed: e => e.accepted = wurzel.taste(e.key)
                                Rectangle {
                                    anchors.fill: parent
                                    anchors.margins: 1.5
                                    radius: Math.min(height / 2, Optik.kartenRundung * 0.7)
                                    color: zeile.an ? Optik.akzent : griff.containsMouse ? Optik.beruehrt : "transparent"
                                    border.width: zeile.activeFocus ? 2 : 0
                                    border.color: Optik.text
                                }
                                Symbol {
                                    id: bild
                                    x: 10
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: zeile.teil.symbol
                                    voll: zeile.an
                                    color: zeile.an ? Optik.aufAkzent : Optik.text
                                }
                                Schrift {
                                    visible: spalte.width >= 130
                                    anchors {
                                        left: bild.right
                                        leftMargin: 9
                                        right: weg.left
                                        rightMargin: 2
                                        verticalCenter: parent.verticalCenter
                                    }
                                    text: Sprache.t(zeile.teil.de, zeile.teil.en)
                                    color: zeile.an ? Optik.aufAkzent : Optik.text
                                }
                                Griff {
                                    id: griff
                                    anchors.fill: parent
                                    was: ({ kennung: zeile.modelData, seite: spalte.name, nr: zeile.index })
                                    onGetippt: {
                                        wurzel.waehle(spalte.name, zeile.index);
                                        zeile.forceActiveFocus();
                                    }
                                }
                                Item {
                                    id: weg
                                    anchors.right: parent.right
                                    anchors.rightMargin: 4
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 26
                                    height: 26
                                    Accessible.role: Accessible.Button
                                    Accessible.name: Sprache.t("Entfernen", "Remove")
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 13
                                        color: kreuz.containsMouse ? Optik.warnung : "transparent"
                                    }
                                    Symbol {
                                        anchors.centerIn: parent
                                        name: "close"
                                        groesse: 15
                                        opacity: kreuz.containsMouse || zeile.an ? 1 : 0.45
                                        color: kreuz.containsMouse ? (Optik.dunkel ? "#101114" : "#ffffff") : zeile.an ? Optik.aufAkzent : Optik.text
                                    }
                                    MouseArea {
                                        id: kreuz
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        onClicked: wurzel.entferne(spalte.name, zeile.index)
                                    }
                                }
                            }
                        }
                    }
                    // Hier landet der Baustein.
                    Rectangle {
                        visible: wurzel.zug !== null && wurzel.zielSeite === spalte.name
                        x: 10
                        y: spalte.oben + wurzel.zielNr * wurzel.zeile - 1.5
                        width: parent.width - 20
                        height: 3
                        radius: 1.5
                        color: Optik.akzent
                        Behavior on y {
                            NumberAnimation {
                                duration: Bewegung.effekt * 0.6
                            }
                        }
                    }
                }
            }
        }

        // Bedienung ohne Ziehen.
        Item {
            width: parent.width
            height: 34
            Schrift {
                anchors {
                    left: parent.left
                    right: tasten.left
                    rightMargin: 10
                    verticalCenter: parent.verticalCenter
                }
                leise: true
                groesse: Optik.klein
                wrapMode: Text.Wrap
                maximumLineCount: 2
                text: !wurzel.gewaehlt ? Sprache.t("Zum Verschieben ziehen. Ein Klick wählt aus.", "Drag to move. Click to select.") : Sprache.t(wurzel.gewaehlt.hde ?? wurzel.gewaehlt.de + " ist ausgewählt.", wurzel.gewaehlt.hen ?? wurzel.gewaehlt.en + " is selected.")
            }
            Row {
                id: tasten
                anchors.right: parent.right
                spacing: 4
                Repeater {
                    model: [["arrow_back", "Eine Spalte nach links", "One column left", () => wurzel.nachbar(-1)], ["arrow_upward", "Nach vorn", "Move forward", () => wurzel.hoch(-1)], ["arrow_downward", "Nach hinten", "Move back", () => wurzel.hoch(1)], ["arrow_forward", "Eine Spalte nach rechts", "One column right", () => wurzel.nachbar(1)], ["delete", "Entfernen", "Remove", () => wurzel.entferne(wurzel.seite, wurzel.nr)]]
                    Knopf {
                        required property var modelData
                        width: 34
                        height: 34
                        symbol: modelData[0]
                        enabled: wurzel.gewaehlt !== null
                        Accessible.name: Sprache.t(modelData[1], modelData[2])
                        onGedrueckt: modelData[3]()
                    }
                }
            }
        }

        Titel {
            text: Sprache.t("Hinzufügen", "Add")
        }
        Flow {
            width: parent.width
            spacing: 7
            Repeater {
                model: ScriptModel {
                    values: Teile.alle.filter(t => t.mehrfach || !Teile.benutzt(t)).map(t => t.id)
                }
                Item {
                    id: stueck
                    required property string modelData
                    readonly property var teil: Teile.teil(modelData)
                    width: zeug.width + 24
                    height: 34
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Sprache.t(teil.de, teil.en) + Sprache.t(" hinzufügen", ", add")
                    Keys.onSpacePressed: wurzel.fuegeEin(modelData, wurzel.seite)
                    Keys.onReturnPressed: wurzel.fuegeEin(modelData, wurzel.seite)
                    Karte {
                        anchors.fill: parent
                        radius: height / 2
                        beruehrt: vorrat.containsMouse
                        border.width: stueck.activeFocus ? 2 : 1
                        border.color: stueck.activeFocus ? Optik.akzent : Optik.kartenLinie
                    }
                    Row {
                        id: zeug
                        anchors.centerIn: parent
                        spacing: 7
                        Symbol {
                            anchors.verticalCenter: parent.verticalCenter
                            name: stueck.teil.symbol
                            groesse: 17
                        }
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(stueck.teil.de, stueck.teil.en)
                        }
                        Symbol {
                            anchors.verticalCenter: parent.verticalCenter
                            name: "add"
                            groesse: 15
                            color: Optik.akzent
                        }
                    }
                    Griff {
                        id: vorrat
                        anchors.fill: parent
                        was: ({ kennung: stueck.modelData, seite: "", nr: -1 })
                        onGetippt: wurzel.fuegeEin(stueck.modelData, wurzel.seite)
                    }
                }
            }
        }
    }

    // Das gezogene Stück hängt am Zeiger.
    Rectangle {
        visible: wurzel.zug !== null
        readonly property var teil: wurzel.zug ? Teile.teil(wurzel.zug.kennung) : null
        x: wurzel.zeiger.x - 18
        y: wurzel.zeiger.y - height / 2
        width: schwebt.width + 26
        height: 36
        radius: 18
        color: Optik.akzent
        opacity: wurzel.zielSeite === "" ? 0.6 : 1
        Row {
            id: schwebt
            anchors.centerIn: parent
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: parent.parent.teil?.symbol ?? ""
                voll: true
                color: Optik.aufAkzent
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.parent.teil ? Sprache.t(parent.parent.teil.de, parent.parent.teil.en) : ""
                color: Optik.aufAkzent
                font.weight: Font.DemiBold
            }
        }
    }
}
