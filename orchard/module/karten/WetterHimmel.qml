import QtQuick
import qs.dienste
import "himmel.js" as Himmel
import "wetterart.js" as WetterArt

// Lebendiger Himmel hinter Wetterkarten: Farbe nach Tageszeit am Wetter-Ort, dazu Wolken, Regen, Schnee,
// Nebel, Sterne, Sonne und Blitz – alles in einem Shader.
// Sparsam: bewegt sich nur, solange er sichtbar ist, und dann mit niedriger Bildrate (bewegung.wetterBilder);
// sonst steht er als Bild. bewegung.wetter: aus (stehendes Bild), ruhig (wenig, langsam), voll.
// „zeit" dürfen andere mitbenutzen (WetterSymbol.phase), dann bewegt sich alles im selben Bild.
Item {
    id: wurzel

    property var daten: null // Wetter.daten
    property real rund: Optik.kartenRundung
    property bool bewegt: true // darf sich hier bewegen (z. B. nur bei freiem Schreibtisch)
    property point sonnePos: Qt.point(0.82, 0.2)

    readonly property string stufe: {
        const s = Einstellungen.wert("bewegung.wetter", "voll");
        return ["aus", "ruhig", "voll"].indexOf(s) >= 0 ? s : "voll";
    }
    readonly property int bilder: Himmel.bilder(stufe, Einstellungen.wert("bewegung.wetterBilder", 15))
    readonly property bool laeuft: bilder > 0 && Bewegung.an && bewegt && visible && width > 0 && !Flaechen.gesperrt && daten !== null
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software

    property real zeit: Math.random() * 60
    property real blitz: 0
    property real _blitzAb: 3
    property real _minute: Himmel.ortMinuten(Date.now(), daten?.versatz)
    readonly property var bild: Himmel.himmel(WetterArt.art(daten?.code ?? 0), daten?.code ?? 0, Himmel.lage(_minute, Himmel.minuten(daten?.auf), Himmel.minuten(daten?.unter)), Optik.dunkel)
    function _farbe(f) {
        return Qt.rgba(f[0], f[1], f[2], 1);
    }

    // Bilder für Bewegung, nur solange sichtbar
    Timer {
        interval: Math.round(1000 / Math.max(1, wurzel.bilder))
        running: wurzel.laeuft
        repeat: true
        onTriggered: {
            const schritt = interval / 1000 * (wurzel.stufe === "ruhig" ? 0.6 : 1);
            wurzel.zeit += schritt;
            if (!wurzel.bild.blitz) {
                wurzel.blitz = 0;
                return;
            }
            // Doppelter Blitz, dann eine Pause von 4 bis 10 s (ruhig: seltener und schwächer).
            const t = wurzel.zeit - wurzel._blitzAb;
            const b = t < 0 ? 0 : t < 0.09 ? 1 : t < 0.2 ? 0.2 : t < 0.3 ? 0.7 : Math.max(0, 0.7 * Math.exp(-(t - 0.3) * 8));
            wurzel.blitz = b < 0.02 ? 0 : b * (wurzel.stufe === "ruhig" ? 0.5 : 1);
            if (t > 1.2)
                wurzel._blitzAb = wurzel.zeit + (wurzel.stufe === "ruhig" ? 8 : 4) + Math.random() * 6;
        }
    }
    // Die Tageszeit ändert sich langsam: einmal je Minute genügt.
    Timer {
        interval: 60000
        running: wurzel.visible && wurzel.daten !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: wurzel._minute = Himmel.ortMinuten(Date.now(), wurzel.daten?.versatz)
    }

    ShaderEffect {
        anchors.fill: parent
        visible: wurzel.mitGpu
        fragmentShader: Qt.resolvedUrl("himmel.frag.qsb")
        property color oben: wurzel._farbe(wurzel.bild.oben)
        property color unten: wurzel._farbe(wurzel.bild.unten)
        property color wolkeFarbe: wurzel._farbe(wurzel.bild.wolkeFarbe)
        property size groesse: Qt.size(width, height)
        property point sonnePos: wurzel.sonnePos
        property real rund: Math.min(wurzel.rund, width / 2, height / 2)
        property real zeit: wurzel.zeit
        property real wolken: wurzel.bild.wolken
        property real regen: wurzel.bild.regen
        property real schnee: wurzel.bild.schnee
        property real nebel: wurzel.bild.nebel
        property real sterne: wurzel.bild.sterne
        property real sonne: wurzel.bild.sonne
        property real blitz: wurzel.blitz
        property real dichte: wurzel.stufe === "ruhig" ? 0.55 : 1
    }
    // Ohne Grafikkarte: nur der Verlauf, ohne Bewegung.
    Rectangle {
        anchors.fill: parent
        visible: !wurzel.mitGpu
        radius: wurzel.rund
        gradient: Gradient {
            GradientStop {
                position: 0
                color: wurzel._farbe(wurzel.bild.oben)
            }
            GradientStop {
                position: 1
                color: wurzel._farbe(wurzel.bild.unten)
            }
        }
    }
}
