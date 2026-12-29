import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "../rechner" as R
import "../vorschau" as V

// Bildschirmaufnahme: links wählen (Foto oder Video, Bereich, Fenster, Bildschirm oder wie zuletzt, dazu die Optionen),
// rechts der Verlauf nach Tagen. Ein Foto öffnet sich zum Bearbeiten: Pfeile, Linien, Rahmen, Text, Hervorheben, Stift,
// Unkenntlich machen, Zuschneiden. Ein Video lässt sich kürzen oder als GIF sichern.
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
    readonly property string wo: ["bereich", "fenster", "ganz", "letzter"].indexOf(Einstellungen.wert("aufnahme.wo", "bereich")) >= 0 ? Einstellungen.wert("aufnahme.wo", "bereich") : "bereich"
    readonly property int verzoegerung: Einstellungen.wert("aufnahme.verzoegerung", 0)
    readonly property string ton: Einstellungen.wert("aufnahme.ton", "aus")
    readonly property string mikro: Einstellungen.wert("aufnahme.mikro", "")
    property string mikroName: "" // Anzeigename des gewählten Mikrofons (aus orchard-aufnahme geraete)
    readonly property string filter: ["alle", "foto", "video"].indexOf(Einstellungen.wert("aufnahme.filter", "alle")) >= 0 ? Einstellungen.wert("aufnahme.filter", "alle") : "alle"
    readonly property bool bearbeitet: bild.item?.geaendert ?? false
    readonly property var bildItem: bild.item
    signal schliessen

    // --- Hilfen für Texte ------------------------------------------------------------------------------
    function groesse(b) {
        b = Number(b) || 0;
        if (b < 1024 * 1024)
            return Math.max(1, Math.round(b / 1024)) + " kB";
        const m = (b / 1048576).toFixed(b < 100 * 1048576 ? 1 : 0);
        return Sprache.t(m.replace(".", ","), m) + " MB";
    }
    function dauerText(s) {
        s = Math.round(Number(s) || 0);
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0");
    }
    function tagName(d) {
        const heute = new Date();
        heute.setHours(0, 0, 0, 0);
        const t = new Date(d);
        t.setHours(0, 0, 0, 0);
        const um = Math.round((heute - t) / 86400000);
        if (um === 0)
            return Sprache.t("Heute", "Today");
        if (um === 1)
            return Sprache.t("Gestern", "Yesterday");
        return t.toLocaleDateString(Sprache.gebiet, um < 7 ? "dddd" : (Sprache.deutsch ? "dddd, d. MMMM yyyy" : "dddd, d MMMM yyyy"));
    }

    function kopieren() {
        if (bildItem && bildItem.geaendert)
            bildItem.kopieren();
        else if (pfad !== "" && !istVideo)
            kopiereDatei(pfad);
    }
    function kopiereDatei(p) {
        Quickshell.execDetached(["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", p]);
        melde(Sprache.t("In die Zwischenablage kopiert", "Copied to the clipboard"));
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
        else if ((k.modifiers & Qt.ControlModifier) && k.key === Qt.Key_N)
            aufnehmen();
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
        if (verzoegerung > 0)
            befehl.push("--verzoegerung", String(verzoegerung)); // Countdown zeigt orchard-aufnahme selbst
        if (art === "video")
            befehl.push("--ton", ton);
        // Erst das Fenster weg, dann aufnehmen – sonst ist es mit auf dem Bild.
        Quickshell.execDetached(["sh", "-c", "sleep 0.35; exec \"$@\"", "sh"].concat(befehl));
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
            { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), aus: !foto, tun: () => wurzel.kopiereDatei(p) },
            { symbol: "link", text: Sprache.t("Pfad kopieren", "Copy path"), tun: () => Quickshell.execDetached(["wl-copy", "--", p]) },
            null,
            { symbol: foto ? "edit" : "content_cut", text: foto ? Sprache.t("Markieren", "Mark up") : Sprache.t("Kürzen", "Trim"), tun: () => wurzel.oeffne(p) },
            { symbol: foto ? "preview" : "play_arrow", text: foto ? Sprache.t("In Vorschau öffnen", "Open in Preview") : Sprache.t("Abspielen", "Play"), tun: () => Quickshell.execDetached(foto ? ["orchard-app", "vorschau", p] : ["xdg-open", p]) },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", p]) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(p) }
        ], 250);
    }
    function mikroMenue(x, y) {
        geraeteRuf.ort = Qt.point(x, y);
        geraeteRuf.rufe(["orchard-aufnahme", "geraete"], "");
    }

    // Verlauf → Zeilen für die Liste: Tageskopf, dann Reihen mit so vielen Kacheln, wie nebeneinander passen.
    function baueZeilen(liste, filter, spalten) {
        const zeilen = [];
        let tag = "", reihe = [];
        for (const e of liste) {
            if (filter !== "alle" && e.art !== filter)
                continue;
            const t = tagName(e.d * 1000);
            if (t !== tag) {
                if (reihe.length)
                    zeilen.push({ reihe: reihe });
                reihe = [];
                tag = t;
                zeilen.push({ kopf: t });
            }
            reihe.push(e);
            if (reihe.length === spalten) {
                zeilen.push({ reihe: reihe });
                reihe = [];
            }
        }
        if (reihe.length)
            zeilen.push({ reihe: reihe });
        return zeilen;
    }
    readonly property int anzahlFotos: verlauf.filter(e => e.art === "foto").length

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
    Ruf {
        id: geraeteRuf
        property point ort
        onZeile: o => {
            if (!o.mikros)
                return;
            const punkte = [{ symbol: wurzel.mikro === "" ? "check" : "mic", text: Sprache.t("Standard-Mikrofon", "Default microphone"), tun: () => Einstellungen.setze("aufnahme.mikro", "") }];
            for (const m of o.mikros) {
                if (m.name === wurzel.mikro)
                    wurzel.mikroName = m.text;
                punkte.push({ symbol: m.name === wurzel.mikro ? "check" : "mic", text: m.text, tun: () => {
                        wurzel.mikroName = m.text;
                        Einstellungen.setze("aufnahme.mikro", m.name);
                    } });
            }
            if (o.mikros.length === 0)
                punkte.push({ symbol: "mic_off", text: Sprache.t("Kein Mikrofon gefunden", "No microphone found"), aus: true, tun: () => {} });
            menue.zeige(ort.x, ort.y, punkte, 280);
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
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
            width: Math.min(344, parent.width * 0.42)
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            contentHeight: wahl.implicitHeight + 36
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: wahl
                x: 22
                y: 12
                width: links.width - 44
                spacing: 14

                R.Wahl {
                    width: parent.width
                    werte: [["foto", "Foto", "Screenshot", "photo_camera"], ["video", "Video", "Video", "videocam"]]
                    wert: wurzel.art
                    onGewaehlt: id => Einstellungen.setze("aufnahme.art", id)
                }

                // Was: vier Kacheln in zwei Reihen
                Grid {
                    id: orte
                    width: parent.width
                    columns: 2
                    spacing: 8
                    Repeater {
                        model: [["bereich", "crop_free", "Bereich", "Area", "Aufziehen", "Drag out"], ["fenster", "select_window", "Fenster", "Window", "Anklicken", "Click"], ["ganz", "desktop_windows", "Bildschirm", "Screen", "Ganz", "Whole"], ["letzter", "history", "Wie zuletzt", "Same as last", "Gleicher Bereich", "Same area"]]
                        Rectangle {
                            id: ort
                            required property var modelData
                            readonly property bool an: wurzel.wo === modelData[0]
                            width: (orte.width - orte.spacing) / 2
                            height: 62
                            radius: Optik.kartenRundung
                            color: an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.2 : 0.14) : ortMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                            border.width: an || activeFocus ? 2 : 1
                            border.color: an || activeFocus ? Optik.akzent : Optik.kartenLinie
                            activeFocusOnTab: true
                            Accessible.role: Accessible.RadioButton
                            Accessible.name: Sprache.t(modelData[2], modelData[3])
                            Accessible.checked: an
                            Keys.onSpacePressed: Einstellungen.setze("aufnahme.wo", modelData[0])
                            Keys.onReturnPressed: Einstellungen.setze("aufnahme.wo", modelData[0])
                            scale: ortMaus.pressed ? 0.97 : 1
                            Behavior on scale {
                                NumberAnimation {
                                    duration: Bewegung.effekt
                                }
                            }
                            Behavior on color {
                                ColorAnimation {
                                    duration: Bewegung.effekt
                                }
                            }
                            Symbol {
                                id: ortSymbol
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                name: ort.modelData[1]
                                groesse: 22
                                voll: ort.an
                                color: ort.an ? Optik.akzent : Optik.text
                            }
                            Column {
                                anchors.left: ortSymbol.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 1
                                Schrift {
                                    width: parent.width
                                    text: Sprache.t(ort.modelData[2], ort.modelData[3])
                                    font.weight: Font.DemiBold
                                }
                                Schrift {
                                    width: parent.width
                                    stufe: "klein"
                                    text: Sprache.t(ort.modelData[4], ort.modelData[5])
                                }
                            }
                            MouseArea {
                                id: ortMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    Klang.spiele("klick");
                                    Einstellungen.setze("aufnahme.wo", ort.modelData[0]);
                                }
                                onDoubleClicked: wurzel.aufnehmen()
                            }
                        }
                    }
                }

                // Optionen
                Schrift {
                    stufe: "abschnitt"
                    text: Sprache.t("Optionen", "Options")
                }
                Column {
                    width: parent.width
                    spacing: 12
                    Column {
                        width: parent.width
                        spacing: 6
                        Schrift {
                            stufe: "klein"
                            text: Sprache.t("Verzögerung", "Delay")
                        }
                        R.Wahl {
                            width: parent.width
                            werte: [["0", "Sofort", "Now", ""], ["3", "3 s", "3 s", ""], ["5", "5 s", "5 s", ""], ["10", "10 s", "10 s", ""]]
                            wert: String(wurzel.verzoegerung)
                            onGewaehlt: id => Einstellungen.setze("aufnahme.verzoegerung", parseInt(id))
                        }
                    }
                    // Foto: Ziel, Mauszeiger, danach
                    Column {
                        visible: wurzel.art === "foto"
                        width: parent.width
                        spacing: 6
                        Schrift {
                            stufe: "klein"
                            text: Sprache.t("Sichern in", "Save to")
                        }
                        R.Wahl {
                            width: parent.width
                            werte: [["beides", "Beides", "Both", ""], ["ordner", "Ordner", "Folder", ""], ["zwischenablage", "Zwischenablage", "Clipboard", ""]]
                            wert: Einstellungen.wert("aufnahme.ziel", "beides")
                            onGewaehlt: id => Einstellungen.setze("aufnahme.ziel", id)
                        }
                    }
                    Column {
                        width: parent.width
                        spacing: 6
                        Schrift {
                            stufe: "klein"
                            text: Sprache.t("Danach", "Afterwards")
                        }
                        R.Wahl {
                            width: parent.width
                            werte: [["vorschau", "Vorschau", "Thumbnail", ""], ["bearbeiten", "Bearbeiten", "Edit", ""], ["mitteilung", "Mitteilung", "Notify", ""]]
                            wert: Einstellungen.wert("aufnahme.nachher", "vorschau")
                            onGewaehlt: id => Einstellungen.setze("aufnahme.nachher", id)
                        }
                    }
                    Item {
                        visible: wurzel.art === "foto"
                        width: parent.width
                        height: 30
                        Symbol {
                            id: zeigerSymbol
                            anchors.verticalCenter: parent.verticalCenter
                            name: "arrow_selector_tool"
                            groesse: 18
                            color: Optik.leise
                        }
                        Schrift {
                            anchors.left: zeigerSymbol.right
                            anchors.leftMargin: 8
                            anchors.right: zeigerSchalter.left
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t("Mauszeiger mit aufnehmen", "Include the pointer")
                        }
                        Schalter {
                            id: zeigerSchalter
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            name: Sprache.t("Mauszeiger mit aufnehmen", "Include the pointer")
                            an: Einstellungen.wert("aufnahme.zeiger", false)
                            onUmgeschaltet: neu => Einstellungen.setze("aufnahme.zeiger", neu)
                        }
                    }
                    // Video: Ton und Mikrofon
                    Column {
                        visible: wurzel.art === "video"
                        width: parent.width
                        spacing: 6
                        Schrift {
                            stufe: "klein"
                            text: Sprache.t("Ton", "Sound")
                        }
                        R.Wahl {
                            width: parent.width
                            werte: [["aus", "Ohne", "None", "volume_off"], ["system", "Computer", "Computer", "volume_up"], ["mikro", "Mikrofon", "Microphone", "mic"]]
                            wert: wurzel.ton
                            onGewaehlt: id => Einstellungen.setze("aufnahme.ton", id)
                        }
                        Rectangle {
                            visible: wurzel.ton === "mikro"
                            width: parent.width
                            height: 40
                            radius: height / 2
                            color: mikroMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                            border.width: 1
                            border.color: Optik.kartenLinie
                            Accessible.role: Accessible.Button
                            Accessible.name: Sprache.t("Mikrofon wählen", "Choose microphone")
                            Symbol {
                                id: mikroSymbol
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                name: "mic"
                                groesse: 18
                                color: Optik.akzent
                            }
                            Schrift {
                                anchors.left: mikroSymbol.right
                                anchors.leftMargin: 8
                                anchors.right: mikroPfeil.left
                                anchors.rightMargin: 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: wurzel.mikro === "" ? Sprache.t("Standard-Mikrofon", "Default microphone") : (wurzel.mikroName || wurzel.mikro)
                            }
                            Symbol {
                                id: mikroPfeil
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                name: "unfold_more"
                                groesse: 18
                                color: Optik.leise
                            }
                            MouseArea {
                                id: mikroMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    const p = mapToItem(wurzel, 0, height + 4);
                                    wurzel.mikroMenue(p.x, p.y);
                                }
                            }
                        }
                    }
                }

                Item {
                    width: 1
                    height: 2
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
                    elide: Text.ElideNone
                    stufe: "klein"
                    text: wurzel.art === "video" ? Sprache.t("Oben erscheint eine kleine Leiste mit der Zeit: dort stoppen oder verwerfen. Super+Umschalt+Druck öffnet dieses Fenster.", "A small bar with the time appears at the top: stop or discard there. Super+Shift+Print opens this window.") : Sprache.t("Druck: Bereich · Umschalt+Druck: ganzer Bildschirm · Strg+N: neue Aufnahme", "Print: area · Shift+Print: entire screen · Ctrl+N: new capture")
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
            id: rechts
            anchors.left: links.right
            anchors.leftMargin: 1
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            Schrift {
                id: verlaufTitel
                x: 22
                y: 12
                height: 38
                stufe: "ueberschrift"
                text: Sprache.t("Zuletzt aufgenommen", "Recent captures")
            }
            Schrift {
                anchors.left: verlaufTitel.right
                anchors.leftMargin: 10
                anchors.verticalCenter: verlaufTitel.verticalCenter
                visible: wurzel.verlauf.length > 0
                stufe: "klein"
                text: Sprache.t("%1 Fotos · %2 Videos", "%1 screenshots · %2 videos").arg(wurzel.anzahlFotos).arg(wurzel.verlauf.length - wurzel.anzahlFotos)
            }
            R.Wahl {
                id: filterWahl
                visible: wurzel.verlauf.length > 0 && rechts.width > 520
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: verlaufTitel.verticalCenter
                height: 34
                knapp: rechts.width < 640
                werte: [["alle", "Alle", "All", "apps"], ["foto", "Fotos", "Screenshots", "image"], ["video", "Videos", "Videos", "movie"]]
                wert: wurzel.filter
                onGewaehlt: id => Einstellungen.setze("aufnahme.filter", id)
            }
            ListView {
                id: liste
                anchors.fill: parent
                anchors.topMargin: 56
                anchors.leftMargin: 14
                anchors.rightMargin: 8
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                reuseItems: true
                readonly property int spalten: Math.max(1, Math.floor(width / 200))
                readonly property real kachelB: Math.floor(width / spalten)
                model: wurzel.baueZeilen(wurzel.verlauf, wurzel.filter, spalten)
                delegate: Item {
                    id: zeile
                    required property var modelData
                    width: liste.width
                    height: modelData.kopf !== undefined ? 34 : Math.round(liste.kachelB * 0.62) + 36
                    Schrift {
                        visible: zeile.modelData.kopf !== undefined
                        x: 8
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        stufe: "abschnitt"
                        text: zeile.modelData.kopf ?? ""
                    }
                    Row {
                        visible: zeile.modelData.reihe !== undefined
                        Repeater {
                            model: zeile.modelData.reihe ?? []
                            Item {
                                id: kachel
                                required property var modelData
                                readonly property bool video: modelData.art === "video"
                                width: liste.kachelB
                                height: zeile.height
                                Rectangle {
                                    id: rahmen
                                    x: 6
                                    y: 2
                                    width: parent.width - 12
                                    height: parent.height - 34
                                    radius: 10
                                    clip: true
                                    color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.05)
                                    border.width: schwebe.hovered || kachel.activeFocus ? 2 : 1
                                    border.color: schwebe.hovered || kachel.activeFocus ? Optik.akzent : Optik.kartenLinie
                                    Image {
                                        anchors.fill: parent
                                        anchors.margins: 1
                                        source: kachel.video ? (kachel.modelData.v ? "file://" + kachel.modelData.v : "") : "file://" + kachel.modelData.p
                                        sourceSize.width: 400
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: false
                                    }
                                    Symbol {
                                        visible: kachel.video && !kachel.modelData.v
                                        anchors.centerIn: parent
                                        name: "movie"
                                        groesse: 34
                                        color: Optik.leise
                                    }
                                    Rectangle {
                                        visible: kachel.video
                                        anchors.left: parent.left
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 6
                                        width: dauer.implicitWidth + 30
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
                                            id: dauer
                                            x: 22
                                            anchors.verticalCenter: parent.verticalCenter
                                            color: "#ffffff"
                                            groesse: Optik.klein
                                            font.features: { "tnum": 1 }
                                            text: wurzel.dauerText(kachel.modelData.dauer)
                                        }
                                    }
                                    MouseArea {
                                        id: kachelMaus
                                        anchors.fill: parent
                                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                                        cursorShape: Qt.PointingHandCursor
                                        drag.target: ziehBild
                                        onClicked: m => {
                                            if (m.button === Qt.RightButton) {
                                                const p = mapToItem(wurzel, m.x, m.y);
                                                wurzel.teilenMenue(kachel.modelData.p, p.x, p.y);
                                            } else
                                                wurzel.oeffne(kachel.modelData.p);
                                        }
                                    }
                                    // Schnellknöpfe nur unter der Maus (nicht je Kachel ständig vorhanden)
                                    Loader {
                                        active: schwebe.hovered
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 6
                                        sourceComponent: Row {
                                            spacing: 4
                                            Repeater {
                                                model: kachel.video ? [["delete", Sprache.t("In den Papierkorb", "Move to trash")]] : [["content_copy", Sprache.t("Kopieren", "Copy")], ["delete", Sprache.t("In den Papierkorb", "Move to trash")]]
                                                Rectangle {
                                                    required property var modelData
                                                    width: 28
                                                    height: 28
                                                    radius: 14
                                                    color: schnellMaus.containsMouse ? Qt.rgba(0, 0, 0, 0.8) : Qt.rgba(0, 0, 0, 0.58)
                                                    Accessible.role: Accessible.Button
                                                    Accessible.name: modelData[1]
                                                    Symbol {
                                                        anchors.centerIn: parent
                                                        name: parent.modelData[0]
                                                        groesse: 16
                                                        color: "#ffffff"
                                                    }
                                                    MouseArea {
                                                        id: schnellMaus
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: parent.modelData[0] === "delete" ? wurzel.wegwerfen(kachel.modelData.p) : wurzel.kopiereDatei(kachel.modelData.p)
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                                HoverHandler {
                                    id: schwebe
                                    cursorShape: Qt.PointingHandCursor
                                }
                                // Ziehen in andere Programme (Mail, Dateien, Browser): ein unsichtbarer Träger mit der Datei
                                Item {
                                    id: ziehBild
                                    Drag.active: kachelMaus.drag.active
                                    Drag.dragType: Drag.Automatic
                                    Drag.supportedActions: Qt.CopyAction
                                    Drag.mimeData: ({ "text/uri-list": "file://" + kachel.modelData.p })
                                }
                                Schrift {
                                    x: 10
                                    anchors.top: rahmen.bottom
                                    anchors.topMargin: 7
                                    width: parent.width - 20
                                    stufe: "klein"
                                    font.features: { "tnum": 1 }
                                    text: {
                                        const d = new Date(kachel.modelData.d * 1000);
                                        const teile = [d.toLocaleTimeString(Sprache.gebiet, "HH:mm")];
                                        if (kachel.video && kachel.modelData.b)
                                            teile.push(kachel.modelData.b + " × " + kachel.modelData.h);
                                        if (kachel.modelData.g)
                                            teile.push(wurzel.groesse(kachel.modelData.g));
                                        return teile.join("  ·  ");
                                    }
                                }
                            }
                        }
                    }
                }
            }
            Leer {
                anchors.centerIn: parent
                visible: liste.count === 0 && !wurzel.laedt
                symbol: wurzel.filter === "video" ? "videocam" : "screenshot_monitor"
                titel: wurzel.verlauf.length > 0 ? (wurzel.filter === "video" ? Sprache.t("Noch keine Videos", "No videos yet") : Sprache.t("Noch keine Fotos", "No screenshots yet")) : Sprache.t("Noch nichts aufgenommen", "Nothing captured yet")
                text: Sprache.t("Fotos und Videos vom Bildschirm erscheinen hier, nach Tagen geordnet.", "Screenshots and screen recordings appear here, sorted by day.")
                knopf: wurzel.art === "video" ? Sprache.t("Aufnahme starten", "Start recording") : Sprache.t("Foto aufnehmen", "Take screenshot")
                knopfSymbol: wurzel.art === "video" ? "radio_button_checked" : "photo_camera"
                onGedrueckt: wurzel.aufnehmen()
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
        werkzeuge: ["auswahl", "pfeil", "linie", "rechteck", "ellipse", "text", "markieren", "stift", "unkenntlich", "zuschneiden"]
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
        property int b: 0
        property int h: 0
        property real g: 0
        property real von: 0
        property real bis: 1
        readonly property real laenge: (bis - von) * dauer
        function lade() {
            dauer = 0;
            poster = "";
            b = 0;
            h = 0;
            g = 0;
            von = 0;
            bis = 1;
            infoRuf.rufe(["orchard-aufnahme", "verlauf"], "");
        }
        onVisibleChanged: if (visible)
            lade()
        Connections {
            target: wurzel
            function onPfadChanged() {
                if (wurzel.istVideo && video.visible)
                    video.lade();
            }
        }
        Ruf {
            id: infoRuf
            onZeile: o => {
                for (const e of (o.teil ?? []))
                    if (e.p === wurzel.pfad) {
                        video.dauer = e.dauer || 0;
                        video.poster = e.v || "";
                        video.b = e.b || 0;
                        video.h = e.h || 0;
                        video.g = e.g || 0;
                    }
            }
        }
        function zeit(s) {
            s = Math.max(0, s);
            return Math.floor(s / 60) + ":" + (s % 60).toFixed(1).padStart(4, "0");
        }
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 10
            width: Math.min(parent.width - 60, 760, (parent.height - 200) * 16 / 9)
            spacing: 14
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
                    Accessible.role: Accessible.Button
                    Accessible.name: Sprache.t("Abspielen", "Play")
                    onClicked: Quickshell.execDetached(["xdg-open", wurzel.pfad])
                }
                // Angaben unten links auf dem Bild
                Rectangle {
                    visible: video.dauer > 0
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 10
                    width: angaben.implicitWidth + 20
                    height: 26
                    radius: 13
                    color: Qt.rgba(0, 0, 0, 0.62)
                    Schrift {
                        id: angaben
                        anchors.centerIn: parent
                        color: "#ffffff"
                        groesse: Optik.klein
                        font.features: { "tnum": 1 }
                        text: [wurzel.dauerText(video.dauer)].concat(video.b ? [video.b + " × " + video.h] : []).concat(video.g ? [wurzel.groesse(video.g)] : []).join("  ·  ")
                    }
                }
            }

            // Bereich wählen: ein Streifen mit zwei Griffen, außerhalb abgedunkelt
            Item {
                id: schnitt
                visible: video.dauer > 1
                width: parent.width
                height: 52
                Accessible.role: Accessible.Slider
                Accessible.name: Sprache.t("Ausschnitt des Videos", "Part of the video")
                Rectangle {
                    id: spur
                    anchors.fill: parent
                    radius: 10
                    clip: true
                    color: Optik.erhoben
                    border.width: 1
                    border.color: Optik.kartenLinie
                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        source: video.poster ? "file://" + video.poster : ""
                        sourceSize.height: 52
                        fillMode: Image.TileHorizontally
                        opacity: 0.9
                    }
                    Rectangle {
                        width: video.von * spur.width
                        height: parent.height
                        color: Qt.rgba(0, 0, 0, 0.6)
                    }
                    Rectangle {
                        x: video.bis * spur.width
                        width: spur.width - x
                        height: parent.height
                        color: Qt.rgba(0, 0, 0, 0.6)
                    }
                }
                Rectangle {
                    x: video.von * spur.width
                    width: (video.bis - video.von) * spur.width
                    height: parent.height
                    radius: 10
                    color: "transparent"
                    border.width: 3
                    border.color: Optik.akzent
                }
                Repeater {
                    model: ["von", "bis"]
                    Rectangle {
                        id: griff
                        required property string modelData
                        readonly property bool anfang: modelData === "von"
                        x: (anfang ? video.von : video.bis) * spur.width - (anfang ? 0 : width)
                        width: 16
                        height: parent.height
                        radius: 8
                        color: griffMaus.pressed ? Qt.darker(Optik.akzent, 1.1) : Optik.akzent
                        Rectangle {
                            anchors.centerIn: parent
                            width: 3
                            height: 18
                            radius: 1.5
                            color: Optik.aufAkzent
                            opacity: 0.85
                        }
                        MouseArea {
                            id: griffMaus
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.SizeHorCursor
                            preventStealing: true
                            onPositionChanged: m => {
                                const w = Math.max(0, Math.min(1, mapToItem(spur, m.x, 0).x / spur.width));
                                if (griff.anfang)
                                    video.von = Math.min(w, video.bis - 0.02);
                                else
                                    video.bis = Math.max(w, video.von + 0.02);
                            }
                        }
                    }
                }
            }
            Item {
                visible: video.dauer > 1
                width: parent.width
                height: 18
                Schrift {
                    stufe: "klein"
                    font.features: { "tnum": 1 }
                    text: Sprache.t("Anfang %1", "Start %1").arg(video.zeit(video.von * video.dauer))
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    font.features: { "tnum": 1 }
                    groesse: Optik.klein
                    text: Sprache.t("Länge %1", "Length %1").arg(video.zeit(video.laenge))
                }
                Schrift {
                    anchors.right: parent.right
                    stufe: "klein"
                    font.features: { "tnum": 1 }
                    text: Sprache.t("Ende %1", "End %1").arg(video.zeit(video.bis * video.dauer))
                }
            }
            Flow {
                visible: video.dauer > 1
                width: parent.width
                layoutDirection: Qt.RightToLeft
                spacing: 8
                Knopf {
                    symbol: "content_cut"
                    text: Sprache.t("Als neues Video kürzen", "Trim as new video")
                    aktiv: video.von > 0.001 || video.bis < 0.999
                    enabled: aktiv && !kuerzRuf.laeuft
                    onGedrueckt: {
                        kuerzRuf.rufe(["orchard-aufnahme", "kuerzen", "-"], JSON.stringify({ pfad: wurzel.pfad, von: video.von * video.dauer, bis: video.bis * video.dauer }));
                        wurzel.melde(Sprache.t("Wird gekürzt …", "Trimming …"));
                    }
                }
                Knopf {
                    symbol: "gif_box"
                    text: Sprache.t("Als GIF sichern", "Save as GIF")
                    enabled: video.laenge <= 60 && !gifRuf.laeuft
                    opacity: enabled ? 1 : 0.5
                    onGedrueckt: {
                        gifRuf.rufe(["orchard-aufnahme", "gif", "-"], JSON.stringify({ pfad: wurzel.pfad, von: video.von * video.dauer, bis: video.bis * video.dauer }));
                        wurzel.melde(Sprache.t("GIF wird erstellt …", "Creating GIF …"));
                    }
                }
                Knopf {
                    symbol: "restart_alt"
                    text: Sprache.t("Zurücksetzen", "Reset")
                    flach: true
                    visible: video.von > 0.001 || video.bis < 0.999
                    onGedrueckt: {
                        video.von = 0;
                        video.bis = 1;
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
                } else if (o.fehler)
                    wurzel.melde(Sprache.t(o.fehler, o.error));
            }
        }
        Ruf {
            id: gifRuf
            onZeile: o => {
                if (o.pfad)
                    wurzel.melde(Sprache.t("GIF gesichert: %1", "GIF saved: %1").arg(o.pfad.replace(/^.*\//, "")));
                else if (o.fehler)
                    wurzel.melde(Sprache.t(o.fehler, o.error));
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
