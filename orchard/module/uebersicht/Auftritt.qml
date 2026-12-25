import QtQuick
import qs.dienste

// Einmaliges sanftes Auftauchen einer Karte, wenn ihre Seite erscheint: leicht von unten, nacheinander (nummer).
// Als Kind in die Karte legen. Kostet nur beim Öffnen; ohne Animationen oder bei „dezent" passiert nichts.
Item {
    id: wurzel

    property int nummer: 0
    readonly property Item ziel: parent

    Translate {
        id: schub
    }
    Component.onCompleted: {
        if (!Bewegung.an || Bewegung.dezent || !ziel)
            return;
        ziel.opacity = 0;
        schub.y = 12;
        ziel.transform = [schub];
        lauf.start();
    }
    SequentialAnimation {
        id: lauf
        PauseAnimation {
            duration: Math.round(wurzel.nummer * 40 / Math.max(0.5, Bewegung.tempo))
        }
        ParallelAnimation {
            NumberAnimation {
                target: wurzel.ziel
                property: "opacity"
                to: 1
                duration: Math.round(Bewegung.oeffnen * 0.7)
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: schub
                property: "y"
                to: 0
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
    }
}
