import QtQuick
import qs.dienste
import qs.bausteine

// Säulen für Tageswerte, mit gestrichelter Ziellinie. Säulen, die das Ziel erreichen, sind voll gefärbt.
// werte: [{ wert, text }] (wert null = keine Messung), text = Beschriftung darunter (nur jede n-te wird gezeigt).
Item {
    id: wurzel

    property var werte: []
    property real ziel: 0
    property color farbe: Optik.akzent
    property var zeige: w => Alltag.zahl(w) // Wert → Text (für die Blase und die Skala)
    property int gewaehlt: -1
    readonly property real hoechst: Math.max(ziel * 1.15, ...werte.map(w => w.wert ?? 0), 1)
    readonly property real breiteJe: werte.length > 0 ? width / werte.length : 0
    readonly property int jede: Math.max(1, Math.ceil(werte.length / Math.max(1, Math.floor(width / 46))))
    implicitHeight: 170

    Accessible.role: Accessible.Chart
    Accessible.name: werte.length > 0 ? werte.map(w => w.text + ": " + (w.wert === null ? "–" : zeige(w.wert))).join(", ") : ""

    Item {
        id: flaeche
        width: parent.width
        height: parent.height - 20

        Repeater {
            model: wurzel.werte
            Rectangle {
                required property var modelData
                required property int index
                readonly property bool erreicht: wurzel.ziel > 0 && (modelData.wert ?? 0) >= wurzel.ziel
                x: index * wurzel.breiteJe + Math.max(1, wurzel.breiteJe * 0.14)
                width: Math.max(2, wurzel.breiteJe * 0.72)
                height: modelData.wert === null ? 3 : Math.max(3, flaeche.height * modelData.wert / wurzel.hoechst)
                y: flaeche.height - height
                radius: Math.min(width / 2, 5)
                color: modelData.wert === null ? Optik.linie : erreicht || wurzel.ziel <= 0 ? wurzel.farbe : Qt.alpha(wurzel.farbe, 0.45)
                opacity: wurzel.gewaehlt < 0 || wurzel.gewaehlt === index ? 1 : 0.55
                Behavior on height {
                    NumberAnimation {
                        duration: Bewegung.effekt
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        // Ziellinie (gestrichelt)
        Row {
            visible: wurzel.ziel > 0
            y: flaeche.height - flaeche.height * wurzel.ziel / wurzel.hoechst
            spacing: 4
            Repeater {
                model: Math.ceil(flaeche.width / 10)
                Rectangle {
                    width: 6
                    height: 1.5
                    color: Optik.leise
                }
            }
        }
        Schrift {
            visible: wurzel.ziel > 0
            anchors.right: parent.right
            y: flaeche.height - flaeche.height * wurzel.ziel / wurzel.hoechst - height - 2
            text: Sprache.t("Ziel %1", "Goal %1").arg(wurzel.zeige(wurzel.ziel))
            leise: true
            groesse: Optik.klein - 1
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            onPositionChanged: m => wurzel.gewaehlt = Math.min(wurzel.werte.length - 1, Math.max(0, Math.floor(m.x / Math.max(1, wurzel.breiteJe))))
            onExited: wurzel.gewaehlt = -1
            onPressed: m => wurzel.gewaehlt = Math.min(wurzel.werte.length - 1, Math.max(0, Math.floor(m.x / Math.max(1, wurzel.breiteJe))))
        }
        // Blase mit dem Wert unter dem Zeiger
        Rectangle {
            visible: wurzel.gewaehlt >= 0 && wurzel.gewaehlt < wurzel.werte.length
            readonly property var w: wurzel.werte[wurzel.gewaehlt] ?? null
            width: blase.implicitWidth + 16
            height: 26
            radius: 8
            color: Optik.erhoben
            border.color: Optik.kartenLinie
            x: Math.max(0, Math.min(flaeche.width - width, (wurzel.gewaehlt + 0.5) * wurzel.breiteJe - width / 2))
            y: -6
            z: 3
            Schrift {
                id: blase
                anchors.centerIn: parent
                text: parent.w ? parent.w.text + " · " + (parent.w.wert === null ? Sprache.t("keine Messung", "no data") : wurzel.zeige(parent.w.wert)) : ""
                groesse: Optik.klein
            }
        }
    }
    Repeater {
        model: wurzel.werte
        Schrift {
            required property var modelData
            required property int index
            visible: (wurzel.werte.length - 1 - index) % wurzel.jede === 0
            x: Math.max(0, Math.min(wurzel.width - width, (index + 0.5) * wurzel.breiteJe - width / 2))
            y: wurzel.height - 16
            text: modelData.text
            leise: true
            groesse: Optik.klein - 1
        }
    }
}
