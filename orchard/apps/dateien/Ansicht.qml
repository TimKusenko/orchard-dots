import QtQuick
import QtQuick.Controls
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

// Der Inhalt des Ordners als Symbole, als Liste oder in Spalten. Alle zeigen nur, was sichtbar ist;
// 10.000 Einträge kosten deshalb nicht mehr als 50.
FocusScope {
    id: wurzel

    required property var ordner
    property var geschnitten: ({})
    readonly property bool symbole: ordner.ansicht === "symbole"
    readonly property bool inSpalten: ordner.ansicht === "spalten" && !ordner.sucht && !ordner.papierkorb && !ordner.archiv
    readonly property int groesse: Math.max(48, Math.min(192, Einstellungen.wert("dateien.symbolGroesse", 80)))
    readonly property bool bilder: Einstellungen.wert("dateien.vorschaubilder", true)
    readonly property bool streifen: Einstellungen.wert("dateien.streifen", true) && ordner.gruppierung === "aus" // in Gruppen wäre es unruhig
    // Wie viele Einträge jede Gruppe hat (nur wenn gruppiert wird), für den Kopf über der Gruppe.
    readonly property var gruppenZahl: {
        const z = {};
        if (ordner.gruppierung !== "aus")
            for (const e of liste) {
                const g = ordner.gruppeVon(e);
                z[g] = (z[g] ?? 0) + 1;
            }
        return z;
    }
    // Strg+Mausrad, Strg+Plus/Minus/0: Symbole größer oder kleiner (in Achterschritten, wie der Regler).
    function zoom(um) {
        const g = um === 0 ? 80 : Math.max(48, Math.min(192, groesse + um * 8));
        if (g !== groesse)
            Einstellungen.setze("dateien.symbolGroesse", g);
    }
    readonly property var liste: ordner.liste
    readonly property int spalten: symbole ? Math.max(1, Math.floor((width - 24) / (groesse + 52))) : 1
    readonly property var sicht: symbole ? gitter : inSpalten ? spaltenAnsicht.aktuell : zeilen
    signal oeffne(var eintrag)
    signal menue(real x, real y, bool aufEintrag)
    signal abgelegt(var daten, string ziel, real x, real y)
    signal neuerOrdner
    signal einfuegen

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
        if (inSpalten && e.key === Qt.Key_Left && !(e.modifiers & Qt.AltModifier)) {
            o.hoch();
            return true;
        }
        if (inSpalten && e.key === Qt.Key_Right && o.gewaehlt.length === 1 && o.gewaehlt[0].art === "ordner") {
            o.gehe(o.ganz(o.gewaehlt[0]));
            return true;
        }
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
        property real oben: 0 // Platz für einen Gruppenkopf über dem Eintrag
        property bool _spaeter: false
        opacity: wurzel.geschnitten[ganz] ? 0.45 : e.name.startsWith(".") ? 0.7 : 1
        Accessible.role: Accessible.ListItem
        Accessible.name: Pfad.zeige(e.name)
        Accessible.selected: gewaehlt

        MouseArea {
            id: maus
            anchors.fill: parent
            anchors.topMargin: eintrag.oben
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
            enabled: !wurzel.ordner.papierkorb && !wurzel.ordner.archiv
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
            anchors.topMargin: eintrag.oben
            enabled: eintrag.e.art === "ordner" && !wurzel.ordner.papierkorb && !wurzel.ordner.archiv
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
    WheelHandler {
        acceptedModifiers: Qt.ControlModifier
        enabled: wurzel.symbole
        onWheel: r => wurzel.zoom(r.angleDelta.y > 0 ? 1 : -1)
    }
    // Beim Ziehen über die freie Fläche: ein Akzentrahmen und wohin es geht. Über einem Ordner zeigt der Ordner selbst.
    Rectangle {
        anchors.fill: parent
        anchors.margins: 6
        z: 5
        visible: flaeche.containsDrag
        radius: 14
        color: Qt.alpha(Optik.akzent, 0.05)
        border.width: 2
        border.color: Qt.alpha(Optik.akzent, 0.8)
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            width: ablegenText.implicitWidth + 44
            height: 34
            radius: 17
            color: Optik.akzent
            Symbol {
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                name: "download"
                groesse: 18
                color: Optik.aufAkzent
            }
            Schrift {
                id: ablegenText
                x: 34
                anchors.verticalCenter: parent.verticalCenter
                color: Optik.aufAkzent
                font.weight: Font.DemiBold
                text: Sprache.t("In „%1“ ablegen", "Drop into “%1”").arg(Pfad.zeige(Pfad.name(wurzel.ordner.pfad)))
            }
        }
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
        cellHeight: wurzel.groesse + 58
        model: wurzel.symbole ? wurzel.liste.length : 0
        ScrollBar.vertical: Balken {}
        delegate: Eintrag {
            id: kachel
            width: GridView.view.cellWidth
            height: GridView.view.cellHeight
            // Ruhig: die Fläche um das Bild hebt sich nur leicht ab; gewählt trägt der Name eine Akzent-Pille.
            Rectangle {
                id: flaecheK
                anchors.horizontalCenter: parent.horizontalCenter
                y: 3
                width: Math.min(parent.width - 6, wurzel.groesse + 28)
                height: wurzel.groesse + 12
                radius: Math.min(14, 6 + wurzel.groesse / 12)
                color: kachel.ziel ? Qt.alpha(Optik.akzent, 0.22) : kachel.gewaehlt ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.07)) : kachel.beruehrt ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035)) : "transparent"
                border.width: kachel.ziel ? 2 : 0
                border.color: Optik.akzent
            }
            Item {
                id: oben
                y: 9
                anchors.horizontalCenter: parent.horizontalCenter
                width: wurzel.groesse + 20
                height: wurzel.groesse
                Ordnerbild {
                    visible: kachel.e.art === "ordner"
                    anchors.centerIn: parent
                    groesse: wurzel.groesse
                    farbe: Farbe.farbe(kachel.e.farbe ?? "", Optik.akzent, Optik.dunkel)
                    symbol: kachel.e.symbol ?? ""
                }
                Symbol {
                    anchors.centerIn: parent
                    visible: foto.status !== Image.Ready && kachel.e.art !== "ordner"
                    name: Pfad.symbol(kachel.e.art)
                    groesse: Math.round(wurzel.groesse * 0.8)
                    color: Optik.leise
                }
                // Feine Kante um das Vorschaubild, damit helle Bilder nicht im Grund verschwimmen (kein Effekt, nur ein Rahmen).
                Rectangle {
                    visible: foto.status === Image.Ready
                    anchors.centerIn: parent
                    width: foto.paintedWidth + 2
                    height: foto.paintedHeight + 2
                    radius: 3
                    color: "transparent"
                    border.width: 1
                    border.color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.14)
                    z: 1
                }
                Image {
                    id: foto
                    anchors.centerIn: parent
                    width: parent.width - 4
                    height: parent.height - 4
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
                    z: 2
                }
                Punkte {
                    anchors {
                        left: parent.left
                        bottom: parent.bottom
                        leftMargin: 4
                    }
                    tags: kachel.e.tags ?? []
                    z: 2
                }
            }
            Rectangle {
                // Akzent-Pille hinter dem Namen (gewählt) – Tastaturrahmen als Ring darum
                visible: kachel.gewaehlt || kachel.dran
                anchors.horizontalCenter: kachelName.horizontalCenter
                y: kachelName.y - 3
                width: Math.min(parent.width - 6, kachelName.contentWidth + 18)
                height: kachelName.contentHeight + 6
                radius: Math.min(10, height / 2)
                color: kachel.gewaehlt ? Optik.akzent : "transparent"
                border.width: kachel.dran && !kachel.gewaehlt ? 2 : 0 // gewählt reicht die Pille selbst
                border.color: Optik.akzent
            }
            Schrift {
                id: kachelName
                anchors {
                    top: oben.bottom
                    topMargin: 8
                    left: parent.left
                    right: parent.right
                    leftMargin: 11
                    rightMargin: 11
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 2
                stufe: "text"
                lineHeight: 0.95
                color: kachel.gewaehlt ? Optik.aufAkzent : Optik.text
                font.weight: kachel.gewaehlt ? Font.DemiBold : Font.Normal
                text: Pfad.zeige(kachel.e.name)
            }
        }
    }

    // Farbmarkierungen als kleine, überlappende Punkte – wie Etiketten am Rand.
    component Punkte: Row {
        property var tags: []
        visible: tags.length > 0
        spacing: -4
        Repeater {
            model: parent.tags
            Rectangle {
                required property string modelData
                width: 11
                height: 11
                radius: 5.5
                color: Farbe.farbe(modelData, Optik.akzent, Optik.dunkel)
                border.width: 1.5
                border.color: Optik.grund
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
                stufe: "klein"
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
        visible: !wurzel.symbole && !wurzel.inSpalten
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
        visible: !wurzel.symbole && !wurzel.inSpalten
        anchors {
            fill: parent
            leftMargin: 12
            topMargin: 32
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        acceptedButtons: Qt.NoButton
        reuseItems: true
        model: wurzel.symbole || wurzel.inSpalten ? 0 : wurzel.liste.length
        ScrollBar.vertical: Balken {}
        delegate: Eintrag {
            id: zeile
            // Gruppenkopf über dem ersten Eintrag jeder Gruppe (Einstellung „Gruppieren“)
            readonly property string gruppe: wurzel.ordner.gruppierung === "aus" ? "" : wurzel.ordner.gruppeVon(e)
            readonly property bool kopfDa: gruppe !== "" && (index === 0 || wurzel.ordner.gruppeVon(wurzel.liste[index - 1] ?? {}) !== gruppe)
            width: ListView.view.width - 12
            height: 34 + oben
            oben: kopfDa ? (index === 0 ? 34 : 44) : 0
            Item {
                visible: zeile.kopfDa
                width: parent.width
                height: zeile.oben
                Schrift {
                    id: gruppenTitel
                    x: 8
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 7
                    stufe: "abschnitt"
                    leise: false
                    text: wurzel.ordner.gruppenName(zeile.gruppe)
                }
                Schrift {
                    anchors.left: gruppenTitel.right
                    anchors.leftMargin: 8
                    anchors.baseline: gruppenTitel.baseline
                    stufe: "klein"
                    text: wurzel.gruppenZahl[zeile.gruppe] ?? ""
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 2
                    x: 8
                    width: parent.width - 16
                    height: 1
                    color: Optik.linie
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.topMargin: zeile.oben + 1
                anchors.bottomMargin: 1
                radius: 9
                // Zebrastreifen (Einstellung): jede zweite Zeile ein Hauch dunkler, damit das Auge in der Zeile bleibt.
                color: zeile.ziel ? Qt.alpha(Optik.akzent, 0.22) : zeile.gewaehlt ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.3 : 0.22) : zeile.beruehrt ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.05)) : wurzel.streifen && zeile.index % 2 === 1 ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.028) : Qt.rgba(0, 0, 0, 0.025)) : "transparent"
                border.width: zeile.ziel || zeile.dran ? 2 : 0
                border.color: Optik.akzent
            }
            Item {
                x: 6
                y: zeile.oben
                width: 28
                height: 34
                Symbol {
                    anchors.centerIn: parent
                    visible: mini.status !== Image.Ready
                    name: zeile.e.art === "ordner" && zeile.e.symbol ? zeile.e.symbol : Pfad.symbol(zeile.e.art)
                    voll: zeile.e.art === "ordner"
                    groesse: 20
                    color: zeile.e.art === "ordner" ? Farbe.farbe(zeile.e.farbe ?? "", Optik.akzent, Optik.dunkel) : Optik.leise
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
                y: zeile.oben
                height: 34
                spacing: 12
                Item {
                    width: wurzel.wName - 8
                    height: parent.height
                    Schrift {
                        id: name_
                        height: parent.height
                        width: Math.min(implicitWidth, parent.width * (wo.text === "" ? 1 : 0.6) - (punkte.visible ? punkte.width + 8 : 0))
                        text: Pfad.zeige(zeile.e.name)
                        elide: Text.ElideMiddle
                    }
                    Punkte {
                        id: punkte
                        anchors.left: name_.right
                        anchors.leftMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        tags: zeile.e.tags ?? []
                    }
                    Schrift {
                        id: wo
                        anchors.left: punkte.visible ? punkte.right : name_.right
                        anchors.right: parent.right
                        anchors.leftMargin: 10
                        height: parent.height
                        stufe: "klein"
                        elide: Text.ElideMiddle
                        // Im Papierkorb und bei Treffern aus Unterordnern: wo es lag oder liegt.
                        text: zeile.e.ursprung ? Pfad.zeige(Pfad.eltern(zeile.e.ursprung)) : wurzel.ordner.sucht && zeile.e.pfad ? Pfad.zeige(Pfad.eltern(zeile.e.pfad).slice(wurzel.ordner.pfad.length).replace(/^\//, "")) : wurzel.ordner.sammlung && zeile.e.pfad ? ((d, h) => h !== "" && (d === h || d.startsWith(h + "/")) ? "~" + d.slice(h.length) : d)(Pfad.zeige(Pfad.eltern(zeile.e.pfad)), Quickshell.env("HOME") || "") : ""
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
                    text: wurzel.ordner.datum(zeile.e.zeit)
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

    // Spalten: links die übergeordneten Ordner, dann dieser Ordner, rechts eine Vorschau der Auswahl.
    component SpaltenZeile: Rectangle {
        id: sz
        required property var e
        property bool an: false
        property bool dran: false
        property bool ueber: false
        signal geklickt
        signal doppelt
        height: 30
        radius: 8
        color: an ? Qt.alpha(Optik.akzent, dran ? 0.32 : 0.16) : szMaus.containsMouse || ueber ? Optik.erhoben : "transparent"
        Symbol {
            id: szBild
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            name: sz.e.art === "ordner" && sz.e.symbol ? sz.e.symbol : Pfad.symbol(sz.e.art)
            voll: sz.e.art === "ordner"
            groesse: 18
            color: sz.e.art === "ordner" ? Farbe.farbe(sz.e.farbe ?? "", Optik.akzent, Optik.dunkel) : Optik.leise
        }
        Schrift {
            anchors {
                left: szBild.right
                right: szPunkte.visible ? szPunkte.left : pfeil.left
                leftMargin: 8
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            text: Pfad.zeige(sz.e.name)
            elide: Text.ElideMiddle
        }
        Punkte {
            id: szPunkte
            anchors.right: pfeil.visible ? pfeil.left : parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            tags: sz.e.tags ?? []
        }
        Symbol {
            id: pfeil
            anchors.right: parent.right
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            visible: sz.e.art === "ordner"
            name: "chevron_right"
            groesse: 16
            color: Optik.leise
        }
        MouseArea {
            id: szMaus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: sz.geklickt()
            onDoubleClicked: sz.doppelt()
        }
    }
    // Eine fremde Spalte liest ihren Ordner selbst (nur lesen, ohne Auswahl).
    component SpalteFremd: Item {
        id: sf
        property string pfad: ""
        property string markiert: ""
        property var eintraege: []
        property var _neu: []
        onPfadChanged: {
            eintraege = [];
            if (pfad !== "")
                sfRuf.rufe(["orchard-dateien", "liste", "-"], Pfad.json({ pfad: pfad, versteckt: wurzel.ordner.zeigeVersteckte }));
        }
        Ruf {
            id: sfRuf
            onZeile: o => {
                if (o.eintraege)
                    sf._neu = sf._neu.concat(o.eintraege);
            }
            onFertig: {
                sf.eintraege = sf._neu;
                sf._neu = [];
            }
        }
        ListView {
            id: sfListe
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            spacing: 1
            model: sf.eintraege
            ScrollBar.vertical: Balken {}
            delegate: SpaltenZeile {
                required property var modelData
                width: ListView.view.width - 4
                e: modelData
                an: modelData.name === sf.markiert
                onGeklickt: wurzel.ordner.gehe(modelData.art === "ordner" ? Pfad.kind(sf.pfad, modelData.name) : sf.pfad, modelData.art === "ordner" ? "" : modelData.name)
                onDoppelt: if (modelData.art !== "ordner")
                    wurzel.oeffne(Object.assign({}, modelData, { pfad: Pfad.kind(sf.pfad, modelData.name) }))
            }
            onCountChanged: {
                const i = sf.eintraege.findIndex(x => x.name === sf.markiert);
                if (i >= 0)
                    positionViewAtIndex(i, ListView.Contain);
            }
        }
    }
    Item {
        id: spaltenAnsicht
        property alias aktuell: aktuellListe
        visible: wurzel.inSpalten
        anchors.fill: parent
        anchors.leftMargin: 12
        readonly property int breite: 240
        readonly property var kette: {
            const p = wurzel.ordner.pfad, heim = wurzel.heim;
            const basis = heim !== "" && Pfad.in_(p, heim) ? heim : "/";
            const l = [];
            let x = p;
            while (x !== basis && x !== "/" && x.length > basis.length) {
                x = Pfad.eltern(x);
                l.unshift(x);
            }
            const platz = Math.max(0, Math.floor((width - 2 * breite) / breite) - 0);
            return l.slice(Math.max(0, l.length - Math.min(platz, 3)));
        }
        Row {
            anchors.fill: parent
            Repeater {
                model: wurzel.inSpalten ? spaltenAnsicht.kette : []
                Row {
                    id: vorfahr
                    required property string modelData
                    required property int index
                    height: spaltenAnsicht.height
                    SpalteFremd {
                        width: spaltenAnsicht.breite
                        height: parent.height
                        pfad: vorfahr.modelData
                        markiert: Pfad.name(vorfahr.index + 1 < spaltenAnsicht.kette.length ? spaltenAnsicht.kette[vorfahr.index + 1] : wurzel.ordner.pfad)
                    }
                    Rectangle {
                        width: 1
                        height: parent.height
                        color: Optik.linie
                    }
                }
            }
            ListView {
                id: aktuellListe
                width: spaltenAnsicht.breite
                height: parent.height
                topMargin: 6
                bottomMargin: 6
                leftMargin: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                acceptedButtons: Qt.NoButton
                spacing: 1
                model: wurzel.inSpalten ? wurzel.liste.length : 0
                ScrollBar.vertical: Balken {}
                delegate: Eintrag {
                    id: spz
                    width: ListView.view.width - 10
                    height: 30
                    SpaltenZeile {
                        anchors.fill: parent
                        e: spz.e
                        an: spz.gewaehlt
                        dran: true
                        ueber: spz.beruehrt
                        border.width: spz.ziel || spz.dran ? 2 : 0
                        border.color: Optik.akzent
                        opacity: 1
                        enabled: false // Maus geht an den Eintrag (Auswahl, Ziehen, Menü)
                    }
                }
            }
            Rectangle {
                width: 1
                height: parent.height
                color: Optik.linie
            }
            // Vorschau: Inhalt eines gewählten Ordners oder Angaben zur Datei
            Item {
                id: vorschauSpalte
                readonly property var e: wurzel.ordner.gewaehlt.length === 1 ? wurzel.ordner.gewaehlt[0] : null
                readonly property string ganz: e ? wurzel.ordner.ganz(e) : ""
                width: Math.max(spaltenAnsicht.breite, spaltenAnsicht.width - x)
                height: parent.height
                SpalteFremd {
                    anchors.fill: parent
                    visible: vorschauSpalte.e?.art === "ordner"
                    pfad: visible ? vorschauSpalte.ganz : ""
                }
                Column {
                    visible: vorschauSpalte.e !== null && vorschauSpalte.e.art !== "ordner"
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 40, 320)
                    spacing: 8
                    Item {
                        width: parent.width
                        height: 150
                        Symbol {
                            anchors.centerIn: parent
                            visible: vorschauBild.status !== Image.Ready
                            name: Pfad.symbol(vorschauSpalte.e?.art ?? "")
                            groesse: 96
                            color: Optik.leise
                        }
                        Image {
                            id: vorschauBild
                            anchors.fill: parent
                            source: vorschauSpalte.e?.art === "bild" && !wurzel.ordner.netz && (vorschauSpalte.e?.groesse ?? 0) < 40e6 ? Pfad.url(vorschauSpalte.ganz) : ""
                            sourceSize: Qt.size(480, 300)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            cache: false
                            autoTransform: true
                        }
                    }
                    Schrift {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: Pfad.zeige(vorschauSpalte.e?.name ?? "")
                        font.weight: Font.DemiBold
                        wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                        maximumLineCount: 3
                    }
                    Schrift {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        stufe: "klein"
                        text: vorschauSpalte.e ? [wurzel.arten[vorschauSpalte.e.art] ?? "", Pfad.groesse(vorschauSpalte.e.groesse, Sprache.gebiet), vorschauSpalte.e.zeit ? wurzel.ordner.datum(vorschauSpalte.e.zeit) : ""].filter(t => t !== "").join("  ·  ") : ""
                    }
                    Knopf {
                        anchors.horizontalCenter: parent.horizontalCenter
                        symbol: "open_in_new"
                        text: Sprache.t("Öffnen", "Open")
                        onGedrueckt: wurzel.oeffne(vorschauSpalte.e)
                    }
                }
            }
        }
    }
    readonly property string heim: Quickshell.env("HOME") || ""

    // Leerzustand wie in allen Programmen: Symbol, Titel, ein Satz, bei Fehlern ein Knopf.
    Leer {
        id: leer
        anchors.centerIn: parent
        visible: wurzel.liste.length === 0 && !wurzel.inSpalten && (!wurzel.ordner.laedt || warte.lang)
        readonly property var o: wurzel.ordner
        warnt: o.fehler !== ""
        symbol: o.laedt ? "hourglass_empty" : o.fehler !== "" ? "folder_off" : o.papierkorb ? "delete" : o.filter !== "" ? "search_off" : "folder_open"
        titel: o.laedt ? Sprache.t("Wird gelesen …", "Reading …") + (o.gelesen > 0 ? " " + o.gelesen : "") : o.fehler !== "" ? Sprache.t("Ordner nicht lesbar", "Folder cannot be read") : o.papierkorb ? Sprache.t("Der Papierkorb ist leer", "The trash is empty") : o.filter !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Dieser Ordner ist leer", "This folder is empty")
        // Gleich das Naheliegende anbieten: neu laden, tiefer suchen oder im leeren Ordner etwas anlegen.
        readonly property bool frei: !o.laedt && o.fehler === "" && o.filter === "" && o.schreibbar && !o.papierkorb && !o.sammlung && !o.archiv && !o.sucht
        text: o.laedt ? "" : o.fehler !== "" ? o.fehler : o.filter !== "" && !o.sucht ? Sprache.t("Auch in den Unterordnern suchen? (Enter)", "Also search the subfolders? (Enter)") : frei ? Sprache.t("Zieh Dateien hierher oder leg einen Ordner an.", "Drag files here or create a folder.") : ""
        knopf: o.fehler !== "" ? Sprache.t("Noch einmal", "Try again") : o.filter !== "" && !o.sucht && !o.laedt ? Sprache.t("Unterordner durchsuchen", "Search subfolders") : frei ? Sprache.t("Neuer Ordner", "New folder") : ""
        knopfSymbol: o.fehler !== "" ? "refresh" : o.filter !== "" ? "manage_search" : "create_new_folder"
        onGedrueckt: o.fehler !== "" ? o.neuLaden() : o.filter !== "" ? o.suche() : wurzel.neuerOrdner()
        Knopf {
            visible: leer.frei
            implicitHeight: 36
            symbol: "content_paste"
            text: Sprache.t("Einfügen", "Paste")
            onGedrueckt: wurzel.einfuegen()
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
