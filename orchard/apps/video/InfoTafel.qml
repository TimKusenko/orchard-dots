import QtQuick
import qs.dienste
import qs.bausteine

// Info-Tafel im Spieler (Taste I): Bild, Ton, Datei, Kapitel und wer dekodiert – Grafik (VA-API) oder Prozessor.
// Qt verrät nicht, ob die Grafik wirklich dekodiert; gezeigt wird, ob Treiber und Format es erlauben.
Rectangle {
    id: tafel

    property var quelle: null // der Spieler
    readonly property var t: quelle?.info?.technik ?? null
    readonly property var hw: quelle?.hw ?? null

    function formatName(c) {
        const n = { h264: "H.264", hevc: "H.265", vp9: "VP9", av1: "AV1", vp8: "VP8", mpeg2video: "MPEG-2", vc1: "VC-1", mpeg4: "MPEG-4", aac: "AAC", ac3: "AC-3", eac3: "E-AC-3", opus: "Opus", vorbis: "Vorbis", mp3: "MP3", flac: "FLAC", dts: "DTS", truehd: "TrueHD" }[c];
        return n ?? String(c || "").toUpperCase();
    }
    function zahl(x, stellen) {
        return Number(x).toLocaleString(Sprache.gebiet, "f", stellen);
    }
    readonly property var zeilen: {
        const s = quelle;
        if (!s)
            return [];
        const l = [];
        const b = s.info?.b ?? 0, h = s.info?.h ?? 0;
        const bild = [b > 0 ? b + "×" + h : "", t?.vcodec ? formatName(t.vcodec) : "", t?.fps > 0 ? zahl(t.fps, t.fps % 1 === 0 ? 0 : 2) + Sprache.t(" Bilder/s", " fps") : ""].filter(x => x !== "");
        l.push([Sprache.t("Bild", "Video"), bild.length > 0 ? bild.join(" · ") : Sprache.t("unbekannt", "unknown")]);
        const n = s.player.audioTracks.length;
        const ton = [t?.acodec ? formatName(t.acodec) : "", n > 0 ? s.tonName(Math.max(0, s.player.activeAudioTrack)) : "", n > 1 ? n + Sprache.t(" Tonspuren", " audio tracks") : ""].filter(x => x !== "");
        l.push([Sprache.t("Ton", "Audio"), ton.length > 0 ? ton.join(" · ") : Sprache.t("keiner", "none")]);
        if (t && t.groesse > 0)
            l.push([Sprache.t("Datei", "File"), (t.groesse >= 1e9 ? zahl(t.groesse / 1e9, 2) + " GB" : zahl(t.groesse / 1e6, 1) + " MB") + (t.rate > 0 ? " · " + zahl(t.rate / 1e6, 1) + " Mbit/s" : "")]);
        if (s.kapitel.length > 0)
            l.push([Sprache.t("Kapitel", "Chapters"), String(s.kapitel.length)]);
        if (!s.video?.pfad)
            l.push([Sprache.t("Quelle", "Source"), Sprache.t("Stream aus dem Netz", "Stream from the web")]);
        return l;
    }
    // Dekodierung: Grafik nur, wenn der Treiber dieses Format kann
    readonly property bool grafik: hw !== null && hw.nutzbar && t !== null && (hw.formate ?? []).indexOf(formatName(t.vcodec)) >= 0
    readonly property string dekodierung: hw === null ? Sprache.t("Wird geprüft …", "Checking …") : grafik ? Sprache.t("Grafik (VA-API)", "Graphics (VA-API)") : Sprache.t("Prozessor", "Processor")
    readonly property string dekodHinweis: hw === null ? "" : grafik ? hw.treiber : hw.hinweis !== "" ? hw.hinweis : t && t.vcodec ? Sprache.t("Die Grafik kann ", "The graphics can't decode ") + formatName(t.vcodec) + Sprache.t(" nicht dekodieren.", ".") : ""

    width: 300
    height: spalte.height + 28
    radius: 16
    color: Qt.rgba(0.08, 0.08, 0.1, 0.88)
    border.width: 1
    border.color: Qt.rgba(1, 1, 1, 0.12)

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: tafel.quelle?.wach()
    }
    Column {
        id: spalte
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 8
        Item {
            width: parent.width
            height: 26
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                stufe: "ueberschrift"
                text: Sprache.t("Informationen", "Information")
                color: "#ffffff"
            }
            Symbol {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                name: "close"
                groesse: 20
                color: Qt.rgba(1, 1, 1, 0.7)
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: tafel.quelle.infoOffen = false
                }
            }
        }
        Repeater {
            model: tafel.zeilen
            Column {
                required property var modelData
                width: spalte.width
                Schrift {
                    stufe: "abschnitt"
                    text: modelData[0]
                    color: Qt.rgba(1, 1, 1, 0.55)
                }
                Schrift {
                    width: parent.width
                    text: modelData[1]
                    color: "#ffffff"
                }
            }
        }
        Column {
            width: spalte.width
            Schrift {
                stufe: "abschnitt"
                text: Sprache.t("Dekodierung", "Decoding")
                color: Qt.rgba(1, 1, 1, 0.55)
            }
            Row {
                spacing: 6
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: tafel.grafik ? "memory" : "developer_board"
                    voll: tafel.grafik
                    groesse: 18
                    color: tafel.grafik ? Optik.akzent : "#ffffff"
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: tafel.dekodierung
                    color: "#ffffff"
                    font.weight: Font.DemiBold
                }
            }
            Schrift {
                visible: text !== ""
                width: parent.width
                stufe: "klein"
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                text: tafel.dekodHinweis
                color: Qt.rgba(1, 1, 1, 0.6)
            }
        }
    }
}
