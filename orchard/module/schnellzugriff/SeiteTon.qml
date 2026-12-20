import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Ausgänge, Eingänge und die Lautstärke jedes Programms.
ColumnLayout {
    id: wurzel

    signal zurueck
    spacing: 6
    Component.onCompleted: Ton.zuschauer++
    Component.onDestruction: Ton.zuschauer--

    Kopf {
        titel: Sprache.t("Ton", "Sound")
        onZurueck: wurzel.zurueck()
    }
    Regler {
        Layout.fillWidth: true
        implicitHeight: 42
        visible: Ton.da
        symbol: Ton.symbol
        name: Sprache.t("Lautstärke", "Volume")
        wert: Ton.stumm ? 0 : Ton.laut
        onBewegt: v => Ton.setze(v)
        onSymbolGedrueckt: Ton.stummUm()
    }
    Hinweis {
        visible: !Ton.da
        symbol: "volume_off"
        text: Sprache.t("Kein Tonausgang gefunden.", "No sound output found.")
    }
    Ueberschrift {
        visible: Ton.ausgaenge.length > 0
        text: Sprache.t("Ausgabe", "Output")
    }
    Repeater {
        model: ScriptModel {
            values: Ton.ausgaenge
        }
        Eintrag {
            required property var modelData
            symbol: Ton.geraeteSymbol(modelData)
            text: Ton.name(modelData)
            an: Ton.ausgang === modelData
            onGewaehlt: Ton.nimm(modelData)
        }
    }
    Ueberschrift {
        visible: Ton.programme.length > 0
        text: Sprache.t("Programme", "Apps")
    }
    Repeater {
        model: ScriptModel {
            values: Ton.programme
        }
        Karte {
            id: programm
            required property var modelData
            readonly property var ton: modelData.ready ? modelData.audio : null
            Layout.fillWidth: true
            implicitHeight: 72
            Schrift {
                x: 14
                y: 9
                width: parent.width - 28
                text: Ton.programmName(programm.modelData)
                font.weight: Font.DemiBold
            }
            Regler {
                x: 10
                y: 33
                width: parent.width - 20
                height: 30
                symbol: programm.ton?.muted ? "volume_off" : "volume_up"
                name: Ton.programmName(programm.modelData)
                wert: programm.ton && !programm.ton.muted ? programm.ton.volume : 0
                onBewegt: v => {
                    programm.ton.muted = false;
                    programm.ton.volume = v;
                }
                onSymbolGedrueckt: programm.ton.muted = !programm.ton.muted
            }
        }
    }
    RowLayout {
        visible: Ton.mikroDa
        Layout.fillWidth: true
        Layout.topMargin: 8
        Layout.leftMargin: 4
        Ueberschrift {
            Layout.topMargin: 0
            Layout.leftMargin: 0
            text: Sprache.t("Mikrofon", "Microphone")
        }
        Schalter {
            an: !Ton.mikroStumm
            name: Sprache.t("Mikrofon", "Microphone")
            onUmgeschaltet: Ton.mikroUm()
        }
    }
    Regler {
        visible: Ton.mikroDa
        Layout.fillWidth: true
        symbol: Ton.mikroStumm ? "mic_off" : "mic"
        name: Sprache.t("Empfindlichkeit", "Input level")
        wert: Ton.mikroStumm ? 0 : Ton.mikroLaut
        onBewegt: v => Ton.setzeMikro(v)
        onSymbolGedrueckt: Ton.mikroUm()
    }
    Repeater {
        model: ScriptModel {
            values: Ton.eingaenge
        }
        Eintrag {
            required property var modelData
            symbol: "mic"
            text: Ton.name(modelData)
            an: Ton.eingang === modelData
            onGewaehlt: Ton.nimmEingang(modelData)
        }
    }
}
