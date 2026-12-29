import QtQuick
import QtMultimedia
import Quickshell
import qs.dienste
import qs.bausteine
import "zeit.js" as Zeit

// Der Spieler: Bild über das ganze Fenster, Steuerung blendet sich nach 2,5 s ohne Maus aus.
// Motor ist Qt Multimedia (FFmpeg) im selben Fenster; Untertitel zeichnet der Spieler selbst,
// damit Größe und Stil einstellbar sind (Text aus Dateien und aus der Videodatei, über orchard-video).
// video: {quelle, pfad, titel, schluessel, seite?}. ab: Startstelle in ms.
FocusScope {
    id: spieler

    property var video: null
    property real ab: 0
    property var naechstes: null // {p, n, v} oder null
    property bool bildImBild: false
    property Item pipAusgabe: null
    property bool vollbild: false
    property real linksFrei: 0 // Platz für die Fensterknöpfe oben links
    readonly property bool aktiv: video !== null
    readonly property bool spielt: mp.playbackState === MediaPlayer.PlayingState
    readonly property bool zeigt: steuerungSichtbar
    readonly property alias player: mp
    property bool steuerungSichtbar: true
    property bool _gestartet: false
    property bool ende: false
    property string meldung: ""
    property real tempo: 1
    property bool fuellen: false
    property bool wiederholen: false
    // Kapitel, Technik und Zeitleisten-Bilder (aus orchard-video info/leiste)
    readonly property var kapitel: Einstellungen.wert("video.kapitel", true) ? (info.kapitel ?? []) : []
    readonly property int kapitelJetzt: Zeit.kapitelBei(kapitel, mp.position)
    property var leistenBild: null
    property bool _leisteGefragt: false
    property var hw: null // aus orchard-video hardware, erst wenn die Info-Tafel aufgeht
    property bool infoOffen: false
    property bool hilfeOffen: false
    // Untertitel
    property var info: ({ ton: [], untertitel: [], extern: [] })
    property var cues: []
    property string utName: "" // was gerade läuft, für das Menü
    property string utKennung: "aus" // aus | datei:<pfad> | spur:<i> | bild:<i>
    property string utFehler: ""
    readonly property string utText: utKennung === "aus" ? "" : Zeit.untertitelBei(cues, mp.position + Number(Einstellungen.wert("video.untertitelVersatz", 0)))
    signal zurueck
    signal merke(string schluessel, real pos, real dauer, string titel, string seite, bool fertig)
    signal spieleNaechstes
    signal pipUmschalten
    signal vollbildUmschalten
    signal standbild(var bild)

    visible: aktiv
    focus: aktiv

    function umschalten() {
        if (!aktiv)
            return;
        if (ende) {
            ende = false;
            mp.setPosition(0);
            mp.play();
        } else if (spielt)
            mp.pause();
        else
            mp.play();
        zeichen.zeige(spielt ? "pause" : "play_arrow");
        wach();
    }
    function spring(ms) {
        if (!mp.seekable && mp.duration <= 0)
            return;
        ende = false;
        mp.setPosition(Math.max(0, Math.min(mp.duration - 500, mp.position + ms)));
        zeichen.zeige(ms < 0 ? "replay_" + Math.min(30, Math.round(-ms / 1000)) : "forward_" + Math.min(30, Math.round(ms / 1000)));
        wach();
    }
    function lautstaerke(d) {
        const v = Math.max(0, Math.min(100, Number(Einstellungen.wert("video.lautstaerke", 80)) + d));
        Einstellungen.setze("video.lautstaerke", v);
        ton.muted = false;
        zeichen.zeige(v === 0 ? "volume_off" : v < 50 ? "volume_down" : "volume_up", v + " %");
        wach();
    }
    function setzeTempo(t) {
        tempo = Math.max(0.25, Math.min(3, Math.round(t * 100) / 100));
        mp.playbackRate = tempo;
        zeichen.zeige("speed", tempo.toLocaleString(Sprache.gebiet, "f", tempo % 1 === 0 ? 0 : 2) + "×");
        wach();
    }
    function wach() {
        steuerungSichtbar = true;
        verbergen.restart();
    }
    function sichern(fertig) {
        if (video && mp.duration > 0)
            merke(video.schluessel, fertig ? mp.duration : mp.position, mp.duration, video.titel, video.seite ?? "", !!fertig);
    }
    function schliessen() {
        sichern(false);
        mp.stop();
        zurueck();
    }

    // ── Untertitel ──
    function waehleUntertitel(kennung) {
        utFehler = "";
        mp.activeSubtitleTrack = -1;
        cues = [];
        utKennung = kennung;
        if (kennung === "aus") {
            utName = "";
            return;
        }
        if (kennung.startsWith("datei:")) {
            const d = kennung.slice(6);
            const e = (info.extern ?? []).find(x => x.datei === d);
            utName = e && e.sprache ? e.sprache : d.slice(d.lastIndexOf("/") + 1);
            utRuf.rufe(["orchard-video", "untertitel", "-"], JSON.stringify({ datei: d }));
        } else if (kennung.startsWith("spur:")) {
            const i = Number(kennung.slice(5));
            utName = spurName(info.untertitel[i], i);
            utRuf.rufe(["orchard-video", "untertitel", "-"], JSON.stringify({ pfad: video.pfad, spur: i }));
        } else if (kennung.startsWith("bild:")) {
            // Bild-Untertitel (DVD, Blu-ray) zeichnet Qt selbst – ohne Größenwahl.
            const i = Number(kennung.slice(5));
            utName = spurName(info.untertitel[i], i);
            mp.activeSubtitleTrack = i;
        }
    }
    function spurName(s, i) {
        if (!s)
            return Sprache.t("Spur ", "Track ") + (i + 1);
        const teile = [s.sprache, s.titel].filter(x => x && x !== "");
        return (teile.length > 0 ? teile.join(" · ") : Sprache.t("Spur ", "Track ") + (i + 1)) + (s.erzwungen ? Sprache.t(" (nur Fremdsprache)", " (forced)") : "");
    }
    function passt(s, sprache) {
        sprache = String(sprache || "").toLowerCase().trim();
        if (sprache === "" || !s)
            return false;
        const name = String((s.sprache || "") + " " + (s.titel || "")).toLowerCase();
        return name.indexOf(sprache) >= 0 || (sprache === "de" && name.indexOf("deutsch") >= 0) || (sprache === "en" && (name.indexOf("englisch") >= 0 || name.indexOf("english") >= 0));
    }
    function automatischeUntertitel() {
        const art = Einstellungen.wert("video.untertitel", "automatisch");
        if (art === "aus")
            return;
        // Ohne eigene Wahl gilt die Sprache der Oberfläche – Untertitel in der Datei kommen so auch ohne Einstellung.
        const sprache = String(Einstellungen.wert("video.untertitelSprache", "")).trim() || (Sprache.deutsch ? "de" : "en");
        const eigene = String(Einstellungen.wert("video.untertitelSprache", "")).trim() !== "";
        const ex = info.extern ?? [];
        const sp = info.untertitel ?? [];
        let k = ex.find(e => passt(e, sprache)) ? "datei:" + ex.find(e => passt(e, sprache)).datei : "";
        if (k === "") {
            const i = sp.findIndex(s => passt(s, sprache) && !s.erzwungen);
            if (i >= 0)
                k = (sp[i].text ? "spur:" : "bild:") + i;
        }
        if (k === "") {
            const i = sp.findIndex(s => s.erzwungen);
            if (i >= 0)
                k = (sp[i].text ? "spur:" : "bild:") + i;
        }
        if (k === "" && ex.length > 0 && (!eigene || art === "immer"))
            k = "datei:" + ex[0].datei;
        if (k === "" && art === "immer" && sp.length > 0)
            k = (sp[0].text ? "spur:" : "bild:") + 0;
        if (k !== "")
            waehleUntertitel(k);
    }
    function automatischerTon() {
        const sprache = Einstellungen.wert("video.tonSprache", "");
        if (sprache === "" || mp.audioTracks.length < 2)
            return;
        const i = (info.ton ?? []).findIndex(t => passt(t, sprache));
        if (i >= 0 && i < mp.audioTracks.length)
            mp.activeAudioTrack = i;
    }
    function tonName(i) {
        const t = (info.ton ?? [])[i];
        if (t && (info.ton.length === mp.audioTracks.length)) {
            const teile = [t.sprache, t.titel, t.kanaele > 2 ? (t.kanaele === 6 ? "5.1" : t.kanaele === 8 ? "7.1" : t.kanaele + " ch") : ""].filter(x => x && x !== "");
            if (teile.length > 0)
                return teile.join(" · ");
        }
        const m = mp.audioTracks[i];
        const s = m ? m.stringValue(MediaMetaData.Language) : "";
        return s && s !== "" ? s : Sprache.t("Tonspur ", "Audio track ") + (i + 1);
    }
    function naechsterUntertitel() {
        const l = ["aus"].concat((info.extern ?? []).map(e => "datei:" + e.datei), (info.untertitel ?? []).map((s, i) => (s.text ? "spur:" : "bild:") + i));
        const i = l.indexOf(utKennung);
        waehleUntertitel(l[(i + 1) % l.length]);
        zeichen.zeige(utKennung === "aus" ? "subtitles_off" : "subtitles", utKennung === "aus" ? Sprache.t("Untertitel aus", "Subtitles off") : utName);
    }
    function naechsteTonspur() {
        const n = mp.audioTracks.length;
        if (n < 2)
            return;
        mp.activeAudioTrack = (Math.max(0, mp.activeAudioTrack) + 1) % n;
        zeichen.zeige("audiotrack", tonName(mp.activeAudioTrack));
    }
    function untertitelDatei(pfad) {
        info = Object.assign({}, info, { extern: (info.extern ?? []).concat([{ datei: pfad, titel: pfad.slice(pfad.lastIndexOf("/") + 1), sprache: "" }]) });
        waehleUntertitel("datei:" + pfad);
    }
    // Untertitel früher/später (G/H), gilt für alle Videos wie in den Einstellungen
    function versatz(d) {
        const v = Math.max(-5000, Math.min(5000, Number(Einstellungen.wert("video.untertitelVersatz", 0)) + d));
        Einstellungen.setze("video.untertitelVersatz", v);
        zeichen.zeige("schedule", (v > 0 ? "+" : "") + (v / 1000).toLocaleString(Sprache.gebiet, "f", 2) + " s");
        wach();
    }
    // ── Kapitel ──
    function kapitelSprung(richtung) {
        const z = Zeit.kapitelZiel(kapitel, mp.position, richtung);
        if (z < 0)
            return;
        ende = false;
        mp.setPosition(z);
        const i = Zeit.kapitelBei(kapitel, z);
        zeichen.zeige(richtung > 0 ? "skip_next" : "skip_previous", i >= 0 ? kapitel[i][1] : "");
        wach();
    }
    function kapitelMenue(von) {
        const l = [{ kopf: Sprache.t("Kapitel", "Chapters") }];
        kapitel.slice(0, 60).forEach((k, i) => l.push({ text: Zeit.dauer(k[0]) + "  " + k[1], haken: i === kapitelJetzt, tun: () => {
                ende = false;
                mp.setPosition(k[0]);
            } }));
        menue.zeige(von, von.width / 2, -6, l, true);
    }
    // Bild für Bild (, und .): hält an und rückt um ein Bild
    function bildSchritt(richtung) {
        if (mp.duration <= 0)
            return;
        if (spielt)
            mp.pause();
        mp.setPosition(Math.max(0, Math.min(mp.duration - 1, mp.position + richtung * Zeit.bildDauer(info.technik?.fps ?? 0))));
        wach();
    }
    function wiederholenUmschalten() {
        wiederholen = !wiederholen;
        zeichen.zeige(wiederholen ? "repeat_one" : "repeat", wiederholen ? Sprache.t("Wiederholen an", "Repeat on") : Sprache.t("Wiederholen aus", "Repeat off"));
        wach();
    }
    // Zeitleisten-Bilder erst beim ersten Überfahren der Leiste errechnen lassen
    function leisteHolen() {
        if (_leisteGefragt || !video || !video.pfad || !Einstellungen.wert("video.leistenBilder", true))
            return;
        _leisteGefragt = true;
        leisteRuf.rufe(["orchard-video", "leiste", "-"], JSON.stringify({ pfad: video.pfad, dauer: Math.round(mp.duration) }));
    }
    function infoUmschalten() {
        infoOffen = !infoOffen;
        hilfeOffen = false;
        if (infoOffen && hw === null && !hwRuf.laeuft)
            hwRuf.rufe(["orchard-video", "hardware", "-"], "{}");
        wach();
    }

    onVideoChanged: {
        _gestartet = false;
        ende = false;
        meldung = "";
        info = { ton: [], untertitel: [], extern: [] };
        cues = [];
        utKennung = "aus";
        utName = "";
        fuellen = false;
        leistenBild = null;
        _leisteGefragt = false;
        leisteRuf.abbrechen();
        mp.playbackRate = tempo;
        if (video) {
            mp.source = video.quelle;
            mp.play();
            if (video.pfad)
                infoRuf.rufe(["orchard-video", "info", "-"], JSON.stringify({ pfad: video.pfad }));
            wach();
            forceActiveFocus();
        } else
            mp.source = "";
    }
    Component.onDestruction: sichern(false)

    MediaPlayer {
        id: mp
        loops: spieler.wiederholen ? MediaPlayer.Infinite : 1
        videoOutput: spieler.bildImBild && spieler.pipAusgabe ? spieler.pipAusgabe : bild
        audioOutput: AudioOutput {
            id: ton
            // Das Ohr hört logarithmisch: der Regler in der Mitte klingt wie halb so laut.
            volume: Math.pow(Number(Einstellungen.wert("video.lautstaerke", 80)) / 100, 2)
        }
        onMediaStatusChanged: {
            if ((mediaStatus === MediaPlayer.LoadedMedia || mediaStatus === MediaPlayer.BufferedMedia) && !spieler._gestartet) {
                spieler._gestartet = true;
                if (spieler.ab > 0 && seekable) {
                    setPosition(spieler.ab);
                    weiterHinweis.zeige(spieler.ab);
                }
                spieler.automatischerTon();
            } else if (mediaStatus === MediaPlayer.EndOfMedia) {
                spieler.sichern(true);
                spieler.ende = true;
                spieler.steuerungSichtbar = true;
                if (spieler.naechstes && Einstellungen.wert("video.weiter", true))
                    weiterZaehler.start();
            }
        }
        onErrorOccurred: (fehler, text) => {
            spieler.meldung = text !== "" ? text : Sprache.t("Dieses Video lässt sich nicht abspielen.", "This video can't be played.");
        }
        // Beim Anhalten merken; nach stop() steht die Stelle schon wieder auf 0.
        onPlaybackStateChanged: if (playbackState === MediaPlayer.PausedState)
            spieler.sichern(false)
    }
    Ruf {
        id: infoRuf
        onZeile: o => {
            spieler.info = o;
            spieler.automatischeUntertitel();
            spieler.automatischerTon();
        }
    }
    Ruf {
        id: leisteRuf
        onZeile: o => {
            if (o.leiste)
                spieler.leistenBild = o;
        }
    }
    Ruf {
        id: hwRuf
        onZeile: o => spieler.hw = o
    }
    Ruf {
        id: utRuf
        onZeile: o => spieler.cues = o.cues ?? []
        onFertig: (code, m) => {
            if (code !== 0) {
                spieler.utFehler = m;
                spieler.utKennung = "aus";
                spieler.utName = "";
            }
        }
    }
    // Merkt sich die Stelle, falls das Fenster unerwartet zugeht.
    Timer {
        interval: 10000
        repeat: true
        running: spieler.spielt
        onTriggered: spieler.sichern(false)
    }
    Timer {
        id: verbergen
        interval: 2500
        onTriggered: if (spieler.spielt && !menue.offen && !steuerMaus.containsMouse && !kopfMaus.containsMouse)
            spieler.steuerungSichtbar = false
    }
    onSpieltChanged: {
        if (!spielt)
            steuerungSichtbar = true;
        else
            verbergen.restart();
    }

    Rectangle {
        anchors.fill: parent
        color: "#000000"
    }
    // Vorschaubild, solange noch kein Bild da ist, und am Ende (statt Schwarz)
    Image {
        anchors.fill: parent
        visible: !spieler.bildImBild && (spieler.ende || mp.mediaStatus === MediaPlayer.LoadingMedia) && (spieler.video?.bild ?? "") !== ""
        source: visible ? "file://" + spieler.video.bild.split("/").map(encodeURIComponent).join("/") : ""
        sourceSize: Qt.size(480, 270)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        cache: false
        opacity: spieler.ende ? 0.45 : 1
    }
    VideoOutput {
        id: bild
        visible: !spieler.ende
        anchors.fill: parent
        fillMode: spieler.fuellen ? VideoOutput.PreserveAspectCrop : VideoOutput.PreserveAspectFit
    }
    // Bild-im-Bild: hier nur ein ruhiger Hinweis
    Column {
        anchors.centerIn: parent
        visible: spieler.bildImBild
        spacing: 14
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "picture_in_picture_alt"
            groesse: 56
            color: Qt.rgba(1, 1, 1, 0.5)
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Läuft im Bild-im-Bild", "Playing in picture in picture")
            color: Qt.rgba(1, 1, 1, 0.7)
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 2
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "open_in_full"
            text: Sprache.t("Zurückholen", "Bring back")
            onGedrueckt: spieler.pipUmschalten()
        }
    }

    // Maus über dem Bild: Steuerung zeigen, Klick = Pause, Doppelklick = Vollbild.
    MouseArea {
        id: flaechenMaus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: spieler.steuerungSichtbar || !spieler.spielt ? Qt.ArrowCursor : Qt.BlankCursor
        onPositionChanged: spieler.wach()
        onClicked: e => {
            if (e.button === Qt.RightButton)
                spieler.zeigeMenue(flaechenMaus, e.x, e.y);
            else
                klickTakt.restart();
        }
        onDoubleClicked: e => {
            if (e.button !== Qt.LeftButton)
                return;
            klickTakt.stop();
            spieler.vollbildUmschalten();
        }
        onWheel: e => spieler.lautstaerke(e.angleDelta.y > 0 ? 5 : -5)
    }
    // Ein einfacher Klick wartet kurz, ob ein Doppelklick daraus wird – sonst stockt das Bild beim Vollbild.
    Timer {
        id: klickTakt
        interval: 220
        onTriggered: spieler.umschalten()
    }

    // ── Untertitel ──
    Item {
        id: utFlaeche
        anchors.fill: parent
        anchors.bottomMargin: spieler.steuerungSichtbar ? steuerung.height + 8 : Math.max(24, parent.height * 0.06)
        Behavior on anchors.bottomMargin {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        readonly property int groesse: Math.round(Math.max(14, Math.min(64, spieler.height * 0.042)) * Number(Einstellungen.wert("video.untertitelGroesse", 100)) / 100)
        readonly property bool kasten: Einstellungen.wert("video.untertitelStil", "kasten") === "kasten"
        Rectangle {
            visible: utFlaeche.kasten && utZeile.text !== ""
            anchors.centerIn: utZeile
            width: utZeile.paintedWidth + utFlaeche.groesse
            height: utZeile.paintedHeight + utFlaeche.groesse * 0.35
            radius: Math.min(10, utFlaeche.groesse * 0.3)
            color: Qt.rgba(0, 0, 0, 0.62)
        }
        Text {
            id: utZeile
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            width: parent.width * 0.86
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            textFormat: Text.StyledText
            text: spieler.utText
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: utFlaeche.groesse
            font.weight: Font.DemiBold
            style: utFlaeche.kasten ? Text.Normal : Text.Outline
            styleColor: "#000000"
            lineHeight: 1.08
        }
    }

    // ── Großes Zeichen in der Mitte (Pause, Spulen, Lautstärke …) ──
    Item {
        id: zeichen
        anchors.centerIn: parent
        width: 96
        height: 96
        opacity: 0
        property string symbol: "play_arrow"
        property string text: ""
        function zeige(s, t) {
            symbol = s;
            text = t ?? "";
            blitz.restart();
        }
        Rectangle {
            anchors.fill: parent
            radius: 48
            color: Qt.rgba(0, 0, 0, 0.5)
        }
        Symbol {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: zeichen.text !== "" ? -8 : 0
            name: zeichen.symbol
            voll: true
            groesse: zeichen.text !== "" ? 36 : 48
            color: "#ffffff"
        }
        Text {
            visible: zeichen.text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            width: 160
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            text: zeichen.text
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.weight: Font.DemiBold
        }
        SequentialAnimation {
            id: blitz
            NumberAnimation {
                target: zeichen
                property: "opacity"
                to: 1
                duration: Bewegung.an ? 90 : 0
            }
            NumberAnimation {
                target: zeichen
                property: "scale"
                from: 0.9
                to: 1
                duration: Bewegung.an ? 120 : 0
            }
            PauseAnimation {
                duration: 450
            }
            NumberAnimation {
                target: zeichen
                property: "opacity"
                to: 0
                duration: Bewegung.an ? 260 : 0
            }
        }
    }

    // Lädt oder puffert
    Symbol {
        anchors.centerIn: parent
        visible: !spieler.bildImBild && spieler.meldung === "" && (mp.mediaStatus === MediaPlayer.LoadingMedia || mp.mediaStatus === MediaPlayer.BufferingMedia || mp.mediaStatus === MediaPlayer.StalledMedia)
        name: "progress_activity"
        groesse: 48
        color: Qt.rgba(1, 1, 1, 0.85)
        RotationAnimation on rotation {
            running: parent.visible
            from: 0
            to: 360
            duration: 900
            loops: Animation.Infinite
        }
    }

    // Fehler
    Column {
        anchors.centerIn: parent
        visible: spieler.meldung !== ""
        width: Math.min(420, parent.width - 48)
        spacing: 12
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "error"
            groesse: 48
            color: "#ff8a80"
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: Sprache.t("Das Video lässt sich hier nicht abspielen.", "The video can't be played here.")
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 3
            font.weight: Font.Bold
        }
        Text {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            text: spieler.meldung
            color: Qt.rgba(1, 1, 1, 0.7)
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Knopf {
                symbol: "open_in_new"
                aktiv: true
                text: Sprache.t("Mit mpv abspielen", "Play with mpv")
                onGedrueckt: {
                    Quickshell.execDetached(["mpv", "--force-window=yes", "--", spieler.video.seite || spieler.video.quelle]);
                    spieler.schliessen();
                }
            }
            Knopf {
                text: Sprache.t("Zurück", "Back")
                onGedrueckt: spieler.schliessen()
            }
        }
    }

    // ── Kopf: Zurück und Titel ──
    Rectangle {
        id: kopf
        width: parent.width
        height: 96
        opacity: spieler.steuerungSichtbar ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt * 1.5
            }
        }
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.6)
            }
            GradientStop {
                position: 1
                color: "transparent"
            }
        }
        MouseArea {
            id: kopfMaus
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: spieler.wach()
        }
        Row {
            x: Math.max(16, spieler.linksFrei)
            y: 10
            spacing: 10
            Taste {
                symbol: "arrow_back"
                onGedrueckt: spieler.schliessen()
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(100, spieler.width - Math.max(16, spieler.linksFrei) - 120)
                Schrift {
                    width: parent.width
                    stufe: "ueberschrift"
                    font.weight: Font.Bold
                    text: spieler.video?.titel ?? ""
                    color: "#ffffff"
                }
                Schrift {
                    width: parent.width
                    stufe: "klein"
                    visible: text !== ""
                    text: [spieler.kapitelJetzt >= 0 ? spieler.kapitel[spieler.kapitelJetzt][1] : "", spieler.video?.pfad ? "" : Sprache.t("Stream", "Stream"), spieler.utName !== "" ? Sprache.t("Untertitel: ", "Subtitles: ") + spieler.utName : "", spieler.tempo !== 1 ? spieler.zahl(spieler.tempo) + "×" : "", spieler.wiederholen ? Sprache.t("Wiederholen", "Repeat") : ""].filter(x => x !== "").join(" · ")
                    color: Qt.rgba(1, 1, 1, 0.7)
                }
            }
        }
    }

    // „Weiter bei 12:34 · Von vorn“
    Rectangle {
        id: weiterHinweis
        property real stelle: 0
        function zeige(ms) {
            stelle = ms;
            opacity = 1;
            weg.restart();
        }
        anchors.left: parent.left
        anchors.bottom: steuerung.top
        anchors.leftMargin: 24
        anchors.bottomMargin: 4
        width: hinweisReihe.width + 28
        height: 42
        radius: 21
        color: Qt.rgba(0.08, 0.08, 0.1, 0.82)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        opacity: 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt * 1.5
            }
        }
        Timer {
            id: weg
            interval: 7000
            onTriggered: weiterHinweis.opacity = 0
        }
        Row {
            id: hinweisReihe
            anchors.centerIn: parent
            spacing: 12
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Weiter bei ", "Resumed at ") + Zeit.dauer(weiterHinweis.stelle)
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: vonVorn.implicitWidth + 20
                height: 28
                radius: 14
                color: vornMaus.containsMouse ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.18)
                Text {
                    id: vonVorn
                    anchors.centerIn: parent
                    text: Sprache.t("Von vorn", "Start over")
                    color: "#ffffff"
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    font.weight: Font.DemiBold
                }
                MouseArea {
                    id: vornMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        mp.setPosition(0);
                        weiterHinweis.opacity = 0;
                    }
                }
            }
        }
    }

    // „Als Nächstes“ am Ende, mit Zähler
    Rectangle {
        id: naechsteKarte
        visible: spieler.ende && spieler.naechstes !== null
        anchors.right: parent.right
        anchors.bottom: steuerung.top
        anchors.margins: 24
        width: 400
        height: 112
        radius: 18
        color: Qt.rgba(0.08, 0.08, 0.1, 0.88)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        Kachel {
            x: 12
            y: 12
            width: 156
            titel: ""
            bild: spieler.naechstes?.v ?? ""
            dauer: spieler.naechstes?.d ?? 0
            onOeffnen: spieler.spieleNaechstes()
        }
        Column {
            x: 180
            y: 14
            width: parent.width - 192
            spacing: 4
            Text {
                text: weiterZaehler.running ? Sprache.t("Als Nächstes in ", "Up next in ") + weiterZaehler.rest + " s" : Sprache.t("Als Nächstes", "Up next")
                color: Qt.rgba(1, 1, 1, 0.65)
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
            }
            Text {
                width: parent.width
                text: spieler.naechstes?.n ?? ""
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.Wrap
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
                font.weight: Font.DemiBold
            }
            Row {
                spacing: 6
                Knopf {
                    height: 30
                    aktiv: true
                    symbol: "play_arrow"
                    text: Sprache.t("Abspielen", "Play")
                    onGedrueckt: spieler.spieleNaechstes()
                }
                Knopf {
                    height: 30
                    visible: weiterZaehler.running
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: weiterZaehler.stop()
                }
            }
        }
    }
    Timer {
        id: weiterZaehler
        property int rest: 8
        interval: 1000
        repeat: true
        onRunningChanged: if (running)
            rest = 8
        onTriggered: {
            rest -= 1;
            if (rest <= 0) {
                stop();
                spieler.spieleNaechstes();
            }
        }
    }

    // ── Steuerung unten ──
    Item {
        id: steuerung
        z: 2 // die Blase der Zeitleiste liegt über den Untertiteln
        anchors.bottom: parent.bottom
        width: parent.width
        height: 116
        opacity: spieler.steuerungSichtbar ? 1 : 0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt * 1.5
            }
        }
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: -40
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, 0.72)
                }
            }
        }
        MouseArea {
            id: steuerMaus
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: spieler.wach()
        }
        Zeitleiste {
            id: leiste
            x: 24
            y: 18
            width: parent.width - 48
            position: mp.position
            dauer: mp.duration
            puffer: spieler.video && !spieler.video.pfad ? mp.bufferProgress * 0.1 : 0
            kapitel: spieler.kapitel
            leiste: spieler.leistenBild
            onUeberChanged: if (ueber)
                spieler.leisteHolen()
            onSpringe: ms => {
                spieler.ende = false;
                weiterZaehler.stop();
                mp.setPosition(ms);
                spieler.wach();
            }
        }
        Text {
            anchors.left: leiste.left
            anchors.top: leiste.bottom
            anchors.topMargin: 2
            text: Zeit.dauer(mp.position)
            color: Qt.rgba(1, 1, 1, 0.8)
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.features: { "tnum": 1 }
        }
        Text {
            anchors.right: leiste.right
            anchors.top: leiste.bottom
            anchors.topMargin: 2
            text: mp.duration > 0 ? "−" + Zeit.dauer(mp.duration - mp.position) : (spieler.video && !spieler.video.pfad ? Sprache.t("Live", "Live") : "")
            color: Qt.rgba(1, 1, 1, 0.8)
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.features: { "tnum": 1 }
        }
        // Links: Lautstärke
        Row {
            anchors.left: parent.left
            anchors.leftMargin: 18
            anchors.verticalCenter: mitte.verticalCenter
            spacing: 4
            Taste {
                symbol: ton.muted || Number(Einstellungen.wert("video.lautstaerke", 80)) === 0 ? "volume_off" : Number(Einstellungen.wert("video.lautstaerke", 80)) < 50 ? "volume_down" : "volume_up"
                name: Sprache.t("Ton aus/an (M)", "Mute (M)")
                onGedrueckt: ton.muted = !ton.muted
            }
            Item {
                width: 96
                height: 40
                visible: spieler.width > 640
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Qt.rgba(1, 1, 1, 0.25)
                    Rectangle {
                        width: parent.width * (ton.muted ? 0 : Number(Einstellungen.wert("video.lautstaerke", 80)) / 100)
                        height: parent.height
                        radius: 2
                        color: "#ffffff"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function setze(x) {
                        ton.muted = false;
                        Einstellungen.setze("video.lautstaerke", Math.round(Math.max(0, Math.min(1, x / width)) * 100));
                    }
                    onPressed: e => setze(e.x)
                    onPositionChanged: e => setze(e.x)
                }
            }
        }
        // Mitte: Zurück, Abspielen, Vor
        Row {
            id: mitte
            anchors.horizontalCenter: parent.horizontalCenter
            y: 50
            spacing: 14
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                readonly property int s: Number(Einstellungen.wert("video.sprung", 10))
                symbol: [5, 10, 30].indexOf(s) >= 0 ? "replay_" + s : "replay"
                name: Sprache.t(s + " Sekunden zurück (J)", "Back " + s + " seconds (J)")
                onGedrueckt: spieler.spring(-Number(Einstellungen.wert("video.sprung", 10)) * 1000)
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                gross: true
                symbol: spieler.ende ? "replay" : spieler.spielt ? "pause" : "play_arrow"
                name: spieler.spielt ? Sprache.t("Pause (Leertaste)", "Pause (Space)") : Sprache.t("Abspielen (Leertaste)", "Play (Space)")
                onGedrueckt: spieler.umschalten()
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                readonly property int s: Number(Einstellungen.wert("video.sprung", 10))
                symbol: [5, 10, 30].indexOf(s) >= 0 ? "forward_" + s : "fast_forward"
                name: Sprache.t(s + " Sekunden vor (L)", "Forward " + s + " seconds (L)")
                onGedrueckt: spieler.spring(Number(Einstellungen.wert("video.sprung", 10)) * 1000)
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: spieler.naechstes !== null
                symbol: "skip_next"
                name: Sprache.t("Nächstes Video (N)", "Next video (N)")
                onGedrueckt: spieler.spieleNaechstes()
            }
        }
        // Rechts: Tempo, Untertitel, Ton, Bild-im-Bild, Vollbild
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 18
            anchors.verticalCenter: mitte.verticalCenter
            spacing: 4
            Taste {
                id: kapitelTaste
                visible: spieler.kapitel.length > 1
                symbol: "format_list_bulleted"
                name: Sprache.t("Kapitel (Bild↑/Bild↓)", "Chapters (Page Up/Down)")
                onGedrueckt: spieler.kapitelMenue(kapitelTaste)
            }
            Taste {
                id: tempoTaste
                text: spieler.tempo.toLocaleString(Sprache.gebiet, "f", 2).replace(/[,.]?0+$/, "") + "×"
                name: Sprache.t("Tempo", "Speed")
                onGedrueckt: spieler.tempoMenue(tempoTaste)
            }
            Taste {
                id: utTaste
                symbol: spieler.utKennung === "aus" ? "subtitles_off" : "subtitles"
                hervor: spieler.utKennung !== "aus"
                name: Sprache.t("Untertitel (C)", "Subtitles (C)")
                onGedrueckt: spieler.untertitelMenue(utTaste)
            }
            Taste {
                id: tonTaste
                visible: mp.audioTracks.length > 1
                symbol: "audiotrack"
                name: Sprache.t("Tonspur (A)", "Audio track (A)")
                onGedrueckt: spieler.tonMenue(tonTaste)
            }
            Taste {
                symbol: "picture_in_picture_alt"
                hervor: spieler.bildImBild
                name: Sprache.t("Bild im Bild (P)", "Picture in picture (P)")
                onGedrueckt: spieler.pipUmschalten()
            }
            Taste {
                symbol: spieler.vollbild ? "fullscreen_exit" : "fullscreen"
                name: Sprache.t("Vollbild (F)", "Full screen (F)")
                onGedrueckt: spieler.vollbildUmschalten()
            }
        }
    }

    // ── Menüs ──
    function zahl(t) {
        return t.toLocaleString(Sprache.gebiet, "f", 2).replace(/[,.]?0+$/, "");
    }
    function tempoMenue(von) {
        const l = [{ kopf: Sprache.t("Tempo", "Speed") }];
        for (const t of [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2])
            l.push({ text: t === 1 ? Sprache.t("Normal", "Normal") : zahl(t) + "×", haken: Math.abs(spieler.tempo - t) < 0.01, tun: () => spieler.setzeTempo(t) });
        menue.zeige(von, von.width / 2, -6, l, true);
    }
    function untertitelMenue(von) {
        const l = [{ kopf: Sprache.t("Untertitel", "Subtitles") }, { text: Sprache.t("Aus", "Off"), haken: utKennung === "aus", tun: () => waehleUntertitel("aus") }];
        for (const e of info.extern ?? [])
            l.push({ text: (e.sprache || e.titel) + Sprache.t(" · Datei", " · file"), haken: utKennung === "datei:" + e.datei, tun: () => waehleUntertitel("datei:" + e.datei) });
        (info.untertitel ?? []).forEach((s, i) => {
            const k = (s.text ? "spur:" : "bild:") + i;
            l.push({ text: spurName(s, i), haken: utKennung === k, tun: () => waehleUntertitel(k) });
        });
        if (l.length === 2)
            l.push({ text: Sprache.t("Keine gefunden – Datei hineinziehen", "None found – drop a file here"), aus: false, tun: () => {} });
        if (utFehler !== "")
            l.push({ kopf: utFehler });
        l.push(null);
        const g = Number(Einstellungen.wert("video.untertitelGroesse", 100));
        l.push({ symbol: "text_decrease", text: Sprache.t("Kleiner", "Smaller") + " (" + g + " %)", tun: () => Einstellungen.setze("video.untertitelGroesse", Math.max(50, g - 10)) });
        l.push({ symbol: "text_increase", text: Sprache.t("Größer", "Larger"), tun: () => Einstellungen.setze("video.untertitelGroesse", Math.min(250, g + 10)) });
        const v = Number(Einstellungen.wert("video.untertitelVersatz", 0));
        l.push({ symbol: "fast_rewind", text: Sprache.t("Früher (G)", "Earlier (G)") + "  " + (v > 0 ? "+" : "") + (v / 1000).toLocaleString(Sprache.gebiet, "f", 2) + " s", tun: () => versatz(-250) });
        l.push({ symbol: "fast_forward", text: Sprache.t("Später (H)", "Later (H)"), tun: () => versatz(250) });
        const kasten = Einstellungen.wert("video.untertitelStil", "kasten") === "kasten";
        l.push({ symbol: kasten ? "format_color_text" : "rectangle", text: kasten ? Sprache.t("Mit Rand statt Kasten", "Outline instead of box") : Sprache.t("Mit Kasten statt Rand", "Box instead of outline"), tun: () => Einstellungen.setze("video.untertitelStil", kasten ? "rand" : "kasten") });
        menue.zeige(von, von.width / 2, -6, l, true);
    }
    function tonMenue(von) {
        const l = [{ kopf: Sprache.t("Tonspur", "Audio track") }];
        for (let i = 0; i < mp.audioTracks.length; i++) {
            const k = i;
            l.push({ text: tonName(k), haken: mp.activeAudioTrack === k, tun: () => mp.activeAudioTrack = k });
        }
        menue.zeige(von, von.width / 2, -6, l, true);
    }
    function zeigeMenue(von, x, y) {
        menue.zeige(von, x, y, [
            { symbol: spielt ? "pause" : "play_arrow", text: spielt ? Sprache.t("Pause", "Pause") : Sprache.t("Abspielen", "Play"), tun: umschalten },
            { symbol: "fit_screen", text: fuellen ? Sprache.t("Ganzes Bild zeigen", "Fit to window") : Sprache.t("Fenster füllen", "Fill window"), tun: () => fuellen = !fuellen },
            { symbol: "photo_camera", text: Sprache.t("Standbild sichern (S)", "Save still (S)"), tun: () => standbildSichern() },
            { symbol: "repeat", haken: wiederholen, text: Sprache.t("Wiederholen (R)", "Repeat (R)"), tun: () => wiederholenUmschalten() },
            null,
            { symbol: "info", text: Sprache.t("Informationen (I)", "Information (I)"), tun: () => infoUmschalten() },
            { symbol: "keyboard", text: Sprache.t("Tastenkürzel (?)", "Keyboard shortcuts (?)"), tun: () => {
                    hilfeOffen = true;
                    infoOffen = false;
                } },
            null,
            { symbol: "picture_in_picture_alt", text: Sprache.t("Bild im Bild", "Picture in picture"), tun: () => pipUmschalten() },
            { symbol: vollbild ? "fullscreen_exit" : "fullscreen", text: vollbild ? Sprache.t("Vollbild beenden", "Exit full screen") : Sprache.t("Vollbild", "Full screen"), tun: () => vollbildUmschalten() },
            null,
            { symbol: "open_in_new", text: Sprache.t("In mpv öffnen", "Open in mpv"), tun: () => {
                    Quickshell.execDetached(["mpv", "--force-window=yes", "--start=" + Math.floor(mp.position / 1000), "--", video.seite || video.quelle]);
                    mp.pause();
                } },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), aus: !video?.pfad, tun: () => Quickshell.execDetached(["orchard-app", "dateien", video.pfad]) }
        ], false);
    }
    function standbildSichern() {
        bild.grabToImage(r => spieler.standbild(r));
        zeichen.zeige("photo_camera", Sprache.t("Standbild gesichert", "Still saved"));
    }
    // ── Info-Tafel (I) und Tastenübersicht (?) – nur geladen, solange sie offen sind ──
    Loader {
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.topMargin: 64
        anchors.rightMargin: 20
        active: spieler.infoOffen && spieler.aktiv
        sourceComponent: InfoTafel {
            quelle: spieler
        }
    }
    Loader {
        anchors.fill: parent
        active: spieler.hilfeOffen && spieler.aktiv
        z: 60
        sourceComponent: Tastenhilfe {
            onZu: spieler.hilfeOffen = false
        }
    }
    Menue {
        id: menue
    }

    // ── Tasten ──
    readonly property bool tasten: aktiv && !menue.offen && !bildImBild && !hilfeOffen
    Shortcut {
        sequences: ["Space", "K", "Media Play"]
        enabled: spieler.tasten
        onActivated: spieler.umschalten()
    }
    Shortcut {
        sequence: "Left"
        enabled: spieler.tasten
        onActivated: spieler.spring(-5000)
    }
    Shortcut {
        sequence: "Right"
        enabled: spieler.tasten
        onActivated: spieler.spring(5000)
    }
    Shortcut {
        sequence: "J"
        enabled: spieler.tasten
        onActivated: spieler.spring(-Number(Einstellungen.wert("video.sprung", 10)) * 1000)
    }
    Shortcut {
        sequence: "L"
        enabled: spieler.tasten
        onActivated: spieler.spring(Number(Einstellungen.wert("video.sprung", 10)) * 1000)
    }
    Shortcut {
        sequence: "Up"
        enabled: spieler.tasten
        onActivated: spieler.lautstaerke(5)
    }
    Shortcut {
        sequence: "Down"
        enabled: spieler.tasten
        onActivated: spieler.lautstaerke(-5)
    }
    Shortcut {
        sequence: "M"
        enabled: spieler.tasten
        onActivated: {
            ton.muted = !ton.muted;
            zeichen.zeige(ton.muted ? "volume_off" : "volume_up");
        }
    }
    Shortcut {
        sequence: "F"
        enabled: spieler.tasten
        onActivated: spieler.vollbildUmschalten()
    }
    Shortcut {
        sequence: "P"
        enabled: spieler.aktiv
        onActivated: spieler.pipUmschalten()
    }
    Shortcut {
        sequence: "C"
        enabled: spieler.tasten
        onActivated: spieler.naechsterUntertitel()
    }
    Shortcut {
        sequence: "A"
        enabled: spieler.tasten
        onActivated: spieler.naechsteTonspur()
    }
    Shortcut {
        sequence: "S"
        enabled: spieler.tasten
        onActivated: spieler.standbildSichern()
    }
    Shortcut {
        sequence: "N"
        enabled: spieler.tasten && spieler.naechstes !== null
        onActivated: spieler.spieleNaechstes()
    }
    Shortcut {
        sequence: "]"
        enabled: spieler.tasten
        onActivated: spieler.setzeTempo(spieler.tempo + 0.25)
    }
    Shortcut {
        sequence: "["
        enabled: spieler.tasten
        onActivated: spieler.setzeTempo(spieler.tempo - 0.25)
    }
    Shortcut {
        sequences: ["=", "Backspace"]
        enabled: spieler.tasten
        onActivated: spieler.setzeTempo(1)
    }
    Shortcut {
        sequence: "Home"
        enabled: spieler.tasten
        onActivated: mp.setPosition(0)
    }
    Shortcut {
        sequence: "Escape"
        enabled: spieler.tasten
        onActivated: {
            if (spieler.infoOffen)
                spieler.infoOffen = false;
            else if (spieler.vollbild)
                spieler.vollbildUmschalten();
            else
                spieler.schliessen();
        }
    }
    Shortcut {
        sequences: ["Page Down", "Shift+Right"]
        enabled: spieler.tasten && spieler.kapitel.length > 0
        onActivated: spieler.kapitelSprung(1)
    }
    Shortcut {
        sequences: ["Page Up", "Shift+Left"]
        enabled: spieler.tasten && spieler.kapitel.length > 0
        onActivated: spieler.kapitelSprung(-1)
    }
    Shortcut {
        sequence: "."
        enabled: spieler.tasten
        onActivated: spieler.bildSchritt(1)
    }
    Shortcut {
        sequence: ","
        enabled: spieler.tasten
        onActivated: spieler.bildSchritt(-1)
    }
    Shortcut {
        sequence: "G"
        enabled: spieler.tasten
        onActivated: spieler.versatz(-250)
    }
    Shortcut {
        sequence: "H"
        enabled: spieler.tasten
        onActivated: spieler.versatz(250)
    }
    Shortcut {
        sequence: "R"
        enabled: spieler.tasten
        onActivated: spieler.wiederholenUmschalten()
    }
    Shortcut {
        sequence: "I"
        enabled: spieler.tasten
        onActivated: spieler.infoUmschalten()
    }
    Shortcut {
        sequences: ["?", "F1"]
        enabled: spieler.aktiv && !menue.offen && !spieler.bildImBild
        onActivated: {
            spieler.hilfeOffen = !spieler.hilfeOffen;
            spieler.infoOffen = false;
        }
    }
    Shortcut {
        sequence: "Escape"
        enabled: spieler.hilfeOffen
        onActivated: spieler.hilfeOffen = false
    }
    Shortcut {
        sequence: "End"
        enabled: spieler.tasten && mp.duration > 0
        onActivated: mp.setPosition(Math.max(0, mp.duration - 1000))
    }
    // 0 … 9: an diese Stelle (0 %, 10 %, … 90 %)
    Repeater {
        model: 10
        Item {
            required property int index
            Shortcut {
                sequence: String(parent.index)
                enabled: spieler.tasten && mp.duration > 0
                onActivated: mp.setPosition(mp.duration * parent.index / 10)
            }
        }
    }

    // Runder, flacher Knopf auf dem Bild (immer weiß, wie in jedem Spieler)
    component Taste: Item {
        id: taste
        property string symbol: ""
        property string text: ""
        property string name: ""
        property bool gross: false
        property bool hervor: false
        signal gedrueckt
        width: text !== "" ? Math.max(44, beschriftung.implicitWidth + 22) : gross ? 60 : 42
        height: gross ? 60 : 42
        Accessible.role: Accessible.Button
        Accessible.name: name
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: tastenMaus.pressed ? Qt.rgba(1, 1, 1, 0.28) : tastenMaus.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : taste.gross ? Qt.rgba(1, 1, 1, 0.1) : "transparent"
            Behavior on color {
                ColorAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
        scale: tastenMaus.pressed && Bewegung.federn ? 0.92 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Symbol {
            visible: taste.text === ""
            anchors.centerIn: parent
            name: taste.symbol
            voll: true
            groesse: taste.gross ? 38 : 24
            color: taste.hervor ? Optik.akzent : "#ffffff"
        }
        Text {
            id: beschriftung
            visible: taste.text !== ""
            anchors.centerIn: parent
            text: taste.text
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            font.weight: Font.Bold
        }
        // Name beim Überfahren
        Rectangle {
            visible: tastenMaus.containsMouse && taste.name !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.top
            anchors.bottomMargin: 6
            width: hilfe.implicitWidth + 16
            height: 26
            radius: 8
            color: Qt.rgba(0, 0, 0, 0.78)
            Text {
                id: hilfe
                anchors.centerIn: parent
                text: taste.name
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
            }
        }
        MouseArea {
            id: tastenMaus
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                Klang.spiele("klick");
                taste.gedrueckt();
            }
            onPositionChanged: spieler.wach()
        }
    }
}
