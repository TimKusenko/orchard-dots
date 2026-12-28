import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste

// Alle Fühler eines Bildschirms – Ränder (Fuehler) und heiße Ecken (Ecke) – in EINEM durchsichtigen Fenster.
// Die Maske lässt nur die Fühler selbst die Maus nehmen, daneben geht alles durch.
// Ein Fenster statt bis zu sieben: jedes Fenster hat einen eigenen Zeichenkontext und kostet Speicher.
PanelWindow {
    id: fenster

    required property var modelData
    required property var ecken // Ecken.qml: liste und tue()
    readonly property bool vollbild: Hyprland.monitorFor(modelData)?.activeWorkspace?.hasFullscreen ?? false
    // Welche Ränder einen Fühler haben (Einstellungen → Bildschirmränder, Schnellzugriff).
    readonly property var raender: {
        const l = [];
        // Ist die Leiste über einem Fenster weggeglitten, gehört der obere Rand ihr (Maus nach oben holt sie hervor).
        if (Einstellungen.wert("raender.oben", true) && Einstellungen.wert("uebersicht.an", true) && Flaechen.leisteWeg[modelData.name] !== true)
            l.push({ rand: "oben", name: "uebersicht" });
        if (Einstellungen.wert("raender.links", true))
            l.push({ rand: "links", name: "randlinks" });
        if (Einstellungen.wert("raender.rechts", true))
            l.push({ rand: "rechts", name: "randrechts" });
        if (Einstellungen.wert("raender.ecke", true) && Einstellungen.wert("schnellzugriff.an", true))
            l.push({ rand: Einstellungen.wert("schnellzugriff.seite", "rechts") === "links" ? "obenlinks" : "obenrechts", name: "schnellzugriff" });
        return l;
    }

    screen: modelData
    visible: (raender.length > 0 || (ecken?.liste.length ?? 0) > 0) && !Flaechen.gesperrt && (!vollbild || Einstellungen.wert("raender.imVollbild", false))
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "orchard-rand"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    color: "transparent"
    mask: Region {
        regions: bereiche.instances
    }
    // Ein Maskenstück je Fühler: der ganze Randstreifen bzw. nur das kleine Quadrat in der Ecke.
    // stand zählt jedes Neuanlegen der Fühler mit, damit die Maske nie auf ein altes Stück zeigt.
    property int stand: 0
    Variants {
        id: bereiche
        model: {
            const l = [];
            for (let i = 0; i < streifen.count; i++)
                l.push("r" + i + "@" + fenster.stand);
            for (let i = 0; i < eckfelder.count; i++)
                l.push("e" + i + "@" + fenster.stand);
            return l;
        }
        Region {
            required property string modelData
            readonly property Item teil: modelData[0] === "r" ? streifen.itemAt(parseInt(modelData.slice(1))) : null
            readonly property Item eck: modelData[0] === "e" ? eckfelder.itemAt(parseInt(modelData.slice(1))) : null
            x: teil ? teil.x : eck?.bereich.x ?? 0
            y: teil ? teil.y : eck?.bereich.y ?? 0
            width: teil ? teil.width : eck?.bereich.width ?? 0
            height: teil ? teil.height : eck?.bereich.height ?? 0
        }
    }

    Repeater {
        id: streifen
        model: fenster.raender
        onItemAdded: fenster.stand++
        onItemRemoved: fenster.stand++
        Fuehler {
            required property var modelData
            schirm: fenster.modelData
            rand: modelData.rand
            name: modelData.name
        }
    }
    Repeater {
        id: eckfelder
        model: fenster.ecken?.liste ?? []
        onItemAdded: fenster.stand++
        onItemRemoved: fenster.stand++
        Ecke {
            schirm: fenster.modelData
            onAusgeloest: (a, s) => fenster.ecken.tue(a, s)
        }
    }
}
