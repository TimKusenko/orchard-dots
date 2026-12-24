import QtQuick
import Quickshell.Io

// Fragt bin/orchard-ordner nach einem Standardordner (MUSIC, PICTURES, DOCUMENTS, DOWNLOAD),
// damit alle Programme dieselben Ordner sehen – deutsch zuerst, nie neue englische Ordner.
Process {
    id: wurzel

    property string art: ""
    property string pfad: ""
    readonly property bool bereit: pfad !== ""

    command: ["orchard-ordner", art]
    running: art !== ""
    stdout: StdioCollector {
        onStreamFinished: wurzel.pfad = text.trim()
    }
}
