import QtQuick
import Quickshell.Services.Pipewire
import qs.dienste

// Strahlenkranz um das Cover. Bewegt sich nur, solange Musik läuft und man ihn sieht (16 Bilder/s);
// wie stark, bestimmt der echte Pegel des Lautsprechers.
Item {
    id: wurzel

    property bool laeuft: false
    property real innen: 90 // Abstand der Strahlen von der Mitte
    property real lang: 40
    readonly property int anzahl: 64
    readonly property bool rechnet: laeuft && visible && Bewegung.an && !Flaechen.gesperrt
    property real zeit: 0
    property real pegel: 0

    Timer {
        interval: 62
        repeat: true
        running: wurzel.rechnet || wurzel.pegel > 0.01 && wurzel.visible
        onTriggered: {
            const ziel = wurzel.rechnet ? 0.3 + 0.7 * Math.min(1, Math.sqrt(messer.peak || 0) * 1.1) : 0;
            wurzel.pegel = ziel === 0 && wurzel.pegel < 0.03 ? 0 : wurzel.pegel + (ziel - wurzel.pegel) * 0.35;
            wurzel.zeit += 0.062;
        }
    }
    PwObjectTracker {
        objects: wurzel.rechnet && Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }
    PwNodePeakMonitor {
        id: messer
        node: Pipewire.defaultAudioSink
        enabled: wurzel.rechnet
    }
    Repeater {
        model: wurzel.anzahl
        Item {
            id: strahl
            required property int index
            readonly property real winkel: index / wurzel.anzahl * 2 * Math.PI
            // Zwei gegenläufige Wellen und eine wandernde Spitze
            readonly property real hub: {
                const t = wurzel.zeit, w = winkel;
                const welle = 0.5 + 0.5 * Math.sin(w * 7 + t * 3.1) * Math.sin(w * 4 - t * 2.2);
                return 0.1 + wurzel.pegel * (0.5 * welle + 0.4 * Math.pow(Math.max(0, Math.cos(w - t * 0.55)), 5));
            }
            anchors.centerIn: parent
            rotation: index / wurzel.anzahl * 360
            Rectangle {
                x: wurzel.innen
                y: -2
                width: 5 + wurzel.lang * strahl.hub
                height: 4
                radius: 2
                antialiasing: true
                color: Optik.akzent
                opacity: 0.45 + 0.55 * Math.min(1, strahl.hub * 1.4)
            }
        }
    }
}
