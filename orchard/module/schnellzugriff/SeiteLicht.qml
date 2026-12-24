import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Helligkeit, Nachtlicht mit Wärme, hell und dunkel.
ColumnLayout {
    id: wurzel

    readonly property int kalt: 6500
    readonly property int warm: 2500
    signal zurueck
    spacing: 8

    Kopf {
        titel: Sprache.t("Bildschirm", "Display")
        onZurueck: wurzel.zurueck()
    }
    Regler {
        visible: Helligkeit.da
        Layout.fillWidth: true
        implicitHeight: 42
        symbol: "light_mode"
        name: Sprache.t("Helligkeit", "Brightness")
        wert: Helligkeit.wert
        onBewegt: v => Helligkeit.setze(v)
    }
    Eintrag {
        symbol: "nightlight"
        text: Sprache.t("Nachtlicht", "Night light")
        zeile: Energie.nachtDa ? Sprache.t("Wärmere Farben für den Abend", "Warmer colours for the evening") : Sprache.t("Dafür fehlt das Programm hyprsunset", "Needs the program hyprsunset")
        an: Energie.nacht
        ruht: !Energie.nachtDa
        opacity: Energie.nachtDa ? 1 : 0.5
        onGewaehlt: Energie.nacht = !Energie.nacht
        Schalter {
            enabled: Energie.nachtDa
            an: Energie.nacht
            name: Sprache.t("Nachtlicht", "Night light")
            onUmgeschaltet: neu => Energie.nacht = neu
        }
    }
    Karte {
        Layout.fillWidth: true
        visible: Energie.nachtDa
        implicitHeight: 88
        Schrift {
            x: 14
            y: 12
            text: Sprache.t("Wärme", "Warmth")
            font.weight: Font.DemiBold
        }
        Schrift {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 12
            text: Energie.waerme + " K"
            leise: true
        }
        // Links kühl, rechts warm.
        Rectangle {
            id: bahn
            readonly property real stand: Math.max(0, Math.min(1, (wurzel.kalt - Energie.waerme) / (wurzel.kalt - wurzel.warm)))
            function nimm(x) {
                const t = Math.max(0, Math.min(1, (x - height / 2) / (width - height)));
                Einstellungen.setze("energie.nachtWaerme", Math.round((wurzel.kalt - t * (wurzel.kalt - wurzel.warm)) / 100) * 100);
            }
            x: 14
            y: 43
            width: parent.width - 28
            height: 28
            radius: 14
            activeFocusOnTab: true
            Accessible.role: Accessible.Slider
            Accessible.name: Sprache.t("Wärme", "Warmth")
            Keys.onLeftPressed: Einstellungen.setze("energie.nachtWaerme", Math.min(wurzel.kalt, Energie.waerme + 100))
            Keys.onRightPressed: Einstellungen.setze("energie.nachtWaerme", Math.max(wurzel.warm, Energie.waerme - 100))
            border.width: activeFocus ? 2 : 0
            border.color: Optik.text
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: "#dfe9ff"
                }
                GradientStop {
                    position: 0.5
                    color: "#ffd9a0"
                }
                GradientStop {
                    position: 1
                    color: "#ff9a3c"
                }
            }
            Rectangle {
                width: 22
                height: 22
                radius: 11
                y: 3
                x: 3 + bahn.stand * (bahn.width - 28)
                color: "#ffffff"
                border.width: 1
                border.color: Qt.rgba(0, 0, 0, 0.18)
            }
            MouseArea {
                anchors.fill: parent
                preventStealing: true
                onPressed: e => bahn.nimm(e.x)
                onPositionChanged: e => bahn.nimm(e.x)
            }
        }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [["hell", "light_mode", Sprache.t("Hell", "Light")], ["dunkel", "dark_mode", Sprache.t("Dunkel", "Dark")], ["automatisch", "brightness_6", Sprache.t("Auto", "Auto")]]
            Knopf {
                required property var modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 42
                radius: 21
                symbol: modelData[1]
                text: modelData[2]
                aktiv: Optik.automatisch ? modelData[0] === "automatisch" : Optik.dunkel === (modelData[0] === "dunkel")
                onGedrueckt: Einstellungen.setze("optik.modus", modelData[0])
            }
        }
    }
}
