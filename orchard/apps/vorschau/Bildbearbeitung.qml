import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../fotos" as F
import "werkzeug.js" as Werkzeug

// Ein Bild ansehen und bearbeiten: drehen, spiegeln, zuschneiden, Größe ändern, Format umwandeln und darauf
// zeichnen (Pfeile, Formen, Text, Unkenntlich machen). Gemeinsam für Vorschau und Bildschirmaufnahme.
// Gespeichert wird, indem dieselbe Zusammenstellung unsichtbar in voller Größe aufgenommen wird (grabToImage);
// orchard-vorschau bild schreibt danach das gewünschte Format (als Kopie oder über das Original).
FocusScope {
    id: wurzel

    property string pfad: ""
    property string werkzeug: "auswahl"
    property var anmerkungen: []
    property int gewaehlt: -1
    property int drehen: 0
    property bool spiegeln: false
    property rect schnitt: Qt.rect(0, 0, 1, 1)
    property int zielB: 0 // 0 = Originalgröße
    property real zoom: 1
    property color farbe: Einstellungen.wert("vorschau.stiftFarbe", "#e5484d")
    property color markierFarbe: Einstellungen.wert("vorschau.markierFarbe", "#ffd84a")
    property real breite: 2.5
    property string pixelBild: ""
    property var _verlauf: []
    readonly property bool kannZurueck: _verlauf.length > 0
    readonly property bool geaendert: kannZurueck
    readonly property real natB: quelle.implicitWidth
    readonly property real natH: quelle.implicitHeight
    readonly property bool bereit: quelle.status === Image.Ready && natB > 0
    readonly property bool quer: drehen % 180 !== 0
    // Ausgeschnittene und gedrehte Größe in Bildpunkten
    readonly property real ausB: (quer ? schnitt.height * natH : schnitt.width * natB)
    readonly property real ausH: (quer ? schnitt.width * natB : schnitt.height * natH)
    readonly property int endB: zielB > 0 ? zielB : Math.round(ausB)
    readonly property int endH: zielB > 0 ? Math.round(zielB * ausH / Math.max(1, ausB)) : Math.round(ausH)
    property bool speichert: false
    signal gespeichert(string pfad)
    signal meldung(string text)

    onPfadChanged: zuruecksetzen()
    function zuruecksetzen() {
        anmerkungen = [];
        gewaehlt = -1;
        drehen = 0;
        spiegeln = false;
        schnitt = Qt.rect(0, 0, 1, 1);
        zielB = 0;
        zoom = 1;
        _verlauf = [];
        pixelBild = "";
        if (werkzeug === "zuschneiden")
            werkzeug = "auswahl";
    }
    function _merke() {
        _verlauf = _verlauf.concat([JSON.stringify({ a: anmerkungen, d: drehen, s: spiegeln, c: [schnitt.x, schnitt.y, schnitt.width, schnitt.height], z: zielB })]).slice(-60);
    }
    function zurueck() {
        if (_verlauf.length === 0)
            return;
        const z = JSON.parse(_verlauf[_verlauf.length - 1]);
        _verlauf = _verlauf.slice(0, -1);
        anmerkungen = z.a;
        drehen = z.d;
        spiegeln = z.s;
        schnitt = Qt.rect(z.c[0], z.c[1], z.c[2], z.c[3]);
        zielB = z.z;
        gewaehlt = -1;
    }
    function drehe(um) {
        _merke();
        drehen = (drehen + um + 360) % 360;
    }
    function spiegle() {
        _merke();
        spiegeln = !spiegeln;
    }
    function setzeGroesse(b) {
        _merke();
        zielB = b;
    }
    function neu(an) {
        _merke();
        anmerkungen = anmerkungen.concat([an]);
        gewaehlt = anmerkungen.length - 1;
    }
    property bool _ziehtSchon: false
    function aendere(i, an) {
        if (!_ziehtSchon)
            _merke();
        _ziehtSchon = true;
        ziehPause.restart();
        const l = anmerkungen.slice();
        l[i] = an;
        anmerkungen = l;
    }
    Timer {
        id: ziehPause
        interval: 400
        onTriggered: wurzel._ziehtSchon = false
    }
    function entferne(i) {
        if (i < 0 || i >= anmerkungen.length)
            return;
        _merke();
        const l = anmerkungen.slice();
        l.splice(i, 1);
        anmerkungen = l;
        gewaehlt = -1;
    }
    function waehleWerkzeug(w) {
        werkzeug = w;
        if (w === "unkenntlich" && pixelBild === "")
            pixler.rufe(["orchard-vorschau", "verpixeln", "-"], JSON.stringify({ pfad: pfad }));
    }
    function zoomeUm(f) {
        zoom = Math.max(0.25, Math.min(8, zoom * f));
    }

    // --- Speichern: unsichtbar in voller Größe aufnehmen, dann Format und Ziel ---------------------------
    property var _auftrag: null
    function sichern(ueberschreiben, format, qualitaet) {
        if (!bereit || speichert)
            return;
        _auftrag = { ueberschreiben: ueberschreiben, format: format ?? "", qualitaet: qualitaet ?? 92, kopieren: false };
        speichert = true;
    }
    function kopieren() {
        if (!bereit || speichert)
            return;
        _auftrag = { kopieren: true };
        speichert = true;
    }
    function _aufgenommen(datei) {
        const a = _auftrag;
        if (a.kopieren) {
            Quickshell.execDetached(["sh", "-c", 'wl-copy --type image/png <"$1"; rm -f "$1"', "sh", datei]);
            speichert = false;
            meldung(Sprache.t("In die Zwischenablage kopiert", "Copied to the clipboard"));
            return;
        }
        const endung = pfad.slice(pfad.lastIndexOf(".") + 1).toLowerCase();
        const format = a.format !== "" ? a.format : ({ jpg: "jpeg", jpeg: "jpeg", webp: "webp", tif: "tiff", tiff: "tiff", bmp: "bmp" })[endung] ?? "png";
        schreiber.rufe(["orchard-vorschau", "bild", "-"], JSON.stringify({ pfad: datei, original: pfad, format: format, qualitaet: a.qualitaet, ueberschreiben: a.ueberschreiben, weg: true }));
    }
    Ruf {
        id: schreiber
        onZeile: o => {
            if (o.pfad) {
                wurzel.speichert = false;
                const alt = wurzel.pfad;
                wurzel._verlauf = [];
                wurzel.gespeichert(o.pfad);
                wurzel.meldung(o.pfad === alt ? Sprache.t("Gesichert", "Saved") : Sprache.t("Gesichert als %1", "Saved as %1").arg(o.pfad.replace(/^.*\//, "")));
            }
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                wurzel.speichert = false;
                wurzel.meldung(m || Sprache.t("Speichern ging nicht.", "Saving did not work."));
            }
        }
    }
    Ruf {
        id: pixler
        onZeile: o => {
            if (o.pfad)
                wurzel.pixelBild = o.pfad;
        }
    }

    Keys.onPressed: k => {
        if (k.key === Qt.Key_Delete || k.key === Qt.Key_Backspace) {
            entferne(gewaehlt);
        } else if (k.key === Qt.Key_Z && k.modifiers & Qt.ControlModifier) {
            zurueck();
        } else if (k.key === Qt.Key_Escape && werkzeug !== "auswahl") {
            werkzeug = "auswahl";
        } else if (k.modifiers & Qt.ControlModifier && (k.key === Qt.Key_Plus || k.key === Qt.Key_Equal)) {
            zoomeUm(1.25);
        } else if (k.modifiers & Qt.ControlModifier && k.key === Qt.Key_Minus) {
            zoomeUm(0.8);
        } else if (k.modifiers & Qt.ControlModifier && k.key === Qt.Key_0) {
            zoom = 1;
        } else
            return;
        k.accepted = true;
    }

    // Voll aufgelöste Quelle: liefert die Originalgröße (auch für die Aufnahme beim Speichern)
    Image {
        id: quelle
        visible: false
        source: wurzel.pfad !== "" ? "file://" + wurzel.pfad.split("/").map(encodeURIComponent).join("/") : ""
        autoTransform: true
        asynchronous: true
        cache: false
    }

    // --- Ansicht --------------------------------------------------------------------------------------
    Flickable {
        id: buehne
        anchors.fill: parent
        clip: true
        readonly property bool ganz: wurzel.werkzeug === "zuschneiden"
        // Passt ins Fenster (höchstens 1:1), dann zoom
        readonly property real passt: wurzel.bereit ? Math.min(1, (width - 64) / (ganz ? (wurzel.quer ? wurzel.natH : wurzel.natB) : wurzel.ausB), (height - 64) / (ganz ? (wurzel.quer ? wurzel.natB : wurzel.natH) : wurzel.ausH)) : 1
        readonly property real massstab: passt * wurzel.zoom
        contentWidth: Math.max(width, ansicht.width + 64)
        contentHeight: Math.max(height, ansicht.height + 64)
        boundsBehavior: Flickable.StopAtBounds
        interactive: wurzel.zoom > 1 && wurzel.werkzeug === "auswahl" && wurzel.gewaehlt < 0
        WheelHandler {
            acceptedModifiers: Qt.ControlModifier
            onWheel: e => wurzel.zoomeUm(e.angleDelta.y > 0 ? 1.12 : 1 / 1.12)
        }
        PinchHandler {
            target: null
            onActiveScaleChanged: wurzel.zoom = Math.max(0.25, Math.min(8, wurzel.zoom * (1 + (activeScale - 1) * 0.08)))
        }
        Bau {
            id: ansicht
            x: (buehne.contentWidth - width) / 2
            y: (buehne.contentHeight - height) / 2
            massstab: buehne.massstab
            ganz: buehne.ganz
            bedienbar: true
        }
    }
    BusyIndicatorText {
        anchors.centerIn: parent
        visible: wurzel.pfad !== "" && quelle.status === Image.Loading
    }
    Leer {
        anchors.centerIn: parent
        visible: quelle.status === Image.Error
        warnt: true
        symbol: "broken_image"
        titel: Sprache.t("Bild lässt sich nicht öffnen", "Image cannot be opened")
        text: wurzel.pfad.replace(/^.*\//, "")
    }

    // --- Unsichtbare Aufnahme in voller Größe ---------------------------------------------------------
    Loader {
        id: druck
        active: wurzel.speichert && wurzel._auftrag !== null
        x: -100000 // außerhalb des Fensters: aufgenommen wird trotzdem
        sourceComponent: Bau {
            massstab: 1
            ganz: false
            bedienbar: false
            Timer {
                running: true
                interval: 150
                repeat: true
                onTriggered: {
                    if (!parent.fertig)
                        return;
                    stop();
                    const ort = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/.orchard-bild-" + Date.now() + ".png";
                    const g = Math.min(1, 8192 / Math.max(wurzel.endB, wurzel.endH));
                    const ok = parent.grabToImage(r => {
                        if (r.saveToFile(ort))
                            wurzel._aufgenommen(ort);
                        else {
                            wurzel.speichert = false;
                            wurzel.meldung(Sprache.t("Das Bild ließ sich nicht aufnehmen.", "The image could not be captured."));
                        }
                    }, Qt.size(Math.round(wurzel.endB * g), Math.round(wurzel.endH * g)));
                    if (!ok) {
                        wurzel.speichert = false;
                        wurzel.meldung(Sprache.t("Das Bild ließ sich nicht aufnehmen.", "The image could not be captured."));
                    }
                }
            }
        }
    }

    // Gemeinsame Zusammenstellung für Ansicht und Aufnahme. ganz: ganzes Bild zeigen (beim Zuschneiden).
    component Bau: Item {
        id: bau
        property real massstab: 1
        property bool ganz: false
        property bool bedienbar: false
        readonly property bool fertig: bild.status === Image.Ready
        readonly property rect s: ganz ? Qt.rect(0, 0, 1, 1) : wurzel.schnitt
        readonly property real sb: s.width * wurzel.natB * massstab
        readonly property real sh: s.height * wurzel.natH * massstab
        width: wurzel.quer ? sh : sb
        height: wurzel.quer ? sb : sh
        Rectangle {
            // Schachbrett-Ersatz für durchsichtige Bilder: ruhiges Grau in der Ansicht
            visible: bau.bedienbar
            anchors.fill: parent
            color: Optik.dunkel ? "#2a2c31" : "#e9eaee"
        }
        Item {
            anchors.centerIn: parent
            width: bau.sb
            height: bau.sh
            rotation: wurzel.drehen
            transform: Scale {
                origin.x: bau.sb / 2
                xScale: wurzel.spiegeln ? -1 : 1
            }
            Item {
                anchors.fill: parent
                clip: true
                Item {
                    id: flaeche
                    x: -bau.s.x * wurzel.natB * bau.massstab
                    y: -bau.s.y * wurzel.natH * bau.massstab
                    width: wurzel.natB * bau.massstab
                    height: wurzel.natH * bau.massstab
                    Image {
                        id: bild
                        anchors.fill: parent
                        source: quelle.source
                        autoTransform: true
                        asynchronous: true
                        smooth: true
                        mipmap: bau.bedienbar && bau.massstab < 0.75
                        sourceSize.width: bau.bedienbar ? Math.min(wurzel.natB, 2400) : 0
                    }
                    Malflaeche {
                        anchors.fill: parent
                        aktiv: bau.bedienbar && wurzel.werkzeug !== "zuschneiden"
                        werkzeug: wurzel.werkzeug
                        liste: wurzel.anmerkungen
                        gewaehlt: bau.bedienbar ? wurzel.gewaehlt : -1
                        skala: bau.massstab * wurzel.natB / 800
                        farbe: wurzel.farbe
                        markierFarbe: wurzel.markierFarbe
                        breite: wurzel.breite
                        schrift: 16
                        pixelBild: wurzel.pixelBild
                        onNeu: an => wurzel.neu(an)
                        onAendere: (i, an) => wurzel.aendere(i, an)
                        onEntferne: i => wurzel.entferne(i)
                        onWaehle: i => wurzel.gewaehlt = i
                        onFertigGeschrieben: wurzel.forceActiveFocus()
                    }
                    F.Zuschnitt {
                        visible: bau.bedienbar && wurzel.werkzeug === "zuschneiden"
                        anchors.fill: parent
                        schnitt: wurzel.schnitt
                        onGeaendert: r => {
                            if (!wurzel._ziehtSchon)
                                wurzel._merke();
                            wurzel._ziehtSchon = true;
                            ziehPause.restart();
                            wurzel.schnitt = r;
                        }
                    }
                }
            }
        }
    }
    component BusyIndicatorText: Schrift {
        text: Sprache.t("Wird geladen …", "Loading …")
        leise: true
    }
}
