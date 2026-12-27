import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Filter.js" as Filter

// Kamera: Vorschau der Webcam, Fotos (mit Selbstauslöser und Filtern) und Videos mit Ton.
// Fotos landen in Bilder/Kamera (Fotos-App), Videos in Videos/Kamera (Video-App).
// Filter und Spiegeln wirken auf die Vorschau und auf Fotos; Videos werden unverändert aufgenommen.
// Ohne Kamera (etwa in der Test-VM) zeigt „Mit Testbild ausprobieren“ ein Testvideo als Quelle.
Item {
    id: wurzel

    property real linksFrei: 0
    property string modus: "foto" // foto | video
    property bool testbild: Quickshell.env("ORCHARD_KAMERA_TESTBILD") === "1"
    property string testDatei: ""
    property string filter: Einstellungen.wert("kamera.filter", "keiner")
    property bool filterOffen: false
    property int zaehler: 0 // Selbstauslöser läuft
    property string letzte: ""
    property string letzteBild: "" // Vorschaubild der letzten Aufnahme
    property string meldung: ""
    property string fotoOrdner: ""
    property string videoOrdner: ""
    readonly property bool spiegeln: Einstellungen.wert("kamera.spiegeln", true) === true
    readonly property int ausloeser: Number(Einstellungen.wert("kamera.selbstausloeser", 0))
    readonly property var geraet: {
        const l = geraete.videoInputs;
        const w = Einstellungen.wert("kamera.geraet", "");
        return l.find(g => String(g.id) === w) ?? (l.length > 0 ? geraete.defaultVideoInput : null);
    }
    readonly property bool vorhanden: geraete.videoInputs.length > 0
    readonly property bool bereit: (vorhanden && !testbild) || (testbild && testDatei !== "")
    readonly property bool nimmtAuf: rekorder.recorderState === MediaRecorder.RecordingState
    // Größe des Bildes: aus dem gewählten Kameraformat, sonst 16:9
    readonly property size format: testbild ? Qt.size(1280, 720) : (kamera.cameraFormat.resolution.width > 0 ? kamera.cameraFormat.resolution : Qt.size(1280, 720))

    function pfadUrl(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    function melde(t) {
        meldung = t;
        meldungWeg.restart();
    }
    function zeitName() {
        return Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss");
    }
    // Bestes Format bis zur eingestellten Höhe: erst die Höhe, dann mindestens 24 Bilder/s, dann mehr Bilder/s.
    function bestesFormat(g) {
        if (!g)
            return null;
        const grenze = ({ sparsam: 480, mittel: 720, hoch: 1080 })[Einstellungen.wert("kamera.aufloesung", "mittel")] ?? 720;
        let best = null;
        for (const f of g.videoFormats) {
            const h = f.resolution.height;
            if (h > grenze)
                continue;
            if (!best)
                best = f;
            else {
                const flott = f.maxFrameRate >= 24, bflott = best.maxFrameRate >= 24;
                if ((flott && !bflott) || (flott === bflott && (h > best.resolution.height || (h === best.resolution.height && f.maxFrameRate > best.maxFrameRate))))
                    best = f;
            }
        }
        return best ?? (g.videoFormats.length > 0 ? g.videoFormats[0] : null);
    }
    function setzeFormat() {
        const f = bestesFormat(geraet);
        if (f)
            kamera.cameraFormat = f;
    }
    onGeraetChanged: setzeFormat()
    Connections {
        target: Einstellungen
        function onEigeneChanged() {
            wurzel.setzeFormat();
        }
    }

    function ausloesen() {
        if (!bereit || zaehler > 0)
            return;
        if (modus === "video") {
            if (nimmtAuf)
                rekorder.stop();
            else if (ausloeser > 0)
                starteZaehler();
            else
                starteVideo();
            return;
        }
        if (ausloeser > 0)
            starteZaehler();
        else
            foto();
    }
    function starteZaehler() {
        zaehler = ausloeser;
        countdown.start();
    }
    function foto() {
        if (fotoOrdner === "") {
            melde(Sprache.t("Der Bilderordner fehlt noch.", "The pictures folder is missing."));
            return;
        }
        const ziel = fotoOrdner + "/" + Sprache.t("Foto ", "Photo ") + zeitName() + ".jpg";
        blitz.restart();
        if (Einstellungen.wert("kamera.klang", true))
            Klang.spiele("klick");
        wirkung.grabToImage(r => {
            if (r.saveToFile(ziel)) {
                wurzel.letzte = ziel;
                wurzel.letzteBild = ziel;
            } else
                wurzel.melde(Sprache.t("Foto ließ sich nicht sichern.", "The photo could not be saved."));
        }, Qt.size(wurzel.format.width, wurzel.format.height));
    }
    function starteVideo() {
        if (testbild) {
            melde(Sprache.t("Mit dem Testbild gibt es nur Fotos.", "With the test picture there are photos only."));
            return;
        }
        if (videoOrdner === "")
            return;
        rekorder.outputLocation = pfadUrl(videoOrdner + "/" + Sprache.t("Video ", "Video ") + zeitName() + ".mp4");
        rekorder.record();
    }
    function zeigeLetzte() {
        if (letzte === "")
            return;
        Quickshell.execDetached(["orchard-app", /\.mp4$/.test(letzte) ? "video" : "fotos", letzte]);
    }

    MediaDevices {
        id: geraete
    }
    Camera {
        id: kamera
        cameraDevice: wurzel.geraet ?? geraete.defaultVideoInput
        active: wurzel.vorhanden && !wurzel.testbild
        onErrorOccurred: (fehler, text) => wurzel.melde(text !== "" ? text : Sprache.t("Die Kamera meldet einen Fehler.", "The camera reports an error."))
    }
    CaptureSession {
        id: sitzung
        camera: wurzel.testbild ? null : kamera
        audioInput: Einstellungen.wert("kamera.ton", true) && wurzel.modus === "video" ? mikro : null
        recorder: MediaRecorder {
            id: rekorder
            quality: MediaRecorder.HighQuality
            mediaFormat {
                fileFormat: MediaFormat.MPEG4
                videoCodec: MediaFormat.VideoCodec.H264
                audioCodec: MediaFormat.AudioCodec.AAC
            }
            onRecorderStateChanged: if (recorderState === MediaRecorder.StoppedState && String(actualLocation) !== "") {
                const p = decodeURIComponent(String(actualLocation).replace(/^file:\/\//, ""));
                wurzel.letzte = p;
                wurzel.letzteBild = "";
                vorschau.rufe(["orchard-video", "vorschau", "-"], JSON.stringify([p]));
                wurzel.melde(Sprache.t("Video gesichert in Videos/Kamera", "Video saved to Videos/Kamera"));
            }
            onErrorOccurred: (fehler, text) => wurzel.melde(text)
        }
        videoOutput: wurzel.testbild ? null : bild
    }
    AudioInput {
        id: mikro
    }
    MediaPlayer {
        id: test
        source: wurzel.testbild && wurzel.testDatei !== "" ? wurzel.pfadUrl(wurzel.testDatei) : ""
        loops: MediaPlayer.Infinite
        videoOutput: wurzel.testbild ? bild : null
        onSourceChanged: if (source != "")
            play()
    }
    Process {
        id: testHolen
        command: ["orchard-kamera", "testbild"]
        running: wurzel.testbild && wurzel.testDatei === ""
        stdout: StdioCollector {
            onStreamFinished: wurzel.testDatei = text.trim()
        }
    }
    Process {
        command: ["orchard-kamera", "ordner", "foto"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: wurzel.fotoOrdner = text.trim()
        }
    }
    Process {
        command: ["orchard-kamera", "ordner", "video"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: wurzel.videoOrdner = text.trim()
        }
    }
    Process {
        command: ["orchard-kamera", "letzte"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const p = text.trim();
                if (p === "")
                    return;
                wurzel.letzte = p;
                if (/\.mp4$/.test(p))
                    vorschau.rufe(["orchard-video", "vorschau", "-"], JSON.stringify([p]));
                else
                    wurzel.letzteBild = p;
            }
        }
    }
    Ruf {
        id: vorschau
        onZeile: o => {
            if (o.p === wurzel.letzte && o.v)
                wurzel.letzteBild = o.v;
        }
    }
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            wurzel.zaehler -= 1;
            if (Einstellungen.wert("kamera.klang", true))
                Klang.spiele("klick");
            if (wurzel.zaehler <= 0) {
                stop();
                if (wurzel.modus === "video")
                    wurzel.starteVideo();
                else
                    wurzel.foto();
            }
        }
    }
    Timer {
        id: meldungWeg
        interval: 3500
        onTriggered: wurzel.meldung = ""
    }

    Rectangle {
        anchors.fill: parent
        color: "#0b0b0d"
    }

    // ── Bühne: das Bild im Seitenverhältnis der Kamera ──
    Item {
        id: flaeche
        anchors {
            fill: parent
            topMargin: 52
            bottomMargin: 112 + (wurzel.filterOffen && wurzel.modus === "foto" ? 92 : 0)
            leftMargin: 16
            rightMargin: 16
        }
        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        ClippingRectangle {
            id: buehne
            readonly property real seiten: wurzel.format.width / Math.max(1, wurzel.format.height)
            width: Math.min(parent.width, parent.height * seiten)
            height: width / seiten
            anchors.centerIn: parent
            radius: Math.min(22, Optik.rundung)
            color: "#000000"
            visible: wurzel.bereit
            VideoOutput {
                id: bild
                anchors.fill: parent
                fillMode: VideoOutput.Stretch
            }
            ShaderEffectSource {
                id: kameraBild
                sourceItem: bild
                hideSource: true
                live: true
                // Fotos in voller Größe: die Quelle hat die Auflösung der Kamera, nicht die des Fensters.
                textureSize: Qt.size(Math.min(1920, wurzel.format.width), Math.min(1080, wurzel.format.height))
                anchors.fill: parent
                visible: false
            }
            ShaderEffect {
                id: wirkung
                anchors.fill: parent
                property var quelle: kameraBild
                property real spiegeln: wurzel.spiegeln ? 1 : 0
                property real vignette: Filter.finde(wurzel.modus === "foto" ? wurzel.filter : "keiner").v
                property matrix4x4 farbe: {
                    const w = Filter.werte(wurzel.modus === "foto" ? wurzel.filter : "keiner");
                    return Qt.matrix4x4(w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11], w[12], w[13], w[14], w[15]);
                }
                property vector4d versatz: Qt.vector4d(0, 0, 0, 0)
                fragmentShader: Qt.resolvedUrl("../../shader/kamera.frag.qsb")
            }
            // Drittel-Raster
            Repeater {
                model: Einstellungen.wert("kamera.raster", false) ? 4 : 0
                Rectangle {
                    required property int index
                    readonly property bool senkrecht: index < 2
                    x: senkrecht ? buehne.width * (index + 1) / 3 : 0
                    y: senkrecht ? 0 : buehne.height * (index - 1) / 3
                    width: senkrecht ? 1 : buehne.width
                    height: senkrecht ? buehne.height : 1
                    color: Qt.rgba(1, 1, 1, 0.35)
                }
            }
            // Blitz beim Auslösen
            Rectangle {
                id: weiss
                anchors.fill: parent
                color: "#ffffff"
                opacity: 0
                SequentialAnimation {
                    id: blitz
                    NumberAnimation {
                        target: weiss
                        property: "opacity"
                        to: 0.85
                        duration: 40
                    }
                    NumberAnimation {
                        target: weiss
                        property: "opacity"
                        to: 0
                        duration: 320
                    }
                }
            }
            // Selbstauslöser
            Text {
                anchors.centerIn: parent
                visible: wurzel.zaehler > 0
                text: wurzel.zaehler
                color: "#ffffff"
                style: Text.Raised
                styleColor: Qt.rgba(0, 0, 0, 0.4)
                font.family: Optik.schriftKopf
                font.pixelSize: Math.min(180, buehne.height * 0.4)
                font.weight: Font.Bold
            }
            // Läuft eine Aufnahme: Zeit oben in der Mitte
            Rectangle {
                visible: wurzel.nimmtAuf
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                width: aufZeit.implicitWidth + 40
                height: 32
                radius: 16
                color: Qt.rgba(0, 0, 0, 0.55)
                Rectangle {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    radius: 5
                    color: "#ff3b30"
                    SequentialAnimation on opacity {
                        running: wurzel.nimmtAuf
                        loops: Animation.Infinite
                        NumberAnimation {
                            to: 0.25
                            duration: 600
                        }
                        NumberAnimation {
                            to: 1
                            duration: 600
                        }
                    }
                }
                Text {
                    id: aufZeit
                    x: 30
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property int s: Math.floor(rekorder.duration / 1000)
                    text: Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60
                    color: "#ffffff"
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    font.weight: Font.DemiBold
                    font.features: { "tnum": 1 }
                }
            }
            Rectangle {
                visible: wurzel.testbild
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 12
                width: testText.implicitWidth + 20
                height: 26
                radius: 13
                color: Qt.rgba(0, 0, 0, 0.55)
                Text {
                    id: testText
                    anchors.centerIn: parent
                    text: Sprache.t("Testbild", "Test picture")
                    color: "#ffffff"
                    font.family: Optik.schrift
                    font.pixelSize: Optik.klein
                }
            }
        }
        // Keine Kamera
        Column {
            anchors.centerIn: parent
            visible: !wurzel.bereit
            width: Math.min(380, parent.width - 48)
            spacing: 10
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 88
                height: 88
                radius: 44
                color: Qt.rgba(1, 1, 1, 0.08)
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.testbild ? "progress_activity" : "no_photography"
                    groesse: 46
                    color: Qt.rgba(1, 1, 1, 0.75)
                }
            }
            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: wurzel.testbild ? Sprache.t("Testbild wird vorbereitet …", "Preparing test picture …") : Sprache.t("Keine Kamera gefunden", "No camera found")
                color: "#ffffff"
                font.family: Optik.schriftKopf
                font.pixelSize: Optik.gross + 4
                font.weight: Font.Bold
            }
            Text {
                visible: !wurzel.testbild
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                text: Sprache.t("Schließe eine Webcam an – sie erscheint hier von selbst. Ist sie eingebaut, prüfe, ob ein Schalter oder eine Taste sie abdeckt.", "Plug in a webcam – it appears here by itself. If it is built in, check whether a switch or key covers it.")
                color: Qt.rgba(1, 1, 1, 0.65)
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
                lineHeight: 1.2
            }
            Item {
                width: 1
                height: 6
            }
            Knopf {
                visible: !wurzel.testbild
                anchors.horizontalCenter: parent.horizontalCenter
                symbol: "science"
                text: Sprache.t("Mit Testbild ausprobieren", "Try with a test picture")
                onGedrueckt: wurzel.testbild = true
            }
        }
    }

    // ── Oben rechts: Werkzeuge ──
    Row {
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 9
        spacing: 4
        Taste {
            symbol: wurzel.ausloeser === 0 ? "timer_off" : wurzel.ausloeser === 3 ? "timer_3" : "timer_10"
            hervor: wurzel.ausloeser > 0
            name: Sprache.t("Selbstauslöser", "Self-timer")
            onGedrueckt: Einstellungen.setze("kamera.selbstausloeser", wurzel.ausloeser === 0 ? 3 : wurzel.ausloeser === 3 ? 10 : 0)
        }
        Taste {
            symbol: "flip"
            hervor: wurzel.spiegeln
            name: Sprache.t("Spiegeln", "Mirror")
            onGedrueckt: Einstellungen.setze("kamera.spiegeln", !wurzel.spiegeln)
        }
        Taste {
            symbol: "grid_on"
            hervor: Einstellungen.wert("kamera.raster", false) === true
            name: Sprache.t("Raster", "Grid")
            onGedrueckt: Einstellungen.setze("kamera.raster", !Einstellungen.wert("kamera.raster", false))
        }
        Taste {
            visible: wurzel.modus === "foto"
            symbol: "filter_vintage"
            hervor: wurzel.filterOffen || wurzel.filter !== "keiner"
            name: Sprache.t("Filter", "Filters")
            onGedrueckt: wurzel.filterOffen = !wurzel.filterOffen
        }
        Taste {
            visible: geraete.videoInputs.length > 1
            symbol: "cameraswitch"
            name: Sprache.t("Andere Kamera", "Switch camera")
            onGedrueckt: {
                const l = geraete.videoInputs;
                const i = l.findIndex(g => String(g.id) === String(wurzel.geraet?.id));
                Einstellungen.setze("kamera.geraet", String(l[(i + 1) % l.length].id));
            }
        }
    }

    // ── Filter: kleine Vorschau je Filter ──
    ListView {
        id: filterLeiste
        anchors.bottom: unten.top
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 32, contentWidth)
        height: 84
        visible: wurzel.filterOffen && wurzel.modus === "foto" && wurzel.bereit
        orientation: ListView.Horizontal
        spacing: 10
        interactive: contentWidth > width
        model: Filter.liste
        delegate: Item {
            id: fz
            required property var modelData
            width: 84
            height: 84
            readonly property bool an: wurzel.filter === modelData.id
            ClippingRectangle {
                width: 84
                height: 56
                radius: 12
                color: "#000000"
                border.width: fz.an ? 2 : 0
                border.color: Optik.akzent
                ShaderEffect {
                    anchors.fill: parent
                    property var quelle: kameraBild
                    property real spiegeln: wurzel.spiegeln ? 1 : 0
                    property real vignette: fz.modelData.v
                    property matrix4x4 farbe: {
                        const w = Filter.werte(fz.modelData.id);
                        return Qt.matrix4x4(w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11], w[12], w[13], w[14], w[15]);
                    }
                    property vector4d versatz: Qt.vector4d(0, 0, 0, 0)
                    fragmentShader: Qt.resolvedUrl("../../shader/kamera.frag.qsb")
                }
            }
            Text {
                y: 62
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Sprache.t(fz.modelData.de, fz.modelData.en)
                color: fz.an ? Optik.akzent : Qt.rgba(1, 1, 1, 0.8)
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
                font.weight: fz.an ? Font.Bold : Font.Normal
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    wurzel.filter = fz.modelData.id;
                    Einstellungen.setze("kamera.filter", fz.modelData.id);
                }
            }
        }
    }

    // ── Unten: letzte Aufnahme, Auslöser, Foto/Video ──
    Item {
        id: unten
        anchors.bottom: parent.bottom
        width: parent.width
        height: 112
        // Letzte Aufnahme → Fotos bzw. Video
        ClippingRectangle {
            x: 28
            anchors.verticalCenter: knopf.verticalCenter
            width: 52
            height: 52
            radius: 12
            color: Qt.rgba(1, 1, 1, 0.1)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.2)
            visible: wurzel.letzte !== ""
            Accessible.role: Accessible.Button
            Accessible.name: Sprache.t("Letzte Aufnahme öffnen", "Open last capture")
            Image {
                anchors.fill: parent
                source: wurzel.letzteBild !== "" ? wurzel.pfadUrl(wurzel.letzteBild) : ""
                sourceSize: Qt.size(104, 104)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Symbol {
                visible: /\.mp4$/.test(wurzel.letzte)
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 3
                name: "videocam"
                voll: true
                groesse: 16
                color: "#ffffff"
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.zeigeLetzte()
            }
        }
        // Auslöser
        Item {
            id: knopf
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            width: 72
            height: 72
            opacity: wurzel.bereit ? 1 : 0.4
            Accessible.role: Accessible.Button
            Accessible.name: wurzel.modus === "video" ? (wurzel.nimmtAuf ? Sprache.t("Aufnahme beenden", "Stop recording") : Sprache.t("Aufnahme starten", "Start recording")) : Sprache.t("Foto aufnehmen", "Take photo")
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 4
                border.color: "#ffffff"
            }
            Rectangle {
                anchors.centerIn: parent
                readonly property bool eckig: wurzel.nimmtAuf
                width: eckig ? 28 : knopfMaus.pressed ? 50 : 58
                height: width
                radius: eckig ? 7 : width / 2
                color: wurzel.modus === "video" ? "#ff3b30" : "#ffffff"
                Behavior on width {
                    NumberAnimation {
                        duration: Bewegung.effekt
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.federnd
                    }
                }
                Behavior on radius {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            MouseArea {
                id: knopfMaus
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.ausloesen()
            }
        }
        // Foto | Video
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: knopf.verticalCenter
            width: wahlReihe.width + 8
            height: 36
            radius: 18
            color: Qt.rgba(1, 1, 1, 0.1)
            opacity: wurzel.nimmtAuf ? 0.4 : 1
            Row {
                id: wahlReihe
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [["foto", "Foto", "Photo", "photo_camera"], ["video", "Video", "Video", "videocam"]]
                    Rectangle {
                        id: wahl
                        required property var modelData
                        readonly property bool an: wurzel.modus === modelData[0]
                        width: wahlText.implicitWidth + 46
                        height: 28
                        radius: 14
                        color: an ? "#ffffff" : "transparent"
                        Behavior on color {
                            ColorAnimation {
                                duration: Bewegung.effekt
                            }
                        }
                        Symbol {
                            x: 12
                            anchors.verticalCenter: parent.verticalCenter
                            name: wahl.modelData[3]
                            voll: wahl.an
                            groesse: 16
                            color: wahl.an ? "#111111" : "#ffffff"
                        }
                        Text {
                            id: wahlText
                            x: 34
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(wahl.modelData[1], wahl.modelData[2])
                            color: wahl.an ? "#111111" : "#ffffff"
                            font.family: Optik.schrift
                            font.pixelSize: Optik.gross
                            font.weight: Font.DemiBold
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !wurzel.nimmtAuf
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.modus = wahl.modelData[0]
                        }
                    }
                }
            }
        }
    }

    // Meldung
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: unten.top
        anchors.bottomMargin: 8
        visible: wurzel.meldung !== ""
        width: Math.min(parent.width - 48, mText.implicitWidth + 32)
        height: 36
        radius: 18
        color: Qt.rgba(0.1, 0.1, 0.12, 0.9)
        Text {
            id: mText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, parent.width - 32)
            elide: Text.ElideRight
            text: wurzel.meldung
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
        }
    }

    // Tasten: Leertaste/Enter löst aus, F/V wechselt den Modus
    Shortcut {
        sequences: ["Space", "Return", "Enter"]
        onActivated: wurzel.ausloesen()
    }
    Shortcut {
        sequence: "F"
        enabled: !wurzel.nimmtAuf
        onActivated: wurzel.modus = "foto"
    }
    Shortcut {
        sequence: "V"
        enabled: !wurzel.nimmtAuf
        onActivated: wurzel.modus = "video"
    }
    Shortcut {
        sequence: "Escape"
        enabled: wurzel.zaehler > 0
        onActivated: {
            countdown.stop();
            wurzel.zaehler = 0;
        }
    }

    component Taste: Item {
        id: taste
        property string symbol: ""
        property string name: ""
        property bool hervor: false
        signal gedrueckt
        width: 38
        height: 38
        Accessible.role: Accessible.Button
        Accessible.name: name
        Rectangle {
            anchors.fill: parent
            radius: 19
            color: tm.containsMouse ? Qt.rgba(1, 1, 1, 0.18) : taste.hervor ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
        }
        Symbol {
            anchors.centerIn: parent
            name: taste.symbol
            voll: taste.hervor
            groesse: 21
            color: taste.hervor ? Optik.akzent : "#ffffff"
        }
        Rectangle {
            visible: tm.containsMouse
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.bottom
            anchors.topMargin: 6
            width: th.implicitWidth + 16
            height: 26
            radius: 8
            color: Qt.rgba(0, 0, 0, 0.8)
            z: 5
            Text {
                id: th
                anchors.centerIn: parent
                text: taste.name
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
            }
        }
        MouseArea {
            id: tm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Klang.spiele("klick");
                taste.gedrueckt();
            }
        }
    }
}
