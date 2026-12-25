import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "../rechner" as R
import "../vorschau" as V

// Bildschirmaufnahme: links wählen (Foto oder Video, Bereich, Fenster oder Bildschirm), rechts der Verlauf.
// Ein Foto öffnet sich danach zum Bearbeiten: Pfeile, Rahmen, Text, Stift, Unkenntlich machen, Zuschneiden.
// Aufgenommen wird von orchard-aufnahme, das Fenster schließt sich dafür.
FocusScope {
    id: wurzel

    property string pfad: "" // offenes Foto oder Video, leer = Übersicht
    readonly property bool istVideo: /\.(mp4|mkv|webm)$/i.test(pfad)
    readonly property string name: pfad.replace(/^.*\//, "")
    property var verlauf: []
    property var _neu: []
    property bool laedt: false
    property string meldung: ""
    readonly property string art: Einstellungen.wert("aufnahme.art", "foto") === "video" ? "video" : "foto"
    readonly property string wo: ["bereich", "fenster", "ganz"].indexOf(Einstellungen.wert("aufnahme.wo", "bereich")) >= 0 ? Einstellungen.wert("aufnahme.wo", "bereich") : "bereich"
    readonly property int verzoegerung: Einstellungen.wert("aufnahme.verzoegerung", 0)
    readonly property string ton: Einstellungen.wert("aufnahme.ton", "aus")
    readonly property bool bearbeitet: bild.item?.geaendert ?? false
    readonly property var bildItem: bild.item
    signal schliessen

    function kopieren() {
        if (bildItem && bildItem.geaendert)
            bildItem.kopieren();
        else if (pfad !== "" && !istVideo) {
            Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", pfad]);
            melde(Sprache.t("In die Zwischenablage kopiert", "Copied to the clipboard"));
        }
    }
    // Bildschirmfotos sind eigene Aufnahmen: Sichern schreibt die Änderungen in dieselbe Datei.
    function sichern() {
        bildItem?.sichern(true, "");
    }
    Keys.onPressed: k => {
        if ((k.modifiers & Qt.ControlModifier) && k.key === Qt.Key_S)
            sichern();
        else if ((k.modifiers & Qt.ControlModifier) && k.key === Qt.Key_R)
            ladeVerlauf();
        else if (k.key === Qt.Key_Escape && pfad !== "" && !(bildItem?.geaendert ?? false))
            oeffne("");
        else
            return;
        k.accepted = true;
    }

    function oeffne(p) {
        p = String(p || "").replace(/^file:\/\//, "");
        pfad = p;
        if (p === "")
            ladeVerlauf();
    }
    function ladeVerlauf() {
        _neu = [];
        laedt = true;
        verlaufRuf.rufe(["orchard-aufnahme", "verlauf"], "");
    }
    function aufnehmen() {
        const befehl = ["orchard-aufnahme", art, wo];
        if (art === "foto" && verzoegerung > 0)
            befehl.push("--verzoegerung", String(verzoegerung));
        if (art === "video")
            befehl.push("--ton", ton);
        // Erst das Fenster weg, dann aufnehmen – sonst ist es mit auf dem Bild.
        const warte = art === "video" && verzoegerung > 0 ? verzoegerung : 0.35;
        Quickshell.execDetached(["sh", "-c", "sleep \"$1\"; shift; exec \"$@\"", "sh", String(warte)].concat(befehl));
        schliessen();
    }
    function melde(t) {
        meldung = t;
        meldungWeg.restart();
    }
    function wegwerfen(p) {
        papierRuf.rufe(["orchard-fotos", "papierkorb", "-"], JSON.stringify({ pfad: p }));
        verlauf = verlauf.filter(e => e.p !== p);
        if (p === pfad)
            pfad = "";
    }
    function teilenMenue(p, x, y) {
        const foto = !/\.(mp4|mkv|webm)$/i.test(p);
        menue.zeige(x, y, [
            { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), aus: !foto, tun: () => {
                    Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", p]);
                    melde(Sprache.t("In die Zwischenablage kopiert", "Copied to the clipboard"));
                } },
            { symbol: "link", text: Sprache.t("Pfad kopieren", "Copy path"), tun: () => Quickshell.execDetached(["wl-copy", "--", p]) },
            null,
            { symbol: foto ? "preview" : "play_arrow", text: foto ? Sprache.t("In Vorschau öffnen", "Open in Preview") : Sprache.t("Abspielen", "Play"), tun: () => Quickshell.execDetached(foto ? ["orchard-app", "vorschau", p] : ["xdg-open", p]) },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", p]) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(p) }
        ], 250);
    }

    Component.onCompleted: if (pfad === "")
        ladeVerlauf()

    Ruf {
        id: verlaufRuf
        onZeile: o => {
            if (o.teil) {
                wurzel._neu = wurzel._neu.concat(o.teil);
                if (wurzel.verlauf.length === 0 || wurzel._neu.length <= 40)
                    wurzel.verlauf = wurzel._neu;
            } else if (o.fertig) {
                wurzel.verlauf = wurzel._neu;
                wurzel.laedt = false;
            }
        }
        onFertig: (code, m) => {
            wurzel.laedt = false;
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: papierRuf
        onFertig: (code, m) => wurzel.melde(code === 0 ? Sprache.t("In den Papierkorb gelegt", "Moved to trash") : m)
    }
    Timer {
        id: meldungWeg
        interval: 3200
        onTriggered: wurzel.meldung = ""
    }

    // --- Übersicht ------------------------------------------------------------------------------------
    Item {
        anchors.fill: parent
        visible: wurzel.pfad === ""

        Flickable {
            id: links
            width: Math.min(340, parent.width * 0.42)
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            contentHeight: wahl.implicitHeight + 40
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: wahl
                x: 22
                y: 14
                width: links.width - 44
                spacing: 16

                R.Wahl {
                    width: parent.width
                    werte: [["foto", "Foto", "Photo", "photo_camera"], ["video", "Video", "Video", "videocam"]]
                    wert: wurzel.art
                    onGewaehlt: id => Einstellungen.setze("aufnahme.art", id)
                }
                Column {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: [["bereich", "crop_free", "Bereich", "Area", "Mit der Maus einen Ausschnitt aufziehen", "Drag out a section with the mouse"], ["fenster", "select_window", "Fenster", "Window", "Ein Fenster anklicken", "Click on a window"], ["ganz", "desktop_windows", "Ganzer Bildschirm", "Entire screen", "Der Bildschirm, auf dem die Maus ist", "The screen the mouse is on"]]
                        WahlKarte {
                            required property var modelData
                            width: parent.width
                            symbol: modelData[1]
                            titel: Sprache.t(modelData[2], modelData[3])
                            text: Sprache.t(modelData[4], modelData[5])
                            gewaehlt: wurzel.wo === modelData[0]
                            onGedrueckt: Einstellungen.setze("aufnahme.wo", modelData[0])
                        }
                    }
                }
                Column {
                    width: parent.width
                    spacing: 6
                    Schrift {
                        text: Sprache.t("Verzögerung", "Delay")
                        leise: true
                    }
                    R.Wahl {
                        width: parent.width
                        werte: [["0", "Sofort", "Now", ""], ["3", "3 s", "3 s", ""], ["5", "5 s", "5 s", ""], ["10", "10 s", "10 s", ""]]
                        wert: String(wurzel.verzoegerung)
                        onGewaehlt: id => Einstellungen.setze("aufnahme.verzoegerung", parseInt(id))
                    }
                }
                Column {
                    visible: wurzel.art === "video"
                    width: parent.width
                    spacing: 6
                    Schrift {
                        text: Sprache.t("Ton", "Sound")
                        leise: true
                    }
                    R.Wahl {
                        width: parent.width
                        werte: [["aus", "Ohne", "None", "volume_off"], ["system", "Computer", "Computer", "volume_up"], ["mikro", "Mikrofon", "Microphone", "mic"]]
                        wert: wurzel.ton
                        onGewaehlt: id => Einstellungen.setze("aufnahme.ton", id)
                    }
                }
                Knopf {
                    width: parent.width
                    height: 46
                    aktiv: true
                    symbol: wurzel.art === "video" ? "radio_button_checked" : "photo_camera"
                    text: wurzel.art === "video" ? Sprache.t("Aufnahme starten", "Start recording") : Sprache.t("Foto aufnehmen", "Take screenshot")
                    onGedrueckt: wurzel.aufnehmen()
                }
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                    text: wurzel.art === "video" ? Sprache.t("Oben erscheint eine kleine Leiste mit der Zeit. Dort oder mit Super+Umschalt+Druck stoppen.", "A small bar with the time appears at the top. Stop it there or with Super+Shift+Print.") : Sprache.t("Druck: Bereich · Umschalt+Druck: ganzer Bildschirm. Das Foto landet auch in der Zwischenablage.", "Print: area · Shift+Print: entire screen. The screenshot also goes to the clipboard.")
                }
            }
        }
        Rectangle {
            x: links.width
            width: 1
            height: parent.height
            color: Optik.linie
        }

        // Verlauf
        Item {
            anchors.left: links.right
            anchors.leftMargin: 1
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            Schrift {
                id: verlaufTitel
                x: 22
                y: 16
                text: Sprache.t("Zuletzt aufgenommen", "Recent captures")
                groesse: Optik.gross
                font.weight: Font.DemiBold
            }
            GridView {
                id: raster
                anchors.fill: parent
                anchors.topMargin: 50
                anchors.leftMargin: 14
                anchors.rightMargin: 6
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                readonly property int spalten: Math.max(1, Math.floor(width / 210))
                cellWidth: Math.floor(width / spalten)
                cellHeight: Math.round(cellWidth * 0.62) + 40
                model: wurzel.verlauf
                delegate: Item {
                    id: kachel
                    required property var modelData
                    width: raster.cellWidth
                    height: raster.cellHeight
                    Rectangle {
                        id: rahmen
                        x: 8
                        y: 4
                        width: parent.width - 16
                        height: parent.height - 40
                        radius: 10
                        clip: true
                        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.05)
                        border.width: kachelMaus.containsMouse ? 2 : 0
                        border.color: Optik.akzent
                        Image {
                            anchors.fill: parent
                            anchors.margins: 1
                            source: kachel.modelData.art === "video" ? (kachel.modelData.v ? "file://" + kachel.modelData.v : "") : "file://" + kachel.modelData.p
                            sourceSize.width: 400
                            fillMode: Image.PreserveAspectCrop
                            asynchronous: true
                            cache: false
                        }
                        Symbol {
                            visible: kachel.modelData.art === "video" && !kachel.modelData.v
                            anchors.centerIn: parent
                            name: "movie"
                            groesse: 34
                            color: Optik.leise
                        }
                        Rectangle {
                            visible: kachel.modelData.art === "video"
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            anchors.margins: 6
                            width: dauerText.implicitWidth + 30
                            height: 22
                            radius: 11
                            color: Qt.rgba(0, 0, 0, 0.62)
                            Symbol {
                                x: 6
                                anchors.verticalCenter: parent.verticalCenter
                                name: "play_arrow"
                                voll: true
                                groesse: 14
                                color: "#ffffff"
                            }
                            Schrift {
                                id: dauerText
                                x: 22
                                anchors.verticalCenter: parent.verticalCenter
                                color: "#ffffff"
                                groesse: Optik.klein
                                text: {
                                    const s = Math.round(kachel.modelData.dauer || 0);
                                    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
                                }
                            }
                        }
                    }
                    Schrift {
                        x: 10
                        anchors.top: rahmen.bottom
                        anchors.topMargin: 6
                        width: parent.width - 20
                        elide: Text.ElideRight
                        groesse: Optik.klein
                        leise: true
                        text: {
                            const d = new Date(kachel.modelData.d * 1000);
                            return d.toLocaleDateString(Sprache.gebiet, Locale.ShortFormat) + " · " + d.toLocaleTimeString(Sprache.gebiet, "HH:mm");
                        }
                    }
                    MouseArea {
                        id: kachelMaus
                        anchors.fill: rahmen
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onClicked: m => {
                            if (m.button === Qt.RightButton) {
                                const p = mapToItem(wurzel, m.x, m.y);
                                wurzel.teilenMenue(kachel.modelData.p, p.x, p.y);
                            } else
                                wurzel.oeffne(kachel.modelData.p);
                        }
                    }
                    Drag.active: kachelMaus.drag.active
                    Drag.dragType: Drag.Automatic
                    Drag.supportedActions: Qt.CopyAction
                    Drag.mimeData: ({ "text/uri-list": "file://" + kachel.modelData.p })
                }
            }
            Leer {
                anchors.centerIn: parent
                visible: wurzel.verlauf.length === 0 && !wurzel.laedt
                symbol: "screenshot_monitor"
                titel: Sprache.t("Noch nichts aufgenommen", "Nothing captured yet")
                text: Sprache.t("Fotos und Videos vom Bildschirm erscheinen hier.", "Screenshots and screen recordings appear here.")
            }
        }
    }

    // --- Foto bearbeiten ------------------------------------------------------------------------------
    Loader {
        id: bild
        anchors.fill: parent
        anchors.topMargin: 60
        active: wurzel.pfad !== "" && !wurzel.istVideo
        focus: active
        sourceComponent: V.Bildbearbeitung {
            pfad: wurzel.pfad
            focus: true
            onGespeichert: p => {
                wurzel.melde(Sprache.t("Gesichert", "Saved"));
                if (p !== wurzel.pfad)
                    wurzel.pfad = p;
            }
            onMeldung: t => wurzel.melde(t)
        }
    }
    V.Markierleiste {
        visible: bild.active && bild.item
        anchors.horizontalCenter: parent.horizontalCenter
        y: 10
        z: 20
        werkzeuge: ["auswahl", "pfeil", "rechteck", "ellipse", "text", "stift", "unkenntlich", "zuschneiden"]
        werkzeug: bild.item?.werkzeug ?? "auswahl"
        farbe: bild.item?.farbe ?? "#e5484d"
        breite: bild.item?.breite ?? 2.5
        rueckgaengig: bild.item?.kannZurueck ?? false
        loeschbar: (bild.item?.gewaehlt ?? -1) >= 0
        onGewaehlt: w => bild.item.waehleWerkzeug(w)
        onFarbeGewaehlt: f => {
            const b = bild.item;
            b.farbe = f;
            const a = b.anmerkungen[b.gewaehlt];
            if (a) {
                const n = JSON.parse(JSON.stringify(a));
                n.farbe = String(f);
                b.aendere(b.gewaehlt, n);
            }
        }
        onBreiteGewaehlt: w => bild.item.breite = w
        onZurueck: bild.item.zurueck()
        onLoeschen: bild.item.entferne(bild.item.gewaehlt)
    }

    // --- Video ----------------------------------------------------------------------------------------
    Item {
        id: video
        anchors.fill: parent
        visible: wurzel.istVideo
        property real dauer: 0
        property string poster: ""
        property real von: 0
        property real bis: 1
        onVisibleChanged: if (visible) {
            dauer = 0;
            poster = "";
            von = 0;
            bis = 1;
            infoRuf.rufe(["orchard-aufnahme", "verlauf"], "");
        }
        Ruf {
            id: infoRuf
            onZeile: o => {
                for (const e of (o.teil ?? []))
                    if (e.p === wurzel.pfad) {
                        video.dauer = e.dauer || 0;
                        video.poster = e.v || "";
                    }
            }
        }
        function zeit(s) {
            s = Math.max(0, s);
            return Math.floor(s / 60) + ":" + (s % 60).toFixed(1).padStart(4, "0");
        }
        Column {
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 760)
            spacing: 18
            Rectangle {
                width: parent.width
                height: width * 9 / 16
                radius: 14
                clip: true
                color: "#000000"
                Image {
                    anchors.fill: parent
                    source: video.poster ? "file://" + video.poster : ""
                    fillMode: Image.PreserveAspectFit
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 72
                    height: 72
                    radius: 36
                    color: spielMaus.containsMouse ? Qt.rgba(0, 0, 0, 0.75) : Qt.rgba(0, 0, 0, 0.55)
                    Symbol {
                        anchors.centerIn: parent
                        name: "play_arrow"
                        voll: true
                        groesse: 40
                        color: "#ffffff"
                    }
                }
                MouseArea {
                    id: spielMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Quickshell.execDetached(["xdg-open", wurzel.pfad])
                }
            }
            Column {
                visible: video.dauer > 1
                width: parent.width
                spacing: 8
                Schrift {
                    text: Sprache.t("Kürzen: Anfang %1 · Ende %2", "Trim: start %1 · end %2").arg(video.zeit(video.von * video.dauer)).arg(video.zeit(video.bis * video.dauer))
                    leise: true
                }
                Regler {
                    width: parent.width
                    symbol: "first_page"
                    name: Sprache.t("Anfang", "Start")
                    wert: video.von
                    onBewegt: w => video.von = Math.min(w, video.bis - 0.02)
                }
                Regler {
                    width: parent.width
                    symbol: "last_page"
                    name: Sprache.t("Ende", "End")
                    wert: video.bis
                    onBewegt: w => video.bis = Math.max(w, video.von + 0.02)
                }
                Knopf {
                    anchors.right: parent.right
                    symbol: "content_cut"
                    text: Sprache.t("Als neues Video kürzen", "Trim as new video")
                    aktiv: video.von > 0.001 || video.bis < 0.999
                    enabled: aktiv
                    onGedrueckt: {
                        kuerzRuf.rufe(["orchard-aufnahme", "kuerzen", "-"], JSON.stringify({ pfad: wurzel.pfad, von: video.von * video.dauer, bis: video.bis * video.dauer }));
                        wurzel.melde(Sprache.t("Wird gekürzt …", "Trimming …"));
                    }
                }
            }
        }
        Ruf {
            id: kuerzRuf
            onZeile: o => {
                if (o.pfad) {
                    wurzel.melde(Sprache.t("Gekürzt: %1", "Trimmed: %1").arg(o.pfad.replace(/^.*\//, "")));
                    wurzel.pfad = o.pfad;
                }
            }
            onFertig: (code, m) => {
                if (code !== 0)
                    wurzel.melde(m);
            }
        }
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        z: 30
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        width: meldungText.implicitWidth + 36
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            text: wurzel.meldung
        }
    }
    D.Menue {
        id: menue
    }
}
