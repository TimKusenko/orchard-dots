import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Der Inhalt des Ordners als Symbole oder als Liste. Beide zeigen nur, was sichtbar ist;
// 10.000 Einträge kosten deshalb nicht mehr als 50.
FocusScope {
    id: wurzel

    required property var ordner
    property var geschnitten: ({})
    readonly property bool symbole: Einstellungen.wert("dateien.ansicht", "symbole") === "symbole"
    readonly property int groesse: Math.max(48, Math.min(192, Einstellungen.wert("dateien.symbolGroesse", 80)))
    readonly property bool bilder: Einstellungen.wert("dateien.vorschaubilder", true)
    readonly property var liste: ordner.liste
    readonly property int spalten: symbole ? Math.max(1, Math.floor((width - 24) / (groesse + 52))) : 1
    readonly property var sicht: symbole ? gitter : zeilen
    signal oeffne(var eintrag)
    signal menue(real x, real y, bool aufEintrag)
    signal abgelegt(var daten, string ziel, real x, real y)

    function zeigeStelle(i) {
        sicht.positionViewAtIndex(i, GridView.Contain);
    }
    Connections {
        target: wurzel.ordner
        function onZeige(i) {
            Qt.callLater(wurzel.zeigeStelle, i);
        }
    }

    function taste(e) {
        const o = ordner, n = liste.length, umschalt = !!(e.modifiers & Qt.ShiftModifier);
        const seite = Math.max(1, Math.floor(sicht.height / (symbole ? gitter.cellHeight : 34)) - 1) * spalten;
        const um = {
            [Qt.Key_Down]: spalten,
            [Qt.Key_Up]: -spalten,
            [Qt.Key_PageDown]: seite,
            [Qt.Key_PageUp]: -seite,
            [Qt.Key_Home]: -n,
            [Qt.Key_End]: n
        }[e.key] ?? (symbole && e.key === Qt.Key_Right ? 1 : symbole && e.key === Qt.Key_Left ? -1 : 0);
        if (um !== 0 && n > 0) {
            const i = o.stelle < 0 ? 0 : Math.max(0, Math.min(n - 1, o.stelle + um));
            o.waehle(i, false, umschalt);
            zeigeStelle(i);
            return true;
        }
        // Tippen springt zum nächsten passenden Namen.
        if (e.text.length === 1 && e.text > " " && e.text !== "\u007f" && !(e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            getippt = tippen.running ? getippt + e.text.toLowerCase() : e.text.toLowerCase();
            tippen.restart();
            const ab = Math.max(0, o.stelle + (getippt.length === 1 ? 1 : 0));
            for (let k = 0; k < n; k++) {
                const i = (ab + k) % n;
                if (liste[i].name.toLowerCase().startsWith(getippt)) {
                    o.waehle(i);
                    zeigeStelle(i);
                    break;
                }
            }
            return true;
        }
        return false;
    }
    property string getippt: ""
    Timer {
        id: tippen
        interval: 900
    }

    // Ein Eintrag: Maus, Ziehen, Ablegen. Aussehen geben Kachel und Zeile dazu.
    component Eintrag: Item {
        id: eintrag
        required property int index
        readonly property var e: wurzel.liste[index] ?? ({ name: "", art: "datei", groesse: 0, zeit: 0 })
        readonly property string ganz: wurzel.ordner.ganz(e)
        readonly property bool gewaehlt: wurzel.ordner.auswahl[ganz] === true
        readonly property bool dran: wurzel.ordner.stelle === index && wurzel.activeFocus
        readonly property bool ziel: ablage.containsDrag
        readonly property alias beruehrt: maus.containsMouse
        readonly property bool mitBild: wurzel.bilder && e.art === "bild" && !wurzel.ordner.netz && e.groesse > 0 && e.groesse < 40e6
        property bool _spaeter: false
        opacity: wurzel.geschnitten[ganz] ? 0.45 : e.name.startsWith(".") ? 0.7 : 1
        Accessible.role: Accessible.ListItem
        Accessible.name: Pfad.zeige(e.name)
        Accessible.selected: gewaehlt

        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPressed: m => {
                wurzel.forceActiveFocus();
                eintrag._spaeter = false;
                if (m.button === Qt.RightButton) {
                    if (!eintrag.gewaehlt)
                        wurzel.ordner.waehle(eintrag.index);
                    const p = mapToItem(wurzel, m.x, m.y);
                    wurzel.menue(p.x, p.y, true);
                } else if (eintrag.gewaehlt && m.modifiers === Qt.NoModifier)
                    eintrag._spaeter = true; // vielleicht werden alle gezogen
                else
                    wurzel.ordner.waehle(eintrag.index, m.modifiers & Qt.ControlModifier, m.modifiers & Qt.ShiftModifier);
            }
            onReleased: if (eintrag._spaeter)
                wurzel.ordner.waehle(eintrag.index)
            onDoubleClicked: m => {
                if (m.button === Qt.LeftButton && m.modifiers === Qt.NoModifier)
                    wurzel.oeffne(eintrag.e);
            }
        }
        DragHandler {
            target: null
            enabled: !wurzel.ordner.papierkorb
            acceptedButtons: Qt.LeftButton
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onActiveChanged: if (active) {
                eintrag._spaeter = false;
                wurzel.ziehe();
            }
        }
        DropArea {
            id: ablage
            anchors.fill: parent
            enabled: eintrag.e.art === "ordner" && !wurzel.ordner.papierkorb
            keys: ["text/uri-list"]
            onDropped: d => wurzel.nimm(d, eintrag.ganz, eintrag)
        }
    }

    // Ziehen: gibt die Dateien als text/uri-list heraus, auch an andere Programme.
    function ziehe() {
        const l = ordner.gewaehlt.map(e => Pfad.url(ordner.ganz(e)));
        if (l.length === 0)
            return;
        zieher.anzahl = l.length;
        zieher.Drag.mimeData = { "text/uri-list": l.join("\r\n") + "\r\n" };
        zieher.grabToImage(b => {
            zieher.Drag.imageSource = b.url;
            zieher.Drag.active = true;
        });
    }
    function nimm(d, ziel, von) {
        const uris = d.getDataAsString("text/uri-list").split(/\r?\n/).filter(u => u.startsWith("file:"));
        const p = von.mapToItem(wurzel, d.x, d.y);
        d.accept(Qt.CopyAction); // gelöscht wird nur hier, nie vom Absender
        if (uris.length > 0)
            wurzel.abgelegt(uris, ziel, p.x, p.y);
    }
    Rectangle {
        id: zieher
        property int anzahl: 0
        x: -500
        width: zahl.implicitWidth + 28
        height: 30
        radius: 15
        color: Optik.akzent
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.hotSpot: Qt.point(-8, -8)
        Drag.onDragFinished: Drag.active = false
        Schrift {
            id: zahl
            anchors.centerIn: parent
            color: Optik.aufAkzent
            text: zieher.anzahl === 1 ? Sprache.t("1 Eintrag", "1 item") : Sprache.t("%1 Einträge", "%1 items").arg(zieher.anzahl)
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: m => {
            wurzel.forceActiveFocus();
            wurzel.ordner.waehleNichts();
            if (m.button === Qt.RightButton)
                wurzel.menue(m.x, m.y, false);
        }
    }
    DropArea {
        id: flaeche
        anchors.fill: parent
        enabled: wurzel.ordner.schreibbar && !wurzel.ordner.sucht
        keys: ["text/uri-list"]
        onDropped: d => wurzel.nimm(d, wurzel.ordner.pfad, flaeche)
    }

    component Balken: ScrollBar {
        id: balken
        policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
        contentItem: Rectangle {
            implicitWidth: 6
            radius: 3
            color: Optik.leise
            opacity: balken.pressed ? 0.9 : balken.hovered ? 0.7 : 0.4
        }
        background: null
    }

    GridView {
        id: gitter
        visible: wurzel.symbole
        anchors {
            fill: parent
            leftMargin: 12
            topMargin: 4
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton // mit der Maus wird gezogen, nicht gewischt
        reuseItems: true
        cellWidth: Math.floor((width - 12) / wurzel.spalten)
        cellHeight: wurzel.groesse + 54
        model: wurzel.symbole ? wurzel.liste.length : 0
        ScrollBar.vertical: Balken {}
        delegate: Eintrag {
            id: kachel
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight
            Rectangle {
                anchors.fill: parent
                anchors.margins: 3
                radius: 12
                color: kachel.gewaehlt ? Qt.alpha(Optik.akzent, 0.28) : kachel.beruehrt ? Optik.erhoben : "transparent"
                border.width: kachel.ziel || kachel.dran ? 2 : 0
                border.color: Optik.akzent
            }
            Item {
                id: oben
                y: 8
                anchors.horizontalCenter: parent.horizontalCenter
                width: wurzel.groesse + 20
                height: wurzel.groesse
                // Ordner: Lasche und Körper, gezeichnet statt als Schriftzeichen (das hat groß feine Nähte).
                Item {
                    visible: kachel.e.art === "ordner"
                    anchors.centerIn: parent
                    width: wurzel.groesse * 0.82
                    height: width * 0.78
                    Rectangle {
                        width: parent.width * 0.46
                        height: parent.height * 0.4
                        radius: parent.width * 0.08
                        color: Qt.darker(Optik.akzent, 1.22)
                    }
                    Rectangle {
                        y: parent.height * 0.13
                        width: parent.width
                        height: parent.height * 0.87
                        radius: parent.width * 0.09
                        color: Optik.akzent
                    }
                }
                Symbol {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready && kachel.e.art !== "ordner"
                    name: Pfad.symbol(kachel.e.art)
                    groesse: Math.round(wurzel.groesse * 0.8)
                    color: Optik.leise
                }
                Image {
                    id: foto
                    anchors.centerIn: parent
                    width: parent.width
                    height: parent.height
                    source: kachel.mitBild ? Pfad.url(kachel.ganz) : ""
                    sourceSize: Qt.size(width * 1.5, height * 1.5)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    autoTransform: true
                }
                Symbol {
                    visible: kachel.e.link === true || kachel.e.netz === true
                    anchors {
                        right: parent.right
                        bottom: parent.bottom
                    }
                    name: kachel.e.netz ? "lan" : "arrow_outward"
                    groesse: 15
                }
            }
            Schrift {
                anchors {
                    top: oben.bottom
                    topMargin: 3
                    left: parent.left
                    right: parent.right
                    leftMargin: 8
                    rightMargin: 8
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                groesse: Optik.gross - 1
                lineHeight: 0.95
                text: Pfad.zeige(kachel.e.name)
            }
        }
    }

    component Kopf: Item {
        id: kopf
        property string text
        property string nach
        property bool rechts: false
        readonly property bool an: wurzel.ordner.sortierung === nach
        height: 30
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Sortieren nach: ", "Sort by: ") + text
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: kopf.rechts ? parent.width - width : 0
            spacing: 3
            Schrift {
                text: kopf.text
                groesse: Optik.klein
                leise: !kopf.an
            }
            Symbol {
                visible: kopf.an
                name: wurzel.ordner.absteigend ? "arrow_downward" : "arrow_upward"
                groesse: 13
                height: parent.height
            }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: {
                if (kopf.an)
                    Einstellungen.setze("dateien.absteigend", !wurzel.ordner.absteigend);
                else {
                    Einstellungen.setze("dateien.sortierung", kopf.nach);
                    Einstellungen.setze("dateien.absteigend", kopf.nach !== "name" && kopf.nach !== "art");
                }
            }
        }
    }
    readonly property int wGroesse: 84
    readonly property int wZeit: 138
    readonly property int wArt: width > 620 ? 104 : 0
    readonly property int wName: width - 24 - 34 - wGroesse - wZeit - wArt - 36
    readonly property var arten: ({
            ordner: Sprache.t("Ordner", "Folder"),
            bild: Sprache.t("Bild", "Image"),
            video: Sprache.t("Video", "Video"),
            musik: Sprache.t("Musik", "Audio"),
            text: Sprache.t("Text", "Text"),
            pdf: "PDF",
            archiv: Sprache.t("Archiv", "Archive"),
            dokument: Sprache.t("Dokument", "Document"),
            programm: Sprache.t("Programm", "Program"),
            kaputt: Sprache.t("Link ins Leere", "Broken link"),
            besonders: Sprache.t("Gerätedatei", "Special file"),
            datei: Sprache.t("Datei", "File")
        })
    Row {
        id: koepfe
        visible: !wurzel.symbole
        x: 12 + 34 + 8
        spacing: 12
        Kopf {
            width: wurzel.wName - 8
            text: Sprache.t("Name", "Name")
            nach: "name"
        }
        Kopf {
            width: wurzel.wGroesse
            rechts: true
            text: Sprache.t("Größe", "Size")
            nach: "groesse"
        }
        Kopf {
            width: wurzel.wZeit
            text: wurzel.ordner.papierkorb ? Sprache.t("Gelöscht am", "Deleted on") : Sprache.t("Geändert", "Modified")
            nach: "zeit"
        }
        Kopf {
            visible: wurzel.wArt > 0
            width: wurzel.wArt
            text: Sprache.t("Art", "Kind")
            nach: "art"
        }
    }
    ListView {
        id: zeilen
        visible: !wurzel.symbole
        anchors {
            fill: parent
            leftMargin: 12
            topMargin: 32
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        reuseItems: true
        model: wurzel.symbole ? 0 : wurzel.liste.length
        ScrollBar.vertical: Balken {}
        delegate: Eintrag {
            id: zeile
            width: ListView.view.width - 12
            height: 34
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                radius: 9
                color: zeile.gewaehlt ? Qt.alpha(Optik.akzent, 0.28) : zeile.beruehrt ? Optik.erhoben : "transparent"
                border.width: zeile.ziel || zeile.dran ? 2 : 0
                border.color: Optik.akzent
            }
            Item {
                x: 6
                width: 28
                height: parent.height
                Symbol {
                    anchors.centerIn: parent
                    visible: mini.status !== Image.Ready
                    name: Pfad.symbol(zeile.e.art)
                    voll: zeile.e.art === "ordner"
                    groesse: 20
                    color: zeile.e.art === "ordner" ? Optik.akzent : Optik.leise
                }
                Image {
                    id: mini
                    anchors.centerIn: parent
                    width: 26
                    height: 24
                    source: zeile.mitBild ? Pfad.url(zeile.ganz) : ""
                    sourceSize: Qt.size(52, 48)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                    autoTransform: true
                }
            }
            Row {
                x: 42
                height: parent.height
                spacing: 12
                Item {
                    width: wurzel.wName - 8
                    height: parent.height
                    Schrift {
                        id: name_
                        height: parent.height
                        width: Math.min(implicitWidth, parent.width * (wo.text === "" ? 1 : 0.6))
                        text: Pfad.zeige(zeile.e.name)
                        elide: Text.ElideMiddle
                    }
                    Schrift {
                        id: wo
                        anchors.left: name_.right
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        height: parent.height
                        leise: true
                        groesse: Optik.klein
                        elide: Text.ElideMiddle
                        // Im Papierkorb und bei Treffern aus Unterordnern: wo es lag oder liegt.
                        text: zeile.e.ursprung ? Pfad.zeige(Pfad.eltern(zeile.e.ursprung)) : wurzel.ordner.sucht && zeile.e.pfad ? Pfad.zeige(Pfad.eltern(zeile.e.pfad).slice(wurzel.ordner.pfad.length).replace(/^\//, "")) : ""
                    }
                }
                Schrift {
                    width: wurzel.wGroesse
                    height: parent.height
                    horizontalAlignment: Text.AlignRight
                    leise: true
                    text: zeile.e.art === "ordner" ? "–" : Pfad.groesse(zeile.e.groesse, Sprache.gebiet)
                }
                Schrift {
                    width: wurzel.wZeit
                    height: parent.height
                    leise: true
                    text: zeile.e.zeit ? new Date(zeile.e.zeit * 1000).toLocaleString(Sprache.gebiet, Locale.ShortFormat) : "–"
                }
                Schrift {
                    visible: wurzel.wArt > 0
                    width: wurzel.wArt
                    height: parent.height
                    leise: true
                    text: wurzel.arten[zeile.e.art] ?? ""
                }
            }
        }
    }

    Column {
        anchors.centerIn: parent
        width: Math.min(420, parent.width - 40)
        spacing: 10
        visible: wurzel.liste.length === 0 && (!wurzel.ordner.laedt || warte.lang)
        Symbol {
            width: parent.width
            groesse: 52
            color: wurzel.ordner.fehler !== "" ? Optik.warnung : Optik.leise
            name: wurzel.ordner.laedt ? "hourglass_empty" : wurzel.ordner.fehler !== "" ? "folder_off" : wurzel.ordner.papierkorb ? "delete" : wurzel.ordner.filter !== "" ? "search_off" : "folder_open"
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            leise: wurzel.ordner.fehler === ""
            text: wurzel.ordner.laedt ? Sprache.t("Wird gelesen …", "Reading …") + (wurzel.ordner.gelesen > 0 ? " " + wurzel.ordner.gelesen : "") : wurzel.ordner.fehler !== "" ? wurzel.ordner.fehler : wurzel.ordner.papierkorb ? Sprache.t("Der Papierkorb ist leer.", "The trash is empty.") : wurzel.ordner.filter !== "" ? (wurzel.ordner.sucht ? Sprache.t("Nichts gefunden.", "Nothing found.") : Sprache.t("Nichts gefunden. Enter sucht auch in den Unterordnern.", "Nothing found. Enter also searches the subfolders.")) : Sprache.t("Dieser Ordner ist leer.", "This folder is empty.")
        }
        Knopf {
            visible: wurzel.ordner.fehler !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "refresh"
            text: Sprache.t("Noch einmal", "Try again")
            onGedrueckt: wurzel.ordner.neuLaden()
        }
    }
    Timer {
        id: warte
        property bool lang: false
        interval: 400
        running: wurzel.ordner.laedt
        onRunningChanged: if (running)
            lang = false
        onTriggered: lang = true
    }
}
