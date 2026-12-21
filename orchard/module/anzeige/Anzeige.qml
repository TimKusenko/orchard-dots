import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine

// Kurze Anzeige bei Lautstärke und Helligkeit: schwebende Glas-Pille oder aus dem Bildschirmrand gewachsen.
PanelWindow {
    id: fenster

    property string was: ""
    readonly property string lage: {
        const l = Einstellungen.wert("anzeige.lage", "rechts");
        return ["rechts", "links", "unten", "oben"].indexOf(l) >= 0 ? l : "rechts";
    }
    readonly property bool hoch: lage === "rechts" || lage === "links"
    // Unten steht meist das Dock, dort schwebt sie immer darüber.
    readonly property bool amRand: Einstellungen.wert("anzeige.art", "pille") === "rand" && lage !== "unten"
    // Am Rand stehen beide Pegel nebeneinander, in der Pille nur der geänderte.
    readonly property bool beide: amRand && Ton.da && Helligkeit.da
    readonly property bool prozent: Einstellungen.wert("anzeige.prozent", true)
    readonly property real lang: (beide ? 2 * 132 + 10 : 176) + (prozent ? (hoch ? 26 : 44) : 0) + 2 * rand
    readonly property real dick: 34 + 2 * rand
    readonly property real rand: 9
    readonly property real luft: amRand ? 0 : hoch ? 14 : 18
    property bool bereit: false
    readonly property bool zeigt: zeit.running
    property real auf: zeigt ? 1 : 0
    Behavior on auf {
        NumberAnimation {
            duration: fenster.zeigt ? Bewegung.oeffnen * 0.6 : Bewegung.schliessen
            easing.type: Easing.OutCubic
        }
    }

    function zeige(neu) {
        // Wer den Regler gerade selbst zieht, sieht ihn schon.
        if (!bereit || Flaechen.offen === "schnellzugriff")
            return;
        was = neu;
        zeit.restart();
    }

    visible: auf > 0.001
    screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
    anchors {
        right: fenster.lage === "rechts"
        left: fenster.lage === "links"
        bottom: fenster.lage === "unten"
        top: fenster.lage === "oben"
    }
    // Dock und Leiste bleiben frei, außer die Anzeige wächst aus dem Rand selbst.
    exclusionMode: amRand && !(lage === "oben" && Flaechen.leisteVoll) ? ExclusionMode.Ignore : ExclusionMode.Normal
    exclusiveZone: 0
    implicitWidth: hoch ? dick + luft + 10 : lang + 2 * Optik.rundung
    implicitHeight: hoch ? lang + 2 * Optik.rundung : dick + luft + 10
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-anzeige"
    color: "transparent"

    Timer {
        id: zeit
        interval: Math.max(500, Einstellungen.wert("anzeige.dauer", 1600))
    }
    Timer {
        // Die ersten Meldungen nach dem Start sind keine Änderungen.
        running: true
        interval: 2500
        onTriggered: fenster.bereit = true
    }
    Connections {
        target: Ton
        function onLautChanged() {
            fenster.zeige("ton");
        }
        function onStummChanged() {
            fenster.zeige("ton");
        }
    }
    Connections {
        target: Helligkeit
        function onRohChanged() {
            fenster.zeige("hell");
        }
    }

    Item {
        id: pille
        width: fenster.hoch ? fenster.dick : fenster.lang
        height: fenster.hoch ? fenster.lang : fenster.dick
        // Am Rand schiebt sie sich heraus, sonst kommt sie mit einem kleinen Schwung.
        readonly property real weg: (1 - fenster.auf) * (fenster.amRand ? fenster.dick : 16)
        x: fenster.lage === "rechts" ? fenster.width - width - fenster.luft + weg : fenster.lage === "links" ? fenster.luft - weg : (fenster.width - width) / 2
        y: fenster.lage === "unten" ? fenster.height - height - fenster.luft + weg : fenster.lage === "oben" ? fenster.luft - weg : (fenster.height - height) / 2
        opacity: fenster.amRand ? 1 : fenster.auf
        Flaeche {
            anchors.fill: parent
            radius: fenster.amRand ? Math.min(Optik.rundung, fenster.dick / 2) : fenster.dick / 2
            haftet: fenster.amRand ? fenster.lage : ""
            readonly property real b: fenster.screen?.width ?? 1920
            readonly property real h: fenster.screen?.height ?? 1080
            ortX: fenster.lage === "rechts" ? b - width - fenster.luft : fenster.lage === "links" ? fenster.luft : (b - width) / 2
            ortY: fenster.lage === "unten" ? h - height - fenster.luft - (fenster.amRand ? 0 : 70) : fenster.lage === "oben" ? fenster.luft + (fenster.amRand && !Flaechen.leisteVoll ? 0 : Flaechen.obenBelegt) : (h - height) / 2
            schirmB: b
            schirmH: h
        }
        Schrift {
            visible: fenster.prozent
            x: fenster.hoch ? 0 : parent.width - width - 4
            y: fenster.hoch ? fenster.rand + 1 : 0
            width: fenster.hoch ? parent.width : 44
            height: fenster.hoch ? 20 : parent.height
            horizontalAlignment: Text.AlignHCenter
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
            text: fenster.was !== "hell" && Ton.stumm ? Sprache.t("Stumm", "Muted") : Math.round((fenster.was === "hell" ? Helligkeit.wert : Ton.laut) * 100) + " %"
            groesse: fenster.hoch ? Optik.klein : Optik.gross
        }
        Grid {
            x: fenster.rand
            y: fenster.rand + (fenster.hoch && fenster.prozent ? 26 : 0)
            columns: fenster.hoch ? 1 : 2
            spacing: 10
            Fuellstand {
                visible: fenster.beide || fenster.was !== "hell"
                hoch: fenster.hoch
                width: fenster.hoch ? 34 : fenster.beide ? 132 : 176
                height: fenster.hoch ? (fenster.beide ? 132 : 176) : 34
                symbol: Ton.symbol
                wert: Ton.stumm ? 0 : Ton.laut
                betont: fenster.was !== "hell"
            }
            Fuellstand {
                visible: fenster.beide || fenster.was === "hell"
                hoch: fenster.hoch
                width: fenster.hoch ? 34 : fenster.beide ? 132 : 176
                height: fenster.hoch ? (fenster.beide ? 132 : 176) : 34
                symbol: "light_mode"
                wert: Helligkeit.wert
                betont: fenster.was === "hell"
            }
        }
    }
}
