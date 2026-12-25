import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.karten

// Feste Kacheln (uebersicht.kacheln), darunter frei gewählte Karten (uebersicht.karten).
Item {
    id: wurzel

    signal wechsle(string seite)

    readonly property int luecke: 10
    readonly property int obenH: 104
    // Die Seite ist mindestens so hoch wie die Übersicht (500): die mittlere Reihe nimmt den Rest.
    readonly property int ziel: 500
    readonly property int untenH: Math.max(230, Math.min(300, ziel - (ganzOben.length > 0 ? obenH + luecke : 0) - (plan.teile.length > 0 ? plan.hoehe + luecke : 0)))
    readonly property var kacheln: Einstellungen.wert("uebersicht.kacheln", ["wetter", "person", "uhr", "kalender", "auslastung", "musik"])
    function hat(id) {
        return kacheln.indexOf(id) >= 0;
    }
    readonly property var ganzOben: ["wetter", "person"].filter(hat)
    readonly property var unten: ["uhr", "kalender", "auslastung"].filter(hat)
    readonly property bool links: ganzOben.length + unten.length > 0
    readonly property real musikB: !hat("musik") ? 0 : links ? 196 : width
    readonly property real linksB: !links ? 0 : width - (musikB > 0 ? musikB + luecke : 0)
    readonly property real festH: links ? (ganzOben.length > 0 ? obenH : 0) + (unten.length > 0 ? untenH : 0) + (ganzOben.length > 0 && unten.length > 0 ? luecke : 0) : musikB > 0 ? 234 : 0

    // Was oben schon als Kachel steht, kommt unten nicht noch einmal.
    readonly property var freie: {
        const k = Einstellungen.wert("uebersicht.kacheln", []);
        return Einstellungen.wert("uebersicht.karten", []).filter(x => k.indexOf(x === "system" ? "auslastung" : x) < 0);
    }
    // Wenige Karten teilen sich die ganze Breite.
    readonly property int spalten: Math.max(1, Math.min(3, freie.filter((k, i) => Karten.karte(k) && freie.indexOf(k) === i).length))
    readonly property var plan: Karten.ordne(freie, spalten)
    readonly property real freieB: (width - (spalten - 1) * luecke) / spalten

    implicitHeight: Math.max(120, festH + (plan.teile.length > 0 ? plan.hoehe + (festH > 0 ? luecke : 0) : 0))

    // Breiten in der unteren Reihe: der Kalender nimmt, was übrig bleibt.
    function breite(id) {
        const frei = linksB - (unten.length - 1) * luecke;
        if (!hat("kalender"))
            return frei / unten.length;
        const fest = { uhr: 100, auslastung: 124 };
        return id === "kalender" ? frei - unten.reduce((s, u) => s + (fest[u] ?? 0), 0) : fest[id];
    }
    function links_(id) {
        let x = 0;
        for (const u of unten) {
            if (u === id)
                return x;
            x += breite(u) + luecke;
        }
        return x;
    }

    component Kachel: Karte {
        id: kachel
        property string ziel: ""
        property int nummer: 0
        beruehrt: ziel !== "" && zeiger.hovered
        Auftritt {
            nummer: kachel.nummer
        }
        HoverHandler {
            id: zeiger
            cursorShape: kachel.ziel !== "" ? Qt.PointingHandCursor : undefined
        }
        TapHandler {
            enabled: kachel.ziel !== ""
            onTapped: wurzel.wechsle(kachel.ziel)
        }
    }

    Kachel {
        visible: wurzel.hat("wetter")
        ziel: "wetter"
        width: wurzel.hat("person") ? (wurzel.linksB - wurzel.luecke) * 0.42 : wurzel.linksB
        height: wurzel.obenH
        Loader {
            anchors.fill: parent
            active: parent.visible
            sourceComponent: KarteWetter {
                knapp: true
            }
        }
    }
    Kachel {
        visible: wurzel.hat("person")
        nummer: 1
        x: wurzel.linksB - width
        width: wurzel.hat("wetter") ? (wurzel.linksB - wurzel.luecke) * 0.58 : wurzel.linksB
        height: wurzel.obenH
        Loader {
            anchors.fill: parent
            active: parent.visible
            sourceComponent: KachelPerson {}
        }
    }
    Repeater {
        model: wurzel.unten
        Kachel {
            id: untere
            required property string modelData
            required property int index
            ziel: modelData === "auslastung" ? "auslastung" : ""
            nummer: 2 + index
            x: wurzel.links_(modelData)
            y: wurzel.festH - height
            width: wurzel.breite(modelData)
            height: wurzel.untenH
            Loader {
                anchors.fill: parent
                sourceComponent: untere.modelData === "uhr" ? uhr : untere.modelData === "kalender" ? kalender : balken
            }
        }
    }
    Component {
        id: uhr
        KarteUhr {}
    }
    Component {
        id: kalender
        KarteKalender {}
    }
    Component {
        id: balken
        KachelBalken {}
    }
    Karte {
        visible: wurzel.musikB > 0
        x: wurzel.width - width
        width: wurzel.musikB
        height: wurzel.festH
        Loader {
            anchors.fill: parent
            active: parent.visible
            sourceComponent: KarteMusik {}
        }
    }

    Repeater {
        model: ScriptModel {
            values: wurzel.plan.teile
            objectProp: "id"
        }
        Karte {
            id: teil
            required property var modelData
            x: modelData.x / (Karten.breite + Karten.luecke) * (wurzel.freieB + wurzel.luecke)
            y: (wurzel.festH > 0 ? wurzel.festH + wurzel.luecke : 0) + modelData.y
            width: wurzel.freieB
            height: modelData.hoehe
            Loader {
                anchors.fill: parent
                source: Karten.quelle(teil.modelData.id)
            }
        }
    }
    Schrift {
        anchors.centerIn: parent
        visible: wurzel.festH === 0 && wurzel.plan.teile.length === 0
        leise: true
        text: Sprache.t("Kacheln gibt es in den Einstellungen → Übersicht.", "Add tiles in Settings → Overview.")
    }
}
