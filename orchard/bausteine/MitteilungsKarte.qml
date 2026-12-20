import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste

// Eine Mitteilung. Klick löst die Standardaktion aus, Wischen nach rechts räumt sie weg.
Item {
    id: wurzel

    property var m: null
    property alias beruehrt: schwebt.hovered
    signal weg

    implicitHeight: spalte.implicitHeight + 22
    opacity: 1 - Math.min(1, Math.abs(karte.x) / width)

    function bild() {
        // Quickshell verpackt Dateipfade als Symbolnamen.
        const i = (m?.image || m?.appIcon || "").replace(/^image:\/\/icon\//, "");
        if (i === "")
            return "";
        return i.startsWith("/") ? Bild.url(i) : /^(file|image):/.test(i) ? i : i.includes(":") ? "" : Quickshell.iconPath(i, true);
    }

    HoverHandler {
        id: schwebt
    }
    Karte {
        id: karte
        width: parent.width
        height: parent.height
        Behavior on x {
            enabled: !zug.active
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        DragHandler {
            id: zug
            yAxis.enabled: false
            xAxis.minimum: 0
            onActiveChanged: if (!active) {
                if (karte.x > wurzel.width * 0.35)
                    wurzel.weg();
                else
                    karte.x = 0;
            }
        }
        TapHandler {
            onTapped: {
                const a = wurzel.m?.actions.find(x => x.identifier === "default");
                if (a)
                    a.invoke();
                wurzel.weg();
            }
        }
        Image {
            id: bildchen
            x: 11
            y: 11
            width: source == "" ? 0 : 34
            height: 34
            sourceSize: Qt.size(68, 68)
            source: wurzel.bild()
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        ColumnLayout {
            id: spalte
            anchors {
                left: bildchen.right
                right: parent.right
                leftMargin: bildchen.width > 0 ? 10 : 2
                rightMargin: 11
            }
            y: 11
            spacing: 2
            RowLayout {
                Layout.fillWidth: true
                Schrift {
                    Layout.fillWidth: true
                    text: wurzel.m?.summary ?? ""
                    font.weight: Font.DemiBold
                }
                Schrift {
                    visible: !schwebt.hovered
                    text: wurzel.m?.appName ?? ""
                    leise: true
                    groesse: Optik.klein
                    Layout.maximumWidth: 90
                }
                Symbol {
                    visible: schwebt.hovered
                    name: "close"
                    groesse: 16
                    TapHandler {
                        onTapped: wurzel.weg()
                    }
                }
            }
            Schrift {
                visible: text !== ""
                Layout.fillWidth: true
                // Manche Programme schicken trotzdem Auszeichnung mit.
                text: (wurzel.m?.body ?? "").replace(/<[^>]*>/g, "").trim()
                wrapMode: Text.Wrap
                maximumLineCount: 4
                leise: true
            }
            Flow {
                visible: aktionen.count > 0
                Layout.fillWidth: true
                Layout.topMargin: 6
                spacing: 6
                Repeater {
                    id: aktionen
                    model: wurzel.m?.actions.filter(a => a.identifier !== "default" && a.text !== "") ?? []
                    Knopf {
                        required property var modelData
                        implicitHeight: 28
                        text: modelData.text
                        onGedrueckt: modelData.invoke()
                    }
                }
            }
        }
    }
}
