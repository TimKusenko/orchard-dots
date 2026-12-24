import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.module.karten
import "einrasten.js" as Einrasten

// Karten auf dem Schreibtisch, unter den Fenstern. Unter der Maus erscheint ein Griff zum Verschieben;
// ziehen geht auch an der Karte selbst. Rechtsklick oder das Kreuz entfernt sie.
PanelWindow {
    id: fenster

    readonly property var liste: Einstellungen.wert("widgets.liste", []).filter(w => w && Karten.karte(w.id))
    readonly property real oben: Flaechen.obenBelegt + 10
    readonly property bool einrasten: Einstellungen.wert("widgets.einrasten", true)
    readonly property string uhrStil: {
        const s = Einstellungen.wert("widgets.uhrStil", "karte");
        return s === "gross" || s === "analog" ? s : "karte";
    }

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
            // Oben etwas mehr: Dort ragt der Griff über die Karte hinaus.
            x: teil?.x ?? 0
            y: (teil?.y ?? 0) - 13
            width: teil?.width ?? 0
            height: (teil?.height ?? 0) + 13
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
            readonly property bool eigeneUhr: modelData.id === "uhr" && fenster.uhrStil !== "karte"
            width: eigeneUhr ? (fenster.uhrStil === "gross" ? 400 : 210) : Karten.breite
            height: eigeneUhr ? (fenster.uhrStil === "gross" ? 176 : 210) : Karten.hoehe(modelData.id)
            z: ziehen.active || griffZug.active ? 1 : 0
            x: 10 + Math.max(0, Math.min(1, modelData.x)) * frei
            y: fenster.oben + Math.max(0, Math.min(1, modelData.y)) * freiH
            scale: ziehen.active || griffZug.active ? 1.03 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Flaeche {
                anchors.fill: parent
                visible: !teil.eigeneUhr
                ortX: teil.x
                ortY: teil.y
                schirmB: fenster.width
                schirmH: fenster.height
            }
            Loader {
                anchors.fill: parent
                source: !teil.eigeneUhr ? Karten.quelle(teil.modelData.id) : Qt.resolvedUrl(fenster.uhrStil === "gross" ? "UhrGross.qml" : "UhrAnalog.qml")
            }
            function legeAb() {
                const r = v => Math.round(v * 10000) / 10000;
                // Erst an Kanten der anderen Karten einrasten (bündig oder mit Lücke daneben), sonst auf ein 10er-Raster.
                const andere = [];
                for (let i = 0; i < teile.count; i++) {
                    const t = teile.itemAt(i);
                    if (t && t !== teil)
                        andere.push(t);
                }
                const zx = fenster.einrasten ? Einrasten.ziele(andere.map(t => ({ von: t.x, groesse: t.width })), width, Karten.luecke) : [];
                const zy = fenster.einrasten ? Einrasten.ziele(andere.map(t => ({ von: t.y, groesse: t.height })), height, Karten.luecke) : [];
                const ex = Einrasten.naechste(x, zx, 16), ey = Einrasten.naechste(y, zy, 16);
                const gx = ex !== null ? ex - 10 : Math.round((x - 10) / 10) * 10;
                const gy = ey !== null ? ey - fenster.oben : Math.round((y - fenster.oben) / 10) * 10;
                const nx = r(Math.max(0, Math.min(1, gx / frei))), ny = r(Math.max(0, Math.min(1, gy / freiH)));
                x = Qt.binding(() => 10 + Math.max(0, Math.min(1, teil.modelData.x)) * teil.frei);
                y = Qt.binding(() => fenster.oben + Math.max(0, Math.min(1, teil.modelData.y)) * teil.freiH);
                fenster.lege(modelData.id, nx, ny);
            }
            HoverHandler {
                id: drauf
                margin: 13
            }
            DragHandler {
                id: ziehen
                onActiveChanged: if (!active)
                    teil.legeAb()
            }
            TapHandler {
                acceptedButtons: Qt.RightButton
                onTapped: leiste.fest = !leiste.fest
            }
            // Griff und Kreuz, halb über der oberen Kante.
            Rectangle {
                id: leiste
                property bool fest: false
                readonly property bool da: drauf.hovered || fest || griffZug.active || ziehen.active
                anchors.horizontalCenter: parent.horizontalCenter
                y: -13
                width: 66
                height: 26
                radius: 13
                color: Optik.dunkel ? "#d9202127" : "#e6ffffff"
                border.width: 1
                border.color: Optik.linie
                opacity: da ? 1 : 0
                visible: opacity > 0
                Behavior on opacity {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Item {
                    width: 34
                    height: parent.height
                    Symbol {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: 2
                        name: "drag_indicator"
                        rotation: 90
                        groesse: 17
                    }
                    HoverHandler {
                        cursorShape: griffZug.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                    }
                    DragHandler {
                        id: griffZug
                        target: teil
                        onActiveChanged: if (!active)
                            teil.legeAb()
                    }
                }
                Item {
                    anchors.right: parent.right
                    width: 32
                    height: parent.height
                    Symbol {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -2
                        name: "close"
                        groesse: 15
                        color: wegMaus.containsMouse ? Optik.warnung : Optik.text
                    }
                    MouseArea {
                        id: wegMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        Accessible.role: Accessible.Button
                        Accessible.name: Sprache.t("Entfernen", "Remove")
                        onClicked: Einstellungen.setze("widgets.liste", fenster.liste.filter(w => w.id !== teil.modelData.id))
                    }
                }
            }
        }
    }
}
