import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import "../../apps/dateien" as D
import "../../apps/dateien/Pfad.js" as Pfad

// Dateien und Ordner aus ~/Schreibtisch (XDG_DESKTOP_DIR) als Symbole auf dem Hintergrund, keine Programme.
// Raster von oben links, Spalte für Spalte; verschobene Symbole merken ihren Platz (schreibtisch.orte).
// Ziehen gibt text/uri-list heraus (auch an Dateien), Ablegen von außen verschiebt hierher, auf einen Ordner hinein.
// Lädt nur, wenn Einstellungen → Widgets → „Dateien auf dem Schreibtisch“ an ist. Der Ordner wird ohne
// eigenen Prozess beobachtet (FolderListModel).
Item {
    id: wurzel

    property string ordner: ""
    property var bildschirm: null
    property var gewaehlt: ({}) // Name → true
    readonly property int zelleB: ({ klein: 80, mittel: 96, gross: 120 })[Einstellungen.wert("schreibtisch.groesse", "mittel")] ?? 96
    readonly property int zelleH: zelleB + 10
    readonly property int bild: Math.round(zelleB * 0.52)
    readonly property int oben: Flaechen.obenBelegt + 14
    readonly property int zeilen: Math.max(1, Math.floor((height - oben - Flaechen.untenBelegt - 100) / zelleH))
    readonly property int spalten: Math.max(1, Math.floor((width - 32) / zelleB))
    property var eintraege: []

    // orchard-ordner ist die eine Stelle für Ordnernamen (Schreibtisch/Desktop, user-dirs).
    Component.onCompleted: ortSuche.running = true
    Process {
        id: ortSuche
        command: ["orchard-ordner", "DESKTOP", "--anlegen"]
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p.startsWith("/"))
                    wurzel.ordner = p;
            }
        }
    }

    FolderListModel {
        id: modell
        folder: wurzel.ordner !== "" ? "file://" + wurzel.ordner : ""
        showDirsFirst: true
        showDotAndDotDot: false
        showHidden: false
        sortField: FolderListModel.Name
        onCountChanged: Qt.callLater(wurzel.baue)
        onStatusChanged: Qt.callLater(wurzel.baue)
    }
    // Programme (.desktop) bleiben weg: auf dem Schreibtisch liegen nur Dateien.
    function baue() {
        const l = [];
        for (let i = 0; i < modell.count; i++) {
            const n = modell.get(i, "fileName");
            if (/\.desktop$/i.test(n))
                continue;
            l.push({ name: n, pfad: modell.get(i, "filePath"), ordner: modell.get(i, "fileIsDir"), endung: String(modell.get(i, "fileSuffix")).toLowerCase(), groesse: modell.get(i, "fileSize") });
        }
        eintraege = l;
    }
    // Plätze: gemerkte zuerst (wenn frei und im Raster), dann die übrigen in die ersten freien Felder.
    readonly property var plaetze: {
        const orte = Einstellungen.wert("schreibtisch.orte", {}) ?? {};
        const belegt = {}, o = {};
        for (const e of eintraege) {
            const p = orte[e.name];
            if (p && p[0] < spalten && p[1] < zeilen && !belegt[p[0] + "," + p[1]]) {
                belegt[p[0] + "," + p[1]] = e.name;
                o[e.name] = p;
            }
        }
        let i = 0;
        for (const e of eintraege) {
            if (o[e.name])
                continue;
            while (belegt[Math.floor(i / zeilen) + "," + (i % zeilen)] && i < spalten * zeilen)
                i++;
            const p = [Math.floor(i / zeilen), i % zeilen];
            belegt[p[0] + "," + p[1]] = e.name;
            o[e.name] = p;
        }
        return o;
    }
    function feld(x, y) {
        return [Math.max(0, Math.min(spalten - 1, Math.floor((x - 16) / zelleB))), Math.max(0, Math.min(zeilen - 1, Math.floor((y - oben) / zelleH)))];
    }
    function anFeld(f) {
        for (const n in plaetze)
            if (plaetze[n][0] === f[0] && plaetze[n][1] === f[1])
                return eintraege.find(e => e.name === n);
        return undefined;
    }
    function merkeOrte(neu) {
        const orte = Object.assign({}, plaetze, neu);
        const da = {};
        for (const e of eintraege)
            if (orte[e.name])
                da[e.name] = orte[e.name];
        Einstellungen.setze("schreibtisch.orte", da);
    }
    function auswahl() {
        return eintraege.filter(e => gewaehlt[e.name]);
    }
    function waehle(e, dazu) {
        const g = dazu ? Object.assign({}, gewaehlt) : {};
        if (dazu && g[e.name])
            delete g[e.name];
        else
            g[e.name] = true;
        gewaehlt = g;
    }

    // --- Aktionen ---
    function oeffne(e) {
        if (e.ordner)
            Quickshell.execDetached(["orchard-app", "dateien", e.pfad]);
        else
            tun.rufe(["orchard-dateien", "oeffne", "-"], Pfad.json({ pfade: [e.pfad] }));
    }
    function melde(t) {
        meldung.text = t;
        meldung.opacity = 1;
        meldungWeg.restart();
    }
    function hinein(uris, ziel) {
        const pfade = uris.map(u => decodeURIComponent(u.replace(/^file:\/\//, ""))).filter(p => p !== ziel && p.replace(/\/[^\/]+$/, "") !== ziel);
        if (pfade.length === 0)
            return;
        // Aus dem eigenen Ordner verschieben (ein Laufwerk); von woanders verschiebt orchard-dateien sicher (prüft vor dem Löschen).
        arbeit.rufe(["orchard-dateien", "verschiebe", "-"], Pfad.json({ pfade: pfade, ziel: ziel }));
    }
    function neuerOrdner() {
        ueberAuf(() => eingabe.frage(Sprache.t("Neuer Ordner", "New folder"), Sprache.t("Neuer Ordner", "New folder"), Sprache.t("Anlegen", "Create"), n => arbeit.rufe(["orchard-dateien", "neu", "-"], Pfad.json({ ordner: wurzel.ordner, name: n }))));
    }
    function umbenennen(e) {
        ueberAuf(() => eingabe.frage(Sprache.t("Umbenennen", "Rename"), e.name, Sprache.t("Umbenennen", "Rename"), (n, gleich) => {
            if (gleich)
                return;
            const orte = Einstellungen.wert("schreibtisch.orte", {}) ?? {};
            if (wurzel.plaetze[e.name]) // der neue Name behält den Platz
                Einstellungen.setze("schreibtisch.orte", Object.assign({}, orte, { [n]: wurzel.plaetze[e.name] }));
            arbeit.rufe(["orchard-dateien", "benenne", "-"], Pfad.json({ pfad: e.pfad, name: n }));
        }, e.ordner ? e.name.length : Math.max(0, e.name.lastIndexOf(".")) || e.name.length));
    }
    function wegwerfen(liste) {
        if (liste.length > 0)
            arbeit.rufe(["orchard-dateien", "papierkorb", "-"], Pfad.json({ pfade: liste.map(e => e.pfad) }));
    }
    function einfuegen() {
        ablage.rufe(["orchard-dateien", "ablage-lies", "-"], "{}");
    }
    function menueLeer(x, y) {
        ueberAuf(() => menue.zeige(x, y, [
            { symbol: "create_new_folder", text: Sprache.t("Neuer Ordner …", "New folder …"), tun: () => neuerOrdner() },
            { symbol: "content_paste", text: Sprache.t("Einfügen", "Paste"), tun: () => einfuegen() },
            { symbol: "grid_view", text: Sprache.t("Aufräumen", "Clean up"), tun: () => Einstellungen.setze("schreibtisch.orte", {}) },
            null,
            { symbol: "folder_open", text: Sprache.t("Schreibtisch in Dateien öffnen", "Open desktop in Files"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ordner]) },
            { symbol: "wallpaper", text: Sprache.t("Hintergrund ändern …", "Change wallpaper …"), tun: () => Flaechen.oeffne("bilder") }
        ]));
    }
    function menueSymbol(e, x, y) {
        if (!gewaehlt[e.name])
            waehle(e, false);
        const l = auswahl();
        ueberAuf(() => menue.zeige(x, y, [
            { symbol: "open_in_new", text: Sprache.t("Öffnen", "Open"), tun: () => l.forEach(oeffne) },
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), aus: l.length !== 1, tun: () => umbenennen(l[0]) },
            { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), tun: () => tun.rufe(["orchard-dateien", "ablage-setze", "-"], Pfad.json({ pfade: l.map(x => x.pfad) })) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to Trash"), gefahr: true, tun: () => wegwerfen(l) }
        ]));
    }

    Ruf {
        id: tun
        onFertig: (code, m) => code !== 0 && wurzel.melde(m)
    }
    Ruf {
        id: arbeit
        reihe: true
        onFertig: (code, m) => code !== 0 && wurzel.melde(m)
    }
    Ruf {
        id: ablage
        onZeile: o => {
            if (o.pfade && o.pfade.length > 0)
                arbeit.rufe(["orchard-dateien", o.schneiden ? "verschiebe" : "kopiere", "-"], Pfad.json({ pfade: o.pfade, ziel: wurzel.ordner }));
            else if (o.pfade)
                wurzel.melde(Sprache.t("In der Zwischenablage sind keine Dateien.", "There are no files on the clipboard."));
        }
        onFertig: (code, m) => code !== 0 && wurzel.melde(m)
    }

    // Leere Fläche: Klick hebt die Auswahl auf, Rechtsklick öffnet das Menü.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => {
            wurzel.gewaehlt = {};
            if (m.button === Qt.RightButton)
                wurzel.menueLeer(m.x, m.y);
        }
    }
    // Ablegen: eigene Symbole bekommen einen neuen Platz (auf einem Ordner: hinein), fremde Dateien kommen hierher.
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            const uris = d.getDataAsString("text/uri-list").split(/\r?\n/).filter(u => u.startsWith("file:"));
            d.accept(Qt.CopyAction);
            const f = wurzel.feld(d.x, d.y), unter = wurzel.anFeld(f);
            if (d.source && d.source.schreibtischName !== undefined) {
                if (unter && unter.ordner && !wurzel.gewaehlt[unter.name])
                    return wurzel.hinein(uris, unter.pfad);
                const von = wurzel.plaetze[d.source.schreibtischName], neu = {};
                for (const e of wurzel.auswahl()) {
                    const p = wurzel.plaetze[e.name];
                    neu[e.name] = [Math.max(0, Math.min(wurzel.spalten - 1, p[0] + f[0] - von[0])), Math.max(0, Math.min(wurzel.zeilen - 1, p[1] + f[1] - von[1]))];
                }
                // Liegt dort schon etwas, tauscht es den Platz.
                if (unter && !wurzel.gewaehlt[unter.name] && wurzel.auswahl().length === 1)
                    neu[unter.name] = von;
                wurzel.merkeOrte(neu);
            } else if (uris.length > 0)
                wurzel.hinein(uris, unter && unter.ordner ? unter.pfad : wurzel.ordner);
        }
    }

    Repeater {
        model: wurzel.eintraege
        Item {
            id: symbol
            required property var modelData
            readonly property string schreibtischName: modelData.name
            readonly property var platz: wurzel.plaetze[modelData.name] ?? [0, 0]
            readonly property bool an: !!wurzel.gewaehlt[modelData.name]
            readonly property bool istBild: ["png", "jpg", "jpeg", "webp", "gif", "bmp", "svg"].indexOf(modelData.endung) >= 0 && modelData.groesse < 20e6
            x: 16 + platz[0] * wurzel.zelleB
            y: wurzel.oben + platz[1] * wurzel.zelleH
            width: wurzel.zelleB
            height: wurzel.zelleH
            Behavior on x {
                enabled: Bewegung.an
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: Bewegung.an
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutCubic
                }
            }
            Rectangle {
                id: grund
                x: (parent.width - width) / 2
                y: 2
                width: wurzel.bild + 16
                height: wurzel.bild + 12
                radius: 12
                color: symbol.an ? Qt.rgba(1, 1, 1, 0.22) : maus.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
            }
            Item {
                id: bildchen
                width: wurzel.bild
                height: wurzel.bild
                x: (parent.width - width) / 2
                y: 8
                D.Ordnerbild {
                    visible: symbol.modelData.ordner
                    anchors.centerIn: parent
                    groesse: wurzel.bild * 1.15
                    farbe: Optik.akzent
                }
                Image {
                    visible: symbol.istBild
                    anchors.fill: parent
                    source: symbol.istBild ? "file://" + symbol.modelData.pfad : ""
                    sourceSize: Qt.size(wurzel.bild * 2, wurzel.bild * 2)
                    fillMode: Image.PreserveAspectFit
                    asynchronous: true
                    cache: false
                }
                Rectangle {
                    visible: !symbol.modelData.ordner && !symbol.istBild
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width * 0.78
                    height: parent.height
                    radius: 8
                    color: Optik.dunkel ? "#f2f3f5" : "#ffffff"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.12)
                    Symbol {
                        anchors.centerIn: parent
                        name: wurzel.symbolFuer(symbol.modelData.endung)
                        groesse: Math.round(wurzel.bild * 0.42)
                        color: "#5f6675"
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 3
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: symbol.modelData.endung !== "" && symbol.modelData.endung.length <= 4
                        text: symbol.modelData.endung.toUpperCase()
                        font.family: Optik.schrift
                        font.pixelSize: Math.max(8, Math.round(wurzel.bild * 0.16))
                        font.weight: Font.Bold
                        color: "#8a94a6"
                    }
                }
            }
            Rectangle {
                anchors.fill: name
                anchors.margins: -2
                anchors.leftMargin: -5
                anchors.rightMargin: -5
                radius: 6
                visible: symbol.an
                color: Optik.akzent
            }
            Text {
                id: name
                anchors.top: bildchen.bottom
                anchors.topMargin: 6
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(implicitWidth, parent.width - 10)
                text: symbol.modelData.name
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
                color: symbol.an ? Optik.aufAkzent : "#ffffff"
                style: symbol.an ? Text.Normal : Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.7)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: symbol.an ? 4 : 2
                elide: Text.ElideMiddle
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property point start
                onPressed: m => {
                    start = Qt.point(m.x, m.y);
                    if (m.button === Qt.LeftButton && !symbol.an)
                        wurzel.waehle(symbol.modelData, !!(m.modifiers & Qt.ControlModifier));
                }
                onClicked: m => {
                    if (m.button === Qt.RightButton) {
                        const p = mapToItem(wurzel, m.x, m.y);
                        wurzel.menueSymbol(symbol.modelData, p.x, p.y);
                    } else if (!(m.modifiers & Qt.ControlModifier))
                        wurzel.waehle(symbol.modelData, false);
                }
                onDoubleClicked: m => m.button === Qt.LeftButton && wurzel.oeffne(symbol.modelData)
                onPositionChanged: m => {
                    if (!pressed || symbol.Drag.active || Math.abs(m.x - start.x) + Math.abs(m.y - start.y) < 8)
                        return;
                    symbol.Drag.mimeData = { "text/uri-list": wurzel.auswahl().map(e => "file://" + encodeURI(e.pfad)).join("\r\n") + "\r\n" };
                    symbol.Drag.hotSpot = Qt.point(m.x, m.y);
                    symbol.grabToImage(b => {
                        symbol.Drag.imageSource = b.url;
                        symbol.Drag.active = true;
                    });
                }
            }
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction | Qt.MoveAction
            Drag.proposedAction: Qt.MoveAction
            Drag.onDragFinished: Drag.active = false
            // Auf einen Ordner ablegen: hinein.
            DropArea {
                anchors.fill: parent
                enabled: symbol.modelData.ordner
                keys: ["text/uri-list"]
                onDropped: d => {
                    if (d.source === symbol)
                        return;
                    d.accept(Qt.CopyAction);
                    wurzel.hinein(d.getDataAsString("text/uri-list").split(/\r?\n/).filter(u => u.startsWith("file:")), symbol.modelData.pfad);
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 4
                    radius: 12
                    visible: parent.containsDrag && parent.drag.source !== symbol
                    color: "transparent"
                    border.width: 2
                    border.color: Optik.akzent
                }
            }
        }
    }
    function symbolFuer(e) {
        if (["pdf"].indexOf(e) >= 0)
            return "picture_as_pdf";
        if (["mp3", "flac", "ogg", "opus", "m4a", "wav", "aac"].indexOf(e) >= 0)
            return "music_note";
        if (["mp4", "mkv", "webm", "mov", "avi"].indexOf(e) >= 0)
            return "movie";
        if (["zip", "tar", "gz", "xz", "zst", "7z", "rar", "bz2"].indexOf(e) >= 0)
            return "folder_zip";
        if (["txt", "md", "odt", "doc", "docx", "rtf"].indexOf(e) >= 0)
            return "description";
        if (["ods", "xls", "xlsx", "csv"].indexOf(e) >= 0)
            return "table";
        if (["sh", "py", "js", "qml", "c", "rs", "json", "html", "css"].indexOf(e) >= 0)
            return "code";
        return "draft";
    }

    Text {
        id: meldung
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Flaechen.untenBelegt + 110
        opacity: 0
        visible: opacity > 0
        font.family: Optik.schrift
        font.pixelSize: Optik.gross
        color: "#ffffff"
        style: Text.Raised
        styleColor: Qt.rgba(0, 0, 0, 0.8)
        Behavior on opacity {
            NumberAnimation {
                duration: 200
            }
        }
        Timer {
            id: meldungWeg
            interval: 5000
            onTriggered: meldung.opacity = 0
        }
    }
    // Menü und Eingabe liegen über Widgets und Leiste und bekommen sicher die Tastatur: eigenes Fenster,
    // das nur geladen ist, solange eins davon offen ist. Gleiche Größe wie der Hintergrund, also gleiche Koordinaten.
    property bool ueberOffen: false
    readonly property var menue: ueber.item?.menue ?? null
    readonly property var eingabe: ueber.item?.eingabe ?? null
    LazyLoader {
        id: ueber
        active: wurzel.ueberOffen
        PanelWindow {
            property alias menue: m
            property alias eingabe: e
            screen: wurzel.bildschirm
            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "orchard-schreibtisch"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            color: "transparent"
            D.Menue {
                id: m
                onVisibleChanged: Qt.callLater(wurzel.pruefeZu)
            }
            D.Eingabe {
                id: e
                onVisibleChanged: Qt.callLater(wurzel.pruefeZu)
            }
        }
    }
    // Erst das Fenster laden und warten, bis der Compositor ihm seine Größe gegeben hat; dann Menü oder Eingabe öffnen.
    function ueberAuf(f) {
        ueberOffen = true;
        warten.dann = f;
        warten.versuche = 0;
        warten.start();
    }
    Timer {
        id: warten
        property var dann: null
        property int versuche: 0
        interval: 16
        repeat: true
        onTriggered: {
            if (ueber.item && ueber.item.width > 0 && ueber.item.height > 0) {
                stop();
                dann();
            } else if (++versuche > 60) {
                stop();
                wurzel.ueberOffen = false;
            }
        }
    }
    function pruefeZu() {
        // Wartet schon das Nächste (Menüpunkt öffnet die Eingabe), bleibt das Fenster.
        if (!warten.running && menue && eingabe && !menue.visible && !eingabe.visible)
            ueberOffen = false;
    }
}
