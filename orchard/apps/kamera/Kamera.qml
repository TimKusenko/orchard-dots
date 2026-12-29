import QtQuick
import QtMultimedia
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "Filter.js" as Filter

// Kamera: Vorschau der Webcam, Fotos, Serien (mit Selbstauslöser, Filtern und Helligkeit) und Videos mit Ton.
// Fotos landen in Bilder/Kamera (Fotos-App), Videos in Videos/Kamera (Video-App).
// Filter, Helligkeit und Spiegeln wirken auf Vorschau, Fotos und Serien; Videos werden unverändert aufgenommen.
// Ohne Kamera (etwa in der Test-VM) erklärt ein Leerzustand, was los ist; „Mit Testbild ausprobieren“ zeigt
// ein Testvideo als Quelle. Es werden nie Bilder einer Kamera gespeichert, ohne dass jemand auslöst.
Item {
    id: wurzel

    property real linksFrei: 0
    property string modus: ["foto", "serie", "video"].includes(Einstellungen.wert("kamera.modus", "foto")) ? Einstellungen.wert("kamera.modus", "foto") : "foto"
    property bool testbild: Quickshell.env("ORCHARD_KAMERA_TESTBILD") === "1"
    property string testDatei: ""
    property string testFehler: ""
    property string fehler: "" // Fehler der Kamera (belegt, kein Zugriff …)
    property bool kameraAn: true // für „Erneut versuchen“ kurz aus
    property string filter: Einstellungen.wert("kamera.filter", "keiner")
    property string klappe: "" // "" | filter | streifen – das Band über den Bedienelementen
    property string feld: "" // "" | aufloesung | helligkeit – kleines Feld unter der Werkzeugleiste
    property int zaehler: 0 // Selbstauslöser läuft
    property int serieRest: 0 // Serie läuft: so viele Bilder fehlen noch
    property int serieNr: 0
    property string serieZeit: ""
    property string letzte: ""
    property string letzteBild: "" // Vorschaubild der letzten Aufnahme
    property var bilder: ({}) // Pfad eines Videos → Vorschaubild
    property string meldung: ""
    property string meldungTat: "" // Text des Knopfs in der Meldung
    property var _tat: null
    property bool ersterHinweis: true
    property string fotoOrdner: ""
    property string videoOrdner: ""
    readonly property bool spiegeln: Einstellungen.wert("kamera.spiegeln", true) === true
    readonly property bool raster: Einstellungen.wert("kamera.raster", false) === true
    readonly property bool mitTon: Einstellungen.wert("kamera.ton", true) === true
    readonly property bool mitStreifen: Einstellungen.wert("kamera.streifen", true) === true
    readonly property int ausloeser: Number(Einstellungen.wert("kamera.selbstausloeser", 0))
    readonly property int serieAnzahl: Math.max(2, Math.min(20, Number(Einstellungen.wert("kamera.serie", 5))))
    readonly property real helligkeit: Math.max(-50, Math.min(50, Number(Einstellungen.wert("kamera.helligkeit", 0)))) / 100
    readonly property bool bildModus: modus !== "video" // Filter und Helligkeit wirken nur hier
    readonly property var geraet: {
        const l = geraete.videoInputs;
        const w = Einstellungen.wert("kamera.geraet", "");
        return l.find(g => String(g.id) === w) ?? (l.length > 0 ? geraete.defaultVideoInput : null);
    }
    readonly property bool vorhanden: geraete.videoInputs.length > 0
    readonly property bool bereit: testbild ? testDatei !== "" : (vorhanden && fehler === "")
    readonly property bool nimmtAuf: rekorder.recorderState !== MediaRecorder.StoppedState
    readonly property bool pausiert: rekorder.recorderState === MediaRecorder.PausedState
    readonly property bool beschaeftigt: zaehler > 0 || serieRest > 0
    // Größe des Bildes: aus dem gewählten Kameraformat, sonst 16:9
    readonly property size format: testbild ? Qt.size(1280, 720) : (kamera.cameraFormat.resolution.width > 0 ? kamera.cameraFormat.resolution : Qt.size(1280, 720))
    readonly property bool eng: width < 760

    function pfadUrl(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    // Meldung unten; mit tat (Text + Funktion) bekommt sie einen Knopf.
    function melde(t, tatText, tat) {
        meldung = t;
        meldungTat = tatText ?? "";
        _tat = tat ?? null;
        meldungWeg.interval = tatText ? 6000 : 3500;
        meldungWeg.restart();
    }
    function zeitName() {
        return Qt.formatDateTime(new Date(), "yyyy-MM-dd HH.mm.ss");
    }
    function setzeModus(m) {
        if (nimmtAuf || beschaeftigt || modus === m)
            return;
        modus = m;
        Einstellungen.setze("kamera.modus", m);
        if (m === "video" && klappe === "filter")
            klappe = "";
        if (m === "video" && feld === "helligkeit")
            feld = "";
    }
    function schalteKlappe(k) {
        klappe = klappe === k ? "" : k;
        feld = "";
    }
    function schalteFeld(f) {
        feld = feld === f ? "" : f;
    }

    // ── Format ──
    readonly property var grenzen: ({ sparsam: 480, mittel: 720, hoch: 1080 })
    // Bestes Format bis zur Höhe der Stufe: erst die Höhe, dann mindestens 24 Bilder/s, dann mehr Bilder/s.
    function bestesFormat(g, stufe) {
        if (!g)
            return null;
        const grenze = grenzen[stufe] ?? 720;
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
    function formatText(f) {
        return f ? f.resolution.width + " × " + f.resolution.height + " · " + Math.round(f.maxFrameRate) + Sprache.t(" B/s", " fps") : "";
    }
    // Nur wechseln, wenn sich das Format wirklich ändert – sonst stockt das Bild bei jeder Einstellung kurz.
    function setzeFormat() {
        const f = bestesFormat(geraet, Einstellungen.wert("kamera.aufloesung", "mittel"));
        const a = kamera.cameraFormat;
        if (f && (f.resolution.width !== a.resolution.width || f.resolution.height !== a.resolution.height || f.maxFrameRate !== a.maxFrameRate || f.pixelFormat !== a.pixelFormat))
            kamera.cameraFormat = f;
    }
    onGeraetChanged: setzeFormat()
    Connections {
        target: Einstellungen
        function onEigeneChanged() {
            wurzel.setzeFormat();
        }
    }

    // ── Auslösen ──
    function ausloesen() {
        if (!bereit)
            return;
        if (zaehler > 0) { // ein zweiter Druck bricht den Selbstauslöser ab
            abbrechen();
            return;
        }
        if (serieRest > 0)
            return;
        if (modus === "video" && nimmtAuf) {
            rekorder.stop();
            return;
        }
        if (modus === "video" && testbild) {
            melde(Sprache.t("Mit dem Testbild gibt es nur Fotos und Serien.", "With the test picture there are only photos and bursts."));
            return;
        }
        if (ausloeser > 0) {
            zaehler = ausloeser;
            countdown.start();
        } else
            jetzt();
    }
    function abbrechen() {
        countdown.stop();
        zaehler = 0;
    }
    function jetzt() {
        if (modus === "video")
            starteVideo();
        else if (modus === "serie")
            starteSerie();
        else
            foto(Sprache.t("Foto ", "Photo ") + zeitName());
    }
    function foto(name, still) {
        if (fotoOrdner === "") {
            melde(Sprache.t("Der Bilderordner fehlt noch.", "The pictures folder is missing."));
            serieRest = 0;
            return;
        }
        const ziel = fotoOrdner + "/" + name + ".jpg";
        blitz.restart();
        if (Einstellungen.wert("kamera.klang", true))
            Klang.spiele("klick");
        wirkung.grabToImage(r => {
            if (r.saveToFile(ziel)) {
                wurzel.neueAufnahme(ziel, ziel);
                if (!still && wurzel.ersterHinweis) {
                    wurzel.ersterHinweis = false;
                    wurzel.melde(Sprache.t("Foto gesichert in Bilder/Kamera", "Photo saved to Pictures/Camera"), Sprache.t("Zeigen", "Show"), () => wurzel.zeigeLetzte());
                }
            } else {
                wurzel.serieRest = 0;
                wurzel.melde(Sprache.t("Foto ließ sich nicht sichern.", "The photo could not be saved."));
            }
            if (wurzel.serieRest > 0)
                serieTakt.restart();
        }, Qt.size(wurzel.format.width, wurzel.format.height));
    }
    function starteSerie() {
        serieZeit = zeitName();
        serieNr = 0;
        serieRest = serieAnzahl;
        serieBild();
    }
    function serieBild() {
        if (serieRest <= 0)
            return;
        serieNr += 1;
        serieRest -= 1;
        foto(Sprache.t("Serie ", "Burst ") + serieZeit + " " + (serieNr < 10 ? "0" : "") + serieNr, true);
        if (serieRest === 0)
            melde(Sprache.t(serieNr + " Fotos gesichert in Bilder/Kamera", serieNr + " photos saved to Pictures/Camera"), Sprache.t("Zeigen", "Show"), () => wurzel.zeigeLetzte());
    }
    function starteVideo() {
        if (videoOrdner === "") {
            melde(Sprache.t("Der Videoordner fehlt noch.", "The videos folder is missing."));
            return;
        }
        rekorder.outputLocation = pfadUrl(videoOrdner + "/" + Sprache.t("Video ", "Video ") + zeitName() + ".mp4");
        rekorder.record();
    }
    function pause() {
        if (!nimmtAuf)
            return;
        if (pausiert)
            rekorder.record();
        else
            rekorder.pause();
    }

    // ── Aufnahmen ──
    function neueAufnahme(p, bild) {
        letzte = p;
        letzteBild = bild;
        for (let i = 0; i < aufnahmen.count; i++)
            if (aufnahmen.get(i).pfad === p) {
                aufnahmen.remove(i);
                break;
            }
        aufnahmen.insert(0, { pfad: p });
        while (aufnahmen.count > 24)
            aufnahmen.remove(aufnahmen.count - 1);
        pop.restart();
    }
    function zeige(p) {
        if (p !== "")
            Quickshell.execDetached(["orchard-app", /\.mp4$/.test(p) ? "video" : "fotos", p]);
    }
    function zeigeLetzte() {
        zeige(letzte);
    }
    function miniaturGedrueckt() {
        if (mitStreifen && aufnahmen.count > 0)
            schalteKlappe("streifen");
        else
            zeigeLetzte();
    }
    function loesche(p) {
        if (weg.running || p === "")
            return;
        weg.pfad = p;
        weg.running = true;
    }
    function nachLoeschen(p) {
        for (let i = 0; i < aufnahmen.count; i++)
            if (aufnahmen.get(i).pfad === p) {
                aufnahmen.remove(i);
                break;
            }
        const n = aufnahmen.count > 0 ? aufnahmen.get(0).pfad : "";
        letzte = n;
        letzteBild = n === "" ? "" : /\.mp4$/.test(n) ? (bilder[n] ?? "") : n;
        if (aufnahmen.count === 0 && klappe === "streifen")
            klappe = "";
        melde(Sprache.t("In den Papierkorb gelegt", "Moved to the trash"));
    }
    function einstellungen() {
        Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "flaeche", "seite", "einstellungen", "kamera"]);
    }
    function nochmal() {
        fehler = "";
        kameraAn = false;
        Qt.callLater(() => wurzel.kameraAn = true);
    }

    ListModel {
        id: aufnahmen
    }
    MediaDevices {
        id: geraete
    }
    Camera {
        id: kamera
        cameraDevice: wurzel.geraet ?? geraete.defaultVideoInput
        active: wurzel.vorhanden && !wurzel.testbild && wurzel.kameraAn
        onErrorOccurred: (fehler, text) => wurzel.fehler = text !== "" ? text : Sprache.t("Die Kamera meldet einen Fehler.", "The camera reports an error.")
    }
    CaptureSession {
        id: sitzung
        camera: wurzel.testbild ? null : kamera
        audioInput: wurzel.mitTon && wurzel.modus === "video" ? mikro : null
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
                wurzel.neueAufnahme(p, wurzel.bilder[p] ?? "");
                vorschau.rufe(["orchard-video", "vorschau", "-"], JSON.stringify([p]));
                wurzel.melde(Sprache.t("Video gesichert in Videos/Kamera", "Video saved to Videos/Camera"), Sprache.t("Zeigen", "Show"), () => wurzel.zeigeLetzte());
            }
            onErrorOccurred: (fehler, text) => wurzel.melde(text !== "" ? text : Sprache.t("Die Aufnahme ist fehlgeschlagen.", "The recording failed."))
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
        running: wurzel.testbild && wurzel.testDatei === "" && wurzel.testFehler === ""
        stdout: StdioCollector {
            onStreamFinished: wurzel.testDatei = text.trim()
        }
        stderr: StdioCollector {
            id: testFehlerText
        }
        onExited: code => {
            if (code !== 0)
                wurzel.testFehler = testFehlerText.text.trim().indexOf("ffmpeg") >= 0 ? Sprache.t("Für das Testbild fehlt das Programm ffmpeg.", "The test picture needs the program ffmpeg.") : Sprache.t("Das Testbild ließ sich nicht erzeugen.", "The test picture could not be created.");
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
    // Die neuesten Aufnahmen für Miniatur und Galerie-Streifen, einmal beim Start.
    Process {
        command: ["orchard-kamera", "liste", "24"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n").filter(p => p !== "");
                for (const p of l)
                    aufnahmen.append({ pfad: p });
                if (l.length === 0)
                    return;
                wurzel.letzte = l[0];
                wurzel.letzteBild = /\.mp4$/.test(l[0]) ? "" : l[0];
                const v = l.filter(p => /\.mp4$/.test(p));
                if (v.length > 0)
                    vorschau.rufe(["orchard-video", "vorschau", "-"], JSON.stringify(v));
            }
        }
    }
    Process {
        id: weg
        property string pfad: ""
        command: ["orchard-kamera", "papierkorb", pfad]
        stderr: StdioCollector {
            id: wegText
        }
        onExited: code => {
            if (code === 0)
                wurzel.nachLoeschen(pfad);
            else
                wurzel.melde(wegText.text.trim() !== "" ? wegText.text.trim() : Sprache.t("Ließ sich nicht in den Papierkorb legen.", "Could not be moved to the trash."));
        }
    }
    Ruf {
        id: vorschau
        onZeile: o => {
            if (!o.p || !o.v)
                return;
            const b = Object.assign({}, wurzel.bilder);
            b[o.p] = o.v;
            wurzel.bilder = b;
            if (o.p === wurzel.letzte)
                wurzel.letzteBild = o.v;
        }
    }
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: {
            wurzel.zaehler -= 1;
            if (wurzel.zaehler > 0 && wurzel.zaehler <= 3 && Einstellungen.wert("kamera.klang", true))
                Klang.spiele("klick");
            if (wurzel.zaehler <= 0) {
                stop();
                wurzel.jetzt();
            }
        }
    }
    // Abstand zwischen den Bildern einer Serie (läuft nur während der Serie)
    Timer {
        id: serieTakt
        interval: 120
        onTriggered: wurzel.serieBild()
    }
    Timer {
        id: meldungWeg
        interval: 3500
        onTriggered: wurzel.meldung = ""
    }

    // Hintergrund: schwarz, solange ein Bild da ist; ohne Kamera der normale Fenstergrund (hell oder dunkel).
    Rectangle {
        anchors.fill: parent
        color: "#0b0b0d"
        opacity: wurzel.bereit ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.oeffnen
            }
        }
    }

    // ── Bühne: das Bild im Seitenverhältnis der Kamera ──
    Item {
        id: flaeche
        anchors {
            fill: parent
            topMargin: 52
            bottomMargin: 112 + (wurzel.klappe !== "" && wurzel.bereit ? 92 : 0)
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
                property real vignette: Filter.finde(wurzel.bildModus ? wurzel.filter : "keiner").v
                property matrix4x4 farbe: {
                    const w = Filter.werte(wurzel.bildModus ? wurzel.filter : "keiner");
                    return Qt.matrix4x4(w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11], w[12], w[13], w[14], w[15]);
                }
                property vector4d versatz: {
                    const h = wurzel.bildModus ? wurzel.helligkeit * 0.5 : 0;
                    return Qt.vector4d(h, h, h, 0);
                }
                fragmentShader: Qt.resolvedUrl("../../shader/kamera.frag.qsb")
            }
            // Drittel-Raster
            Repeater {
                model: wurzel.raster ? 4 : 0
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
                visible: opacity > 0
                SequentialAnimation {
                    id: blitz
                    NumberAnimation {
                        target: weiss
                        property: "opacity"
                        to: wurzel.modus === "serie" ? 0.45 : 0.85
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
            Countdown {
                anchors.centerIn: parent
                gesamt: wurzel.ausloeser
                rest: wurzel.zaehler
                scale: Math.min(1, buehne.height / 300)
                onAbbrechen: wurzel.abbrechen()
            }
            // Läuft eine Aufnahme oder Serie: oben in der Mitte
            Rectangle {
                visible: wurzel.nimmtAuf || wurzel.serieRest > 0
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14
                width: aufZeit.implicitWidth + 44
                height: 32
                radius: 16
                color: Qt.rgba(0, 0, 0, 0.55)
                Rectangle {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    radius: wurzel.pausiert ? 2 : 5
                    color: wurzel.pausiert ? "#ffd60a" : "#ff3b30"
                    SequentialAnimation on opacity {
                        running: wurzel.nimmtAuf && !wurzel.pausiert
                        loops: Animation.Infinite
                        onRunningChanged: if (!running)
                            parent.opacity = 1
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
                Schrift {
                    id: aufZeit
                    x: 32
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property int s: Math.floor(rekorder.duration / 1000)
                    text: wurzel.serieRest > 0 ? Sprache.t("Serie ", "Burst ") + wurzel.serieNr + " / " + wurzel.serieAnzahl : (Math.floor(s / 60) + ":" + (s % 60 < 10 ? "0" : "") + s % 60) + (wurzel.pausiert ? Sprache.t("  ·  Pause", "  ·  Paused") : "")
                    stufe: "ueberschrift"
                    groesse: Optik.gross + 1
                    font.features: { "tnum": 1 }
                    color: "#ffffff"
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
                Schrift {
                    id: testText
                    anchors.centerIn: parent
                    text: Sprache.t("Testbild", "Test picture")
                    stufe: "klein"
                    color: "#ffffff"
                }
            }
            // Name des Filters, kurz nach dem Wechsel
            Rectangle {
                id: filterName
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 14
                width: fnText.implicitWidth + 28
                height: 32
                radius: 16
                color: Qt.rgba(0, 0, 0, 0.55)
                opacity: 0
                visible: opacity > 0
                Schrift {
                    id: fnText
                    anchors.centerIn: parent
                    text: { const f = Filter.finde(wurzel.filter); return Sprache.t(f.de, f.en); }
                    font.weight: Font.DemiBold
                    color: "#ffffff"
                }
                SequentialAnimation {
                    id: filterZeigen
                    NumberAnimation {
                        target: filterName
                        property: "opacity"
                        to: 1
                        duration: Bewegung.effekt
                    }
                    PauseAnimation {
                        duration: 900
                    }
                    NumberAnimation {
                        target: filterName
                        property: "opacity"
                        to: 0
                        duration: Bewegung.oeffnen
                    }
                }
            }
        }
        // Ohne Bild: klar sagen, was los ist, und was man tun kann.
        Leer {
            anchors.centerIn: parent
            visible: !wurzel.bereit
            warnt: wurzel.testFehler !== "" || (!wurzel.testbild && wurzel.fehler !== "")
            symbol: wurzel.testbild ? (wurzel.testFehler !== "" ? "error" : "hourglass_top") : wurzel.fehler !== "" ? "videocam_off" : "no_photography"
            titel: wurzel.testbild ? (wurzel.testFehler !== "" ? Sprache.t("Kein Testbild", "No test picture") : Sprache.t("Testbild wird vorbereitet …", "Preparing test picture …")) : wurzel.fehler !== "" ? Sprache.t("Die Kamera ist nicht verfügbar", "The camera is not available") : Sprache.t("Keine Kamera gefunden", "No camera found")
            text: wurzel.testbild ? wurzel.testFehler : wurzel.fehler !== "" ? Sprache.t("Vielleicht nutzt ein anderes Programm sie gerade. Meldung: ", "Maybe another program is using it. Message: ") + wurzel.fehler : Sprache.t("Schließe eine Webcam an – sie erscheint hier von selbst. Ist sie eingebaut, prüfe, ob ein Schalter oder eine Taste sie abdeckt.", "Plug in a webcam – it appears here by itself. If it is built in, check whether a switch or key covers it.")
            knopf: wurzel.testbild ? (wurzel.testFehler !== "" ? Sprache.t("Zurück", "Back") : "") : wurzel.fehler !== "" ? Sprache.t("Erneut versuchen", "Try again") : Sprache.t("Mit Testbild ausprobieren", "Try with a test picture")
            knopfSymbol: wurzel.testbild ? "arrow_back" : wurzel.fehler !== "" ? "refresh" : "science"
            onGedrueckt: {
                if (wurzel.testbild) {
                    wurzel.testbild = false;
                    wurzel.testFehler = "";
                } else if (wurzel.fehler !== "")
                    wurzel.nochmal();
                else
                    wurzel.testbild = true;
            }
            Knopf {
                visible: !wurzel.testbild && wurzel.fehler !== ""
                implicitHeight: 36
                symbol: "science"
                text: Sprache.t("Testbild", "Test picture")
                onGedrueckt: wurzel.testbild = true
            }
            Knopf {
                visible: !wurzel.testbild && wurzel.letzte !== ""
                implicitHeight: 36
                symbol: "photo_library"
                text: Sprache.t("Aufnahmen", "Captures")
                onGedrueckt: Quickshell.execDetached(["orchard-app", "fotos", wurzel.fotoOrdner])
            }
            Knopf {
                visible: !wurzel.testbild
                implicitHeight: 36
                symbol: "settings"
                text: Sprache.t("Einstellungen", "Settings")
                onGedrueckt: wurzel.einstellungen()
            }
        }
    }

    // ── Oben rechts: Werkzeuge (nur mit Bild) ──
    Row {
        id: werkzeuge
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 7
        spacing: 2
        visible: wurzel.bereit
        Taste {
            symbol: "high_quality"
            text: wurzel.format.height + "p"
            hervor: wurzel.feld === "aufloesung"
            enabled: !wurzel.testbild && !wurzel.nimmtAuf
            name: Sprache.t("Auflösung", "Resolution")
            onGedrueckt: wurzel.schalteFeld("aufloesung")
        }
        Taste {
            visible: wurzel.bildModus
            symbol: "brightness_6"
            text: wurzel.helligkeit === 0 ? "" : (wurzel.helligkeit > 0 ? "+" : "") + Math.round(wurzel.helligkeit * 100)
            hervor: wurzel.feld === "helligkeit" || wurzel.helligkeit !== 0
            name: Sprache.t("Helligkeit", "Brightness")
            kuerzel: "H"
            onGedrueckt: wurzel.schalteFeld("helligkeit")
        }
        Taste {
            symbol: wurzel.ausloeser === 0 ? "timer_off" : "timer"
            text: wurzel.ausloeser > 0 ? wurzel.ausloeser + " s" : ""
            hervor: wurzel.ausloeser > 0
            name: Sprache.t("Selbstauslöser", "Self-timer") + (wurzel.ausloeser > 0 ? " " + wurzel.ausloeser + " s" : Sprache.t(" aus", " off"))
            kuerzel: "T"
            enabled: !wurzel.beschaeftigt
            onGedrueckt: Einstellungen.setze("kamera.selbstausloeser", wurzel.ausloeser === 0 ? 3 : wurzel.ausloeser === 3 ? 10 : 0)
        }
        Taste {
            symbol: "flip"
            hervor: wurzel.spiegeln
            name: Sprache.t("Spiegeln", "Mirror")
            kuerzel: "M"
            onGedrueckt: Einstellungen.setze("kamera.spiegeln", !wurzel.spiegeln)
        }
        Taste {
            symbol: "grid_on"
            hervor: wurzel.raster
            name: Sprache.t("Raster", "Grid")
            kuerzel: "G"
            onGedrueckt: Einstellungen.setze("kamera.raster", !wurzel.raster)
        }
        Taste {
            visible: wurzel.bildModus
            symbol: "filter_vintage"
            hervor: wurzel.klappe === "filter" || wurzel.filter !== "keiner"
            name: Sprache.t("Filter", "Filters")
            kuerzel: "L"
            onGedrueckt: wurzel.schalteKlappe("filter")
        }
        Taste {
            visible: wurzel.modus === "video"
            symbol: wurzel.mitTon ? "mic" : "mic_off"
            hervor: wurzel.mitTon
            enabled: !wurzel.nimmtAuf
            name: wurzel.mitTon ? Sprache.t("Mit Ton", "With sound") : Sprache.t("Ohne Ton", "Without sound")
            onGedrueckt: Einstellungen.setze("kamera.ton", !wurzel.mitTon)
        }
        Taste {
            visible: geraete.videoInputs.length > 1 && !wurzel.testbild
            enabled: !wurzel.nimmtAuf
            symbol: "cameraswitch"
            name: Sprache.t("Andere Kamera", "Switch camera")
            onGedrueckt: {
                const l = geraete.videoInputs;
                const i = l.findIndex(g => String(g.id) === String(wurzel.geraet?.id));
                Einstellungen.setze("kamera.geraet", String(l[(i + 1) % l.length].id));
            }
        }
    }

    // Ein Klick daneben schließt das kleine Feld.
    MouseArea {
        anchors.fill: parent
        visible: wurzel.feld !== ""
        onClicked: wurzel.feld = ""
    }
    // ── Kleines Feld unter der Werkzeugleiste: Auflösung oder Helligkeit ──
    Rectangle {
        id: feldRahmen
        visible: wurzel.feld !== "" && wurzel.bereit
        anchors.right: parent.right
        anchors.rightMargin: 16
        y: 52
        width: 280
        height: feldInhalt.implicitHeight + 24
        radius: 16
        color: Qt.rgba(0.11, 0.11, 0.13, 0.96)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        MouseArea {
            anchors.fill: parent // Klicks im Feld nicht an den Schließer durchreichen
        }
        Column {
            id: feldInhalt
            x: 12
            y: 12
            width: parent.width - 24
            spacing: 4
            Schrift {
                text: wurzel.feld === "aufloesung" ? Sprache.t("Auflösung", "Resolution") : Sprache.t("Helligkeit", "Brightness") + "  " + (wurzel.helligkeit > 0 ? "+" : "") + Math.round(wurzel.helligkeit * 100) + " %"
                stufe: "abschnitt"
                color: Qt.rgba(1, 1, 1, 0.6)
                leftPadding: 4
                bottomPadding: 2
            }
            // Auflösung: drei Stufen, jeweils mit dem Format, das diese Kamera dafür wirklich liefert
            Repeater {
                model: wurzel.feld === "aufloesung" ? [["sparsam", "480p", Sprache.t("sparsam", "light")], ["mittel", "720p", Sprache.t("flüssig", "smooth")], ["hoch", "1080p", Sprache.t("scharf", "sharp")]] : []
                Rectangle {
                    id: stufeZeile
                    required property var modelData
                    readonly property bool an: Einstellungen.wert("kamera.aufloesung", "mittel") === modelData[0]
                    readonly property var fmt: wurzel.bestesFormat(wurzel.geraet, modelData[0])
                    width: feldInhalt.width
                    height: 44
                    radius: 10
                    color: sm.containsMouse ? Qt.rgba(1, 1, 1, 0.1) : stufeZeile.an ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData[1]
                    Accessible.checked: an
                    Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Space || e.key === Qt.Key_Return
                    Keys.onSpacePressed: sm.clicked(null)
                    Keys.onReturnPressed: sm.clicked(null)
                    Fokusring {
                        an: stufeZeile.activeFocus
                        rundung: stufeZeile.radius
                        abstand: 1
                    }
                    Symbol {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: stufeZeile.an ? "radio_button_checked" : "radio_button_unchecked"
                        groesse: 20
                        color: stufeZeile.an ? Optik.akzent : Qt.rgba(1, 1, 1, 0.6)
                    }
                    Column {
                        x: 40
                        anchors.verticalCenter: parent.verticalCenter
                        Schrift {
                            text: stufeZeile.modelData[1] + "  ·  " + stufeZeile.modelData[2]
                            font.weight: Font.DemiBold
                            color: "#ffffff"
                        }
                        Schrift {
                            text: wurzel.formatText(stufeZeile.fmt)
                            stufe: "klein"
                            font.features: { "tnum": 1 }
                            color: Qt.rgba(1, 1, 1, 0.55)
                        }
                    }
                    MouseArea {
                        id: sm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            Einstellungen.setze("kamera.aufloesung", stufeZeile.modelData[0]);
                            wurzel.feld = "";
                        }
                    }
                }
            }
            // Helligkeit: Regler von −50 bis +50, gilt für Vorschau, Fotos und Serien
            Item {
                visible: wurzel.feld === "helligkeit"
                width: feldInhalt.width
                height: 40
                Regler {
                    id: hellRegler
                    anchors.left: parent.left
                    anchors.right: hellNull.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "brightness_6"
                    name: Sprache.t("Helligkeit", "Brightness")
                    wert: (wurzel.helligkeit + 0.5)
                    schritt: 0.05
                    onBewegt: neu => Einstellungen.setze("kamera.helligkeit", Math.round((neu - 0.5) * 20) * 5)
                }
                Taste {
                    id: hellNull
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "restart_alt"
                    enabled: wurzel.helligkeit !== 0
                    name: Sprache.t("Zurücksetzen", "Reset")
                    onGedrueckt: Einstellungen.setze("kamera.helligkeit", 0)
                }
            }
            Schrift {
                visible: wurzel.feld === "helligkeit"
                width: feldInhalt.width
                leftPadding: 4
                text: Sprache.t("Gilt für Vorschau, Fotos und Serien.", "Applies to preview, photos and bursts.")
                stufe: "klein"
                wrapMode: Text.Wrap
                color: Qt.rgba(1, 1, 1, 0.55)
            }
        }
    }

    // ── Band über den Bedienelementen: Filter (mit kleiner Vorschau) oder Galerie-Streifen ──
    // Erst beim Öffnen erzeugt: geschlossen kostet es weder Speicher noch Rechenzeit.
    Loader {
        id: band
        anchors.bottom: unten.top
        anchors.bottomMargin: 4
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(parent.width - 32, item ? item.contentWidth : 0)
        height: 84
        active: wurzel.bereit && (wurzel.klappe === "streifen" || (wurzel.klappe === "filter" && wurzel.bildModus))
        sourceComponent: wurzel.klappe === "streifen" ? streifenTeil : filterTeil
    }
    Component {
        id: streifenTeil
        Item {
            readonly property real contentWidth: liste.contentWidth
            Streifen {
                id: liste
                anchors.fill: parent
                anchors.topMargin: 6
                anchors.bottomMargin: 6
                model: aufnahmen
                bilder: wurzel.bilder
                onOeffne: p => wurzel.zeige(p)
                onLoesche: p => wurzel.loesche(p)
                onAlle: Quickshell.execDetached(["orchard-app", "fotos", wurzel.fotoOrdner])
            }
        }
    }
    Component {
        id: filterTeil
        ListView {
            id: filterLeiste
            orientation: ListView.Horizontal
            spacing: 10
            interactive: contentWidth > width
            boundsBehavior: Flickable.StopAtBounds
            model: Filter.liste
            currentIndex: Filter.liste.findIndex(f => f.id === wurzel.filter)
            Component.onCompleted: positionViewAtIndex(currentIndex, ListView.Contain)
            delegate: Item {
                id: fz
                required property var modelData
                width: 84
                height: 84
                readonly property bool an: wurzel.filter === modelData.id
                Accessible.role: Accessible.RadioButton
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                Accessible.checked: an
                ClippingRectangle {
                    width: 84
                    height: 56
                    radius: 12
                    color: "#000000"
                    border.width: fz.an ? 2 : 0
                    border.color: Optik.akzent
                    ShaderEffect {
                        anchors.fill: parent
                        anchors.margins: fz.an ? 2 : 0
                        property var quelle: kameraBild
                        property real spiegeln: wurzel.spiegeln ? 1 : 0
                        property real vignette: fz.modelData.v
                        property matrix4x4 farbe: {
                            const w = Filter.werte(fz.modelData.id);
                            return Qt.matrix4x4(w[0], w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[8], w[9], w[10], w[11], w[12], w[13], w[14], w[15]);
                        }
                        property vector4d versatz: wirkung.versatz
                        fragmentShader: Qt.resolvedUrl("../../shader/kamera.frag.qsb")
                    }
                }
                Schrift {
                    y: 62
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: Sprache.t(fz.modelData.de, fz.modelData.en)
                    stufe: "klein"
                    color: fz.an ? Optik.akzent : Qt.rgba(1, 1, 1, 0.8)
                    font.weight: fz.an ? Font.Bold : Font.Normal
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.waehleFilter(fz.modelData.id)
                }
            }
        }
    }
    function waehleFilter(id) {
        filter = id;
        Einstellungen.setze("kamera.filter", id);
        filterZeigen.restart();
    }
    function naechsterFilter(schritt) {
        const l = Filter.liste;
        const i = l.findIndex(f => f.id === filter);
        waehleFilter(l[(i + schritt + l.length) % l.length].id);
    }

    // ── Unten: letzte Aufnahme, Auslöser (+ Pause), Foto/Serie/Video ──
    Item {
        id: unten
        anchors.bottom: parent.bottom
        width: parent.width
        height: 112
        visible: wurzel.bereit
        // Letzte Aufnahme → Galerie-Streifen (oder direkt öffnen)
        Item {
            id: miniatur
            x: 28
            anchors.verticalCenter: knopf.verticalCenter
            width: 52
            height: 52
            visible: wurzel.letzte !== ""
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: wurzel.mitStreifen ? Sprache.t("Letzte Aufnahmen zeigen", "Show recent captures") : Sprache.t("Letzte Aufnahme öffnen", "Open last capture")
            Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Space || e.key === Qt.Key_Return
            Keys.onSpacePressed: wurzel.miniaturGedrueckt()
            Keys.onReturnPressed: wurzel.miniaturGedrueckt()
            SequentialAnimation {
                id: pop
                NumberAnimation {
                    target: miniatur
                    property: "scale"
                    from: 0.7
                    to: 1.08
                    duration: Bewegung.effekt
                    easing.type: Easing.OutCubic
                }
                NumberAnimation {
                    target: miniatur
                    property: "scale"
                    to: 1
                    duration: Bewegung.oeffnen
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.federnd
                }
            }
            ClippingRectangle {
                anchors.fill: parent
                radius: 12
                color: Qt.rgba(1, 1, 1, 0.1)
                border.width: wurzel.klappe === "streifen" ? 2 : 1
                border.color: wurzel.klappe === "streifen" ? Optik.akzent : Qt.rgba(1, 1, 1, 0.22)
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
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.margins: 3
                    name: "videocam"
                    voll: true
                    groesse: 16
                    color: "#ffffff"
                }
            }
            Fokusring {
                an: miniatur.activeFocus
                rundung: 12
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.miniaturGedrueckt()
            }
        }
        // Auslöser
        Item {
            id: knopf
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            width: 72
            height: 72
            Accessible.role: Accessible.Button
            Accessible.name: wurzel.zaehler > 0 ? Sprache.t("Selbstauslöser abbrechen", "Cancel self-timer") : wurzel.modus === "video" ? (wurzel.nimmtAuf ? Sprache.t("Aufnahme beenden", "Stop recording") : Sprache.t("Aufnahme starten", "Start recording")) : wurzel.modus === "serie" ? Sprache.t("Serie aufnehmen", "Take burst") : Sprache.t("Foto aufnehmen", "Take photo")
            Accessible.onPressAction: wurzel.ausloesen()
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: "transparent"
                border.width: 4
                border.color: "#ffffff"
            }
            Rectangle {
                anchors.centerIn: parent
                readonly property bool eckig: wurzel.modus === "video" && wurzel.nimmtAuf
                width: eckig ? 28 : knopfMaus.pressed || wurzel.serieRest > 0 ? 50 : 58
                height: width
                radius: eckig ? 7 : width / 2
                color: wurzel.modus === "video" ? "#ff3b30" : wurzel.zaehler > 0 ? Qt.rgba(1, 1, 1, 0.55) : "#ffffff"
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
                Symbol {
                    anchors.centerIn: parent
                    visible: wurzel.zaehler > 0
                    name: "close"
                    groesse: 26
                    color: "#0b0b0d"
                }
                // Serie: die Anzahl der Bilder im Auslöser
                Schrift {
                    anchors.centerIn: parent
                    visible: wurzel.modus === "serie" && wurzel.zaehler === 0
                    text: wurzel.serieRest > 0 ? wurzel.serieRest : wurzel.serieAnzahl
                    stufe: "ueberschrift"
                    font.features: { "tnum": 1 }
                    color: "#0b0b0d"
                }
            }
            MouseArea {
                id: knopfMaus
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.ausloesen()
            }
        }
        // Pause während der Videoaufnahme
        Taste {
            visible: wurzel.nimmtAuf
            anchors.left: knopf.right
            anchors.leftMargin: 18
            anchors.verticalCenter: knopf.verticalCenter
            width: 46
            height: 46
            symbol: wurzel.pausiert ? "play_arrow" : "pause"
            hervor: wurzel.pausiert
            name: wurzel.pausiert ? Sprache.t("Fortsetzen", "Resume") : Sprache.t("Pause", "Pause")
            kuerzel: "P"
            onGedrueckt: wurzel.pause()
        }
        // Foto | Serie | Video
        Rectangle {
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.verticalCenter: knopf.verticalCenter
            width: wahlReihe.width + 8
            height: 36
            radius: 18
            color: Qt.rgba(1, 1, 1, 0.1)
            opacity: wurzel.nimmtAuf || wurzel.beschaeftigt ? 0.4 : 1
            Row {
                id: wahlReihe
                x: 4
                anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: [["foto", "Foto", "Photo", "photo_camera", "F"], ["serie", "Serie", "Burst", "burst_mode", "S"], ["video", "Video", "Video", "videocam", "V"]]
                    Rectangle {
                        id: wahl
                        required property var modelData
                        readonly property bool an: wurzel.modus === modelData[0]
                        width: (wurzel.eng ? 0 : wahlText.implicitWidth + 6) + 40
                        height: 28
                        radius: 14
                        color: an ? "#ffffff" : wm.containsMouse ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(1, 1, 1, 0.001)
                        activeFocusOnTab: true
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: Sprache.t(modelData[1], modelData[2])
                        Accessible.checked: an
                        Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Space || e.key === Qt.Key_Return
                        Keys.onSpacePressed: wurzel.setzeModus(modelData[0])
                        Keys.onReturnPressed: wurzel.setzeModus(modelData[0])
                        Fokusring {
                            an: wahl.activeFocus
                            rundung: wahl.radius
                            abstand: 2
                        }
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
                        Schrift {
                            id: wahlText
                            visible: !wurzel.eng
                            x: 34
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(wahl.modelData[1], wahl.modelData[2])
                            font.weight: Font.DemiBold
                            color: wahl.an ? "#111111" : "#ffffff"
                        }
                        MouseArea {
                            id: wm
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !wurzel.nimmtAuf && !wurzel.beschaeftigt
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.setzeModus(wahl.modelData[0])
                        }
                    }
                }
            }
        }
    }

    // Meldung (über dem Band), optional mit Knopf
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: band.active ? band.top : unten.top
        anchors.bottomMargin: 8
        visible: wurzel.meldung !== ""
        width: Math.min(parent.width - 48, mReihe.implicitWidth + 32)
        height: 38
        radius: 19
        color: Qt.rgba(0.1, 0.1, 0.12, 0.92)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.1)
        Row {
            id: mReihe
            anchors.centerIn: parent
            spacing: 12
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, wurzel.width - 120 - (mTat.visible ? mTat.width + 12 : 0))
                text: wurzel.meldung
                color: "#ffffff"
            }
            Schrift {
                id: mTat
                visible: wurzel.meldungTat !== ""
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.meldungTat
                font.weight: Font.DemiBold
                color: Optik.akzent
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -8
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const t = wurzel._tat;
                        wurzel.meldung = "";
                        if (t)
                            t();
                    }
                }
            }
        }
    }

    // Tasten: Leertaste/Enter löst aus, F/S/V wechselt den Modus, T/M/G/L/H schalten Werkzeuge
    Shortcut {
        sequences: ["Space", "Return", "Enter"]
        onActivated: wurzel.ausloesen()
    }
    Shortcut {
        sequence: "F"
        onActivated: wurzel.setzeModus("foto")
    }
    Shortcut {
        sequence: "S"
        onActivated: wurzel.setzeModus("serie")
    }
    Shortcut {
        sequence: "V"
        onActivated: wurzel.setzeModus("video")
    }
    Shortcut {
        sequence: "T"
        enabled: !wurzel.beschaeftigt
        onActivated: Einstellungen.setze("kamera.selbstausloeser", wurzel.ausloeser === 0 ? 3 : wurzel.ausloeser === 3 ? 10 : 0)
    }
    Shortcut {
        sequence: "M"
        onActivated: Einstellungen.setze("kamera.spiegeln", !wurzel.spiegeln)
    }
    Shortcut {
        sequence: "G"
        onActivated: Einstellungen.setze("kamera.raster", !wurzel.raster)
    }
    Shortcut {
        sequence: "L"
        enabled: wurzel.bereit && wurzel.bildModus
        onActivated: wurzel.schalteKlappe("filter")
    }
    Shortcut {
        sequence: "H"
        enabled: wurzel.bereit && wurzel.bildModus
        onActivated: wurzel.schalteFeld("helligkeit")
    }
    Shortcut {
        sequence: "P"
        enabled: wurzel.nimmtAuf
        onActivated: wurzel.pause()
    }
    // Pfeile wechseln den Filter, solange die Filter offen sind
    Shortcut {
        sequence: "Left"
        enabled: wurzel.klappe === "filter" && wurzel.bildModus && wurzel.bereit
        onActivated: wurzel.naechsterFilter(-1)
    }
    Shortcut {
        sequence: "Right"
        enabled: wurzel.klappe === "filter" && wurzel.bildModus && wurzel.bereit
        onActivated: wurzel.naechsterFilter(1)
    }
    Shortcut {
        sequence: "Escape"
        enabled: wurzel.zaehler > 0 || wurzel.feld !== "" || wurzel.klappe !== ""
        onActivated: {
            if (wurzel.zaehler > 0)
                wurzel.abbrechen();
            else if (wurzel.feld !== "")
                wurzel.feld = "";
            else
                wurzel.klappe = "";
        }
    }
}
