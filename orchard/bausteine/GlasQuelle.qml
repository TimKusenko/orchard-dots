pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Das kleine, weich vergrößerte Hintergrundbild für Glas – einmal je Fenster und Größe statt einmal je Fläche.
// Leiste mit drei Inseln, fünf Widgets, Dock: alle Glasflächen eines Fensters teilen sich dieselbe Textur.
// Über Fenster hinweg geht das nicht (jedes Fenster hat seinen eigenen Zeichenkontext);
// das entpackte Bild teilt Qt ohnehin über seinen Bildspeicher.
Singleton {
    id: wurzel

    property var _liste: [] // { fenster, schluessel, teil, zahl }

    // Gibt das geteilte Bild für dieses Fenster (mit .textur und .status) und zählt mit; null, solange es kein Fenster gibt.
    function hole(fenster, mass) {
        if (!fenster || !fenster.contentItem)
            return null;
        const k = mass.width + "x" + mass.height;
        let e = _liste.find(x => x.fenster === fenster && x.schluessel === k && x.teil);
        if (!e) {
            const t = teil.createObject(fenster.contentItem, { mass: mass });
            if (!t)
                return null;
            e = { fenster: fenster, schluessel: k, teil: t, zahl: 0 };
            _liste.push(e);
        }
        e.zahl++;
        return e.teil;
    }
    // Wer es nicht mehr braucht, gibt es zurück; das letzte Zurückgeben räumt auf.
    function gib(t) {
        const i = _liste.findIndex(x => x.teil === t);
        if (i < 0)
            return;
        const e = _liste[i];
        if (--e.zahl > 0)
            return;
        _liste.splice(i, 1);
        try {
            e.teil?.destroy();
        } catch (x) {} // Das Fenster hat es schon mitgenommen.
    }

    Component {
        id: teil
        Item {
            id: geteilt
            property size mass
            readonly property alias status: klein.status
            readonly property alias textur: quelle
            Component.onDestruction: {
                // Ging mit dem Fenster: aus der Liste nehmen, damit niemand ein totes Bild bekommt.
                const i = wurzel._liste.findIndex(x => x.teil === geteilt);
                if (i >= 0)
                    wurzel._liste.splice(i, 1);
            }
            // Kleines Bild, weich vergrößert: so ist es weichgezeichnet, ohne dass ein Filter rechnet.
            Image {
                id: klein
                visible: false
                width: parent.mass.width
                height: parent.mass.height
                source: Bild.quelle
                sourceSize: parent.mass
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
                retainWhileLoading: true
            }
            ShaderEffectSource {
                id: quelle
                sourceItem: klein
                live: true // zeichnet nur neu, wenn sich das Bild ändert
                smooth: true
                textureSize: parent.mass
                visible: false
            }
        }
    }
}
