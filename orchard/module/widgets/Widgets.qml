import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.module.karten

// Karten auf dem Schreibtisch, unter den Fenstern. Ziehen verschiebt, Rechtsklick entfernt.
PanelWindow {
    id: fenster

    readonly property var liste: Einstellungen.wert("widgets.liste", []).filter(w => w && Karten.karte(w.id))
    readonly property real oben: (Einstellungen.wert("leiste.an", true) ? Einstellungen.wert("leiste.hoehe", 34) : 0) + 10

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
            item: teile.itemAt(modelData)
        }
    }

    function lege(id, x, y) {
        Einstellungen.setze("widgets.liste", liste.map(w => w.id === id ? { id: id, x: x, y: y } : w));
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
            // x und y sind Anteile der freien Fläche: passt dann auf jeden Bildschirm.
            readonly property real frei: Math.max(1, fenster.width - width - 20)
            readonly property real freiH: Math.max(1, fenster.height - height - fenster.oben - 10)
            width: Karten.breite
            height: Karten.hoehe(modelData.id)
            x: 10 + Math.max(0, Math.min(1, modelData.x)) * frei
            y: fenster.oben + Math.max(0, Math.min(1, modelData.y)) * freiH
            scale: ziehen.active ? 1.03 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Flaeche {
                anchors.fill: parent
                ortX: teil.x
                ortY: teil.y
                schirmB: fenster.width
                schirmH: fenster.height
            }
            Loader {
                anchors.fill: parent
                source: Karten.quelle(teil.modelData.id)
            }
            DragHandler {
                id: ziehen
                onActiveChanged: if (!active) {
                    const r = v => Math.round(v * 10000) / 10000;
                    // Auf ein 10er-Raster, damit Karten leicht in einer Linie stehen.
                    const gx = Math.round((teil.x - 10) / 10) * 10, gy = Math.round((teil.y - fenster.oben) / 10) * 10;
                    const nx = r(Math.max(0, Math.min(1, gx / teil.frei))), ny = r(Math.max(0, Math.min(1, gy / teil.freiH)));
                    const id = teil.modelData.id;
                    teil.x = Qt.binding(() => 10 + Math.max(0, Math.min(1, teil.modelData.x)) * teil.frei);
                    teil.y = Qt.binding(() => fenster.oben + Math.max(0, Math.min(1, teil.modelData.y)) * teil.freiH);
                    fenster.lege(id, nx, ny);
                }
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: weg.visible = !weg.visible
            }
            Knopf {
                id: weg
                visible: false
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 8
                symbol: "close"
                text: Sprache.t("Entfernen", "Remove")
                aktiv: true
                onGedrueckt: Einstellungen.setze("widgets.liste", fenster.liste.filter(w => w.id !== teil.modelData.id))
            }
        }
    }
}
