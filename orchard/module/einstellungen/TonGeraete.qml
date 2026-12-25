import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Einstellungen → Ton: Ausgabe und Eingabe wählen, Lautstärke, Lautstärke je Programm (PipeWire).
ColumnLayout {
    id: wurzel

    spacing: 4
    Component.onCompleted: Ton.zuschauer++
    Component.onDestruction: Ton.zuschauer--

    component Pegel: RowLayout {
        id: pegel
        property real wert: 0
        property bool stumm: false
        property string symbol: "volume_up"
        property string name: ""
        signal bewegt(real v)
        signal stummUm
        Layout.fillWidth: true
        Layout.leftMargin: 44
        spacing: 10
        Knopf {
            flach: true
            symbol: pegel.symbol
            Accessible.name: Sprache.t("Stumm", "Mute")
            onGedrueckt: pegel.stummUm()
        }
        Schieber {
            Layout.fillWidth: true
            name: pegel.name
            wert: pegel.stumm ? 0 : pegel.wert
            schritt: 0.05
            onBewegt: v => pegel.bewegt(v)
        }
        Schrift {
            Layout.preferredWidth: 44
            horizontalAlignment: Text.AlignRight
            leise: true
            font.features: ({ tnum: 1 })
            text: pegel.stumm ? Sprache.t("stumm", "muted") : Math.round(pegel.wert * 100) + " %"
        }
    }

    Ueberschrift {
        text: Sprache.t("Ausgabe", "Output")
    }
    Schrift {
        visible: Ton.ausgaenge.length === 0
        Layout.leftMargin: 44
        leise: true
        text: Sprache.t("Kein Ausgabegerät gefunden.", "No output device found.")
    }
    Repeater {
        model: ScriptModel {
            values: Ton.ausgaenge
        }
        Zeile {
            id: aus
            required property var modelData
            klickbar: true
            symbol: Ton.geraeteSymbol(modelData)
            an: Ton.ausgang === modelData
            titel: Ton.name(modelData)
            onGewaehlt: Ton.nimm(modelData)
            Symbol {
                visible: aus.an
                name: "check"
                color: Optik.akzent
            }
        }
    }
    Pegel {
        visible: Ton.da
        symbol: Ton.symbol
        name: Sprache.t("Lautstärke", "Volume")
        wert: Ton.laut
        stumm: Ton.stumm
        onBewegt: v => Ton.setze(v)
        onStummUm: Ton.stummUm()
    }

    Ueberschrift {
        text: Sprache.t("Eingabe", "Input")
    }
    Schrift {
        visible: Ton.eingaenge.length === 0
        Layout.leftMargin: 44
        leise: true
        text: Sprache.t("Kein Mikrofon gefunden.", "No microphone found.")
    }
    Repeater {
        model: ScriptModel {
            values: Ton.eingaenge
        }
        Zeile {
            id: ein
            required property var modelData
            klickbar: true
            symbol: "mic"
            an: Ton.eingang === modelData
            titel: Ton.name(modelData)
            onGewaehlt: Ton.nimmEingang(modelData)
            Symbol {
                visible: ein.an
                name: "check"
                color: Optik.akzent
            }
        }
    }
    Pegel {
        visible: Ton.mikroDa
        symbol: Ton.mikroStumm ? "mic_off" : "mic"
        name: Sprache.t("Eingangspegel", "Input level")
        wert: Ton.mikroLaut
        stumm: Ton.mikroStumm
        onBewegt: v => Ton.setzeMikro(v)
        onStummUm: Ton.mikroUm()
    }

    Ueberschrift {
        text: Sprache.t("Programme", "Apps")
    }
    Schrift {
        visible: Ton.programme.length === 0
        Layout.leftMargin: 44
        leise: true
        text: Sprache.t("Gerade gibt kein Programm Ton aus.", "No app is playing sound right now.")
    }
    Repeater {
        model: ScriptModel {
            values: Ton.programme
        }
        ColumnLayout {
            id: programm
            required property var modelData
            readonly property var ton: modelData.ready ? modelData.audio : null
            Layout.fillWidth: true
            spacing: 0
            Zeile {
                symbol: "music_note"
                titel: Ton.programmName(programm.modelData)
            }
            Pegel {
                visible: programm.ton !== null
                symbol: programm.ton && programm.ton.muted ? "volume_off" : "volume_up"
                name: Ton.programmName(programm.modelData)
                wert: programm.ton ? programm.ton.volume : 0
                stumm: programm.ton ? programm.ton.muted : false
                onBewegt: v => {
                    if (!programm.ton)
                        return;
                    programm.ton.muted = false;
                    programm.ton.volume = v;
                }
                onStummUm: if (programm.ton)
                    programm.ton.muted = !programm.ton.muted
            }
        }
    }
}
