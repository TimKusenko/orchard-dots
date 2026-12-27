import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.module.karten
import "einrasten.js" as Masse

// Karten auf dem Schreibtisch, unter den Fenstern. Sie liegen fest: kein Ziehen, kein Kontextmenü.
// Klicks auf den Inhalt (Musik, Timer, Notizen …) gehen weiter. Anordnen, Größe, Hinzufügen und Entfernen
// gibt es nur in Einstellungen → Widgets (WidgetAnordnen.qml).
PanelWindow {
    id: fenster

    readonly property var liste: Einstellungen.wert("widgets.liste", []).filter(w => w && Karten.karte(w.id))
    readonly property real oben: Flaechen.obenBelegt + 10
    readonly property string uhrStil: {
        const s = Einstellungen.wert("widgets.uhrStil", "karte");
        return s === "gross" || s === "analog" ? s : "karte";
    }

    // Maße und Orte aller Karten zusammen: so liegen sie auch auf kleinen Bildschirmen nie übereinander.
    readonly property var masse: liste.map(w => Masse.masse(w.id, uhrStil, w.groesse, Karten.breite, Karten.hoehe(w.id)))
    readonly property var orte: Masse.anordnen(liste.map((w, i) => ({ ax: w.x, ay: w.y, b: masse[i].b, h: masse[i].h })), width, height, oben, 20)

    visible: liste.length > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.namespace: "orchard-widgets"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    color: "transparent"
    // Neben den Karten gehen Klicks durch.
    mask: Region {
        regions: ausschnitte.instances
    }
    Variants {
        id: ausschnitte
        model: teile.count > 0 ? Array.from({ length: teile.count }, (_, i) => i) : []
        Region {
            required property int modelData
            readonly property Item teil: teile.itemAt(modelData)
            x: teil?.x ?? 0
            y: teil?.y ?? 0
            width: teil?.visible ? teil.width : 0
            height: teil?.visible ? teil.height : 0
        }
    }

    Repeater {
        id: teile
        model: ScriptModel {
            values: fenster.liste
            objectProp: "id"
        }
        Item {
            id: teil
            required property var modelData
            required property int index
            readonly property var mass: fenster.masse[index] ?? Masse.masse(modelData.id, fenster.uhrStil, modelData.groesse, Karten.breite, Karten.hoehe(modelData.id))
            // Ohne freien Platz bleibt die Karte weg statt auf einer anderen zu liegen.
            readonly property var ort: fenster.orte[index] ?? { x: 0, y: 0 }
            visible: fenster.orte[index] !== null
            width: mass.b
            height: mass.h
            x: ort.x
            y: ort.y
            Flaeche {
                anchors.fill: parent
                visible: !teil.mass.eigen
                ortX: teil.x
                ortY: teil.y
                schirmB: fenster.width
                schirmH: fenster.height
            }
            // Die Karte selbst bleibt in ihrer Grundgröße und wird nur vergrößert oder verkleinert gezeichnet.
            Loader {
                width: teil.mass.grundB
                height: teil.mass.grundH
                scale: teil.mass.faktor
                transformOrigin: Item.TopLeft
                source: !teil.mass.eigen ? Karten.quelle(teil.modelData.id) : Qt.resolvedUrl(fenster.uhrStil === "gross" ? "UhrGross.qml" : "UhrAnalog.qml")
                // Karten mit Bewegung (Wetter) dürfen wissen, dass sie auf dem Schreibtisch liegen.
                onLoaded: if (item.aufSchreibtisch !== undefined)
                    item.aufSchreibtisch = true
            }
        }
    }
}
