import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Live-Vorschau der Optik auf dem eigenen Hintergrundbild, darunter fertige Vorlagen.
Column {
    id: wurzel
    spacing: 12

    readonly property var vorlagen: [
        { de: "Klar", en: "Clear", w: { material: "glas", stufe: "glas", durchsichtig: 88, unschaerfe: 30, brechung: 70, glanz: 75, saettigung: 140, farbton: 0, karten: 40 } },
        { de: "Ausgewogen", en: "Balanced", w: { material: "glas", stufe: "glas", durchsichtig: 65, unschaerfe: 55, brechung: 45, glanz: 55, saettigung: 135, farbton: 8, karten: 45 } },
        { de: "Milchig", en: "Frosted", w: { material: "glas", stufe: "glas", durchsichtig: 52, unschaerfe: 88, brechung: 25, glanz: 40, saettigung: 115, farbton: 0, karten: 60 } },
        { de: "Farbig", en: "Tinted", w: { material: "glas", stufe: "glas", durchsichtig: 72, unschaerfe: 65, brechung: 45, glanz: 60, saettigung: 190, farbton: 38, karten: 45 } },
        { de: "Tief", en: "Deep", w: { material: "glas", stufe: "glas", durchsichtig: 30, unschaerfe: 70, brechung: 40, glanz: 35, saettigung: 130, farbton: 4, karten: 35 } },
        { de: "Sparsam", en: "Light on power", w: { material: "glas", stufe: "schlicht", karten: 45 } }
    ]
    function passt(v) {
        return Object.keys(v.w).every(k => Einstellungen.wert("optik." + k) === v.w[k]);
    }

    ClippingRectangle {
        id: buehne
        radius: Math.max(8, Optik.kartenRundung - 4)
        color: "transparent"
        width: parent.width
        height: 210
        Image {
            id: bild
            anchors.fill: parent
            source: Bild.quelle
            sourceSize: Qt.size(900, 506)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Flaeche {
            id: probe
            x: 28
            y: 24
            width: 300
            height: 162
            // Der Ausschnitt entspricht dem Bild dahinter, auch wenn es oben und unten beschnitten ist.
            readonly property real bildH: Math.max(buehne.height, buehne.width * 9 / 16)
            ortX: x
            ortY: y + (bildH - buehne.height) / 2
            schirmB: buehne.width
            schirmH: bildH
            Schrift {
                x: 20
                y: 16
                text: new Date().toLocaleTimeString(Sprache.gebiet, "HH:mm")
                groesse: 38
                font.weight: Font.Bold
            }
            Schrift {
                x: 20
                y: 62
                leise: true
                text: Sprache.t("So sehen deine Flächen aus", "This is how your panels look")
            }
            Karte {
                x: 14
                y: 92
                width: 272
                height: 56
                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    Repeater {
                        model: ["wifi", "bluetooth", "dark_mode", "music_note"]
                        Rectangle {
                            required property string modelData
                            required property int index
                            width: 40
                            height: 40
                            radius: 20
                            color: index < 2 ? Optik.akzent : Optik.beruehrt
                            Symbol {
                                anchors.centerIn: parent
                                name: parent.modelData
                                voll: true
                                color: parent.index < 2 ? Optik.aufAkzent : Optik.text
                            }
                        }
                    }
                }
            }
        }
        Flaeche {
            visible: x + width < buehne.width - 20
            x: 360
            y: 70
            width: 190
            height: 70
            radius: height / 2
            deckung: Optik.decke("leiste")
            ortX: x
            ortY: y + (probe.bildH - buehne.height) / 2
            schirmB: buehne.width
            schirmH: probe.bildH
            Schrift {
                anchors.centerIn: parent
                text: Optik.farbig ? Sprache.t("Farbe", "Colour") : Sprache.t("Glas", "Glass")
                groesse: 19
                font.weight: Font.DemiBold
            }
        }
    }
    Flow {
        width: parent.width
        spacing: 8
        Repeater {
            model: wurzel.vorlagen
            Knopf {
                required property var modelData
                text: Sprache.t(modelData.de, modelData.en)
                aktiv: wurzel.passt(modelData)
                onGedrueckt: {
                    for (const k in modelData.w)
                        Einstellungen.setze("optik." + k, modelData.w[k]);
                }
            }
        }
    }
}
