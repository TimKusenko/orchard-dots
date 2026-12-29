import QtQuick
import qs.dienste
import qs.bausteine

// Schwebende Leiste mit den Zeichenwerkzeugen, Farben und Strichstärke. Gemeinsam für Vorschau und Aufnahme.
Rectangle {
    id: wurzel

    property string werkzeug: "auswahl"
    property var werkzeuge: ["auswahl", "markieren", "text", "notiz", "rechteck", "ellipse", "pfeil", "linie", "stift", "unterschrift"]
    property color farbe: "#e5484d"
    property real breite: 2
    property bool rueckgaengig: false
    property bool loeschbar: false
    readonly property var farben: ["#e5484d", "#f28a1c", "#ffd84a", "#2fb36b", "#3b7be8", "#8b5cf6", "#111111", "#ffffff"]
    readonly property var namen: ({
            auswahl: ["arrow_selector_tool", "Auswählen", "Select"],
            markieren: ["ink_highlighter", "Hervorheben", "Highlight"],
            text: ["title", "Text", "Text"],
            notiz: ["sticky_note_2", "Notiz", "Note"],
            rechteck: ["rectangle", "Rechteck", "Rectangle"],
            ellipse: ["circle", "Ellipse", "Ellipse"],
            pfeil: ["arrow_outward", "Pfeil", "Arrow"],
            linie: ["horizontal_rule", "Linie", "Line"],
            stift: ["draw", "Zeichnen", "Draw"],
            unterschrift: ["signature", "Unterschrift", "Signature"],
            unkenntlich: ["blur_on", "Unkenntlich machen", "Redact"],
            zuschneiden: ["crop", "Zuschneiden", "Crop"]
        })
    signal gewaehlt(string w)
    signal farbeGewaehlt(color f)
    signal breiteGewaehlt(real b)
    signal zurueck
    signal loeschen

    implicitWidth: reihe.implicitWidth + 16
    implicitHeight: 46
    radius: height / 2
    color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.07)) : "#ffffff"
    border.width: 1
    border.color: Optik.linie

    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: 2
        Repeater {
            model: wurzel.werkzeuge
            Knopf {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                flach: true
                aktiv: wurzel.werkzeug === modelData
                symbol: wurzel.namen[modelData][0]
                Accessible.name: Sprache.t(wurzel.namen[modelData][1], wurzel.namen[modelData][2])
                onGedrueckt: wurzel.gewaehlt(modelData)
                ToolTipText {
                    zeigen: parent.beruehrt
                    text: Sprache.t(wurzel.namen[parent.modelData][1], wurzel.namen[parent.modelData][2])
                }
            }
        }
        Rectangle {
            width: 1
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            color: Optik.linie
        }
        Item {
            width: 6
            height: 1
        }
        Repeater {
            model: wurzel.farben
            Rectangle {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                width: 22
                height: 22
                radius: 11
                color: modelData
                border.width: Qt.colorEqual(wurzel.farbe, modelData) ? 3 : 1
                border.color: Qt.colorEqual(wurzel.farbe, modelData) ? Optik.akzent : Optik.linie
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t("Farbe", "Colour") + " " + modelData
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -2
                    onClicked: wurzel.farbeGewaehlt(parent.modelData)
                }
            }
        }
        Item {
            width: 6
            height: 1
        }
        // Strichstärke: drei Stufen
        Repeater {
            model: [1, 2.5, 5]
            Knopf {
                required property real modelData
                anchors.verticalCenter: parent.verticalCenter
                flach: true
                aktiv: Math.abs(wurzel.breite - modelData) < 0.01
                implicitWidth: 30
                Accessible.name: Sprache.t("Strichstärke", "Line width") + " " + modelData
                onGedrueckt: wurzel.breiteGewaehlt(modelData)
                Rectangle {
                    anchors.centerIn: parent
                    width: 14
                    height: Math.max(1.5, parent.modelData * 1.4)
                    radius: height / 2
                    color: parent.aktiv ? Optik.aufAkzent : Optik.text
                }
            }
        }
        Rectangle {
            width: 1
            height: 24
            anchors.verticalCenter: parent.verticalCenter
            color: Optik.linie
        }
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            flach: true
            symbol: "delete"
            enabled: wurzel.loeschbar
            Accessible.name: Sprache.t("Auswahl löschen", "Delete selection")
            onGedrueckt: wurzel.loeschen()
        }
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            flach: true
            symbol: "undo"
            enabled: wurzel.rueckgaengig
            Accessible.name: Sprache.t("Widerrufen", "Undo")
            onGedrueckt: wurzel.zurueck()
        }
    }

    // Kleiner Hinweis über einem Knopf
    component ToolTipText: Rectangle {
        property bool zeigen: false
        property alias text: t.text
        visible: zeigen
        opacity: zeigen ? 1 : 0
        y: -height - 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: t.implicitWidth + 16
        height: 26
        radius: 13
        z: 10
        color: Optik.dunkel ? "#2c2e35" : "#2a2b30"
        Schrift {
            id: t
            anchors.centerIn: parent
            color: "#ffffff"
            stufe: "klein"
            leise: false
        }
    }
}
