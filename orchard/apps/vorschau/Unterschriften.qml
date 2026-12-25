import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "../dateien" as D

// Gespeicherte Unterschriften (gezeichnet, als Striche) und das Blatt zum Zeichnen einer neuen.
// Liegen in ~/.local/share/orchard/unterschriften.json – nur auf diesem Gerät.
// waehle() öffnet die Auswahl; gewaehlt(u) mit u = { zuege, verhaeltnis, farbe }.
D.Blatt {
    id: wurzel

    property var liste: []
    readonly property string datei: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/orchard/unterschriften.json"
    property bool zeichnet: false
    property var zuege: []
    property color tinte: "#1a3a8a"
    signal gewaehlt(var u)

    titel: zeichnet ? Sprache.t("Neue Unterschrift", "New signature") : Sprache.t("Unterschrift wählen", "Choose a signature")
    breite: 520

    function waehle() {
        zeichnet = liste.length === 0;
        zuege = [];
        auf();
    }
    function speichern() {
        if (zuege.length === 0)
            return;
        // Auf den eigenen Kasten (0…1) bringen
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
        for (const z of zuege)
            for (const p of z)
                x0 = Math.min(x0, p[0]), y0 = Math.min(y0, p[1]), x1 = Math.max(x1, p[0]), y1 = Math.max(y1, p[1]);
        const b = Math.max(1, x1 - x0), h = Math.max(1, y1 - y0);
        const u = { zuege: zuege.map(z => z.map(p => [+((p[0] - x0) / b).toFixed(4), +((p[1] - y0) / h).toFixed(4)])), verhaeltnis: b / h, farbe: String(tinte) };
        liste = liste.concat([u]);
        ablage.setText(JSON.stringify(liste));
        zu();
        gewaehlt(u);
    }
    function entferne(i) {
        const l = liste.slice();
        l.splice(i, 1);
        liste = l;
        ablage.setText(JSON.stringify(liste));
    }

    FileView {
        id: ablage
        path: wurzel.datei
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const l = JSON.parse(text());
                wurzel.liste = Array.isArray(l) ? l : [];
            } catch (e) {
                wurzel.liste = [];
            }
        }
    }
    Process {
        running: true
        command: ["mkdir", "-p", wurzel.datei.slice(0, wurzel.datei.lastIndexOf("/"))]
    }

    // Auswahl der gespeicherten
    Column {
        visible: !wurzel.zeichnet
        width: parent.width
        spacing: 8
        Repeater {
            model: wurzel.liste
            Rectangle {
                id: zeile
                required property var modelData
                required property int index
                width: parent.width
                height: 74
                radius: 12
                color: zeileMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                border.width: 1
                border.color: Optik.kartenLinie
                MouseArea {
                    id: zeileMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        wurzel.zu();
                        wurzel.gewaehlt(zeile.modelData);
                    }
                }
                Rectangle {
                    x: 10
                    y: 8
                    width: parent.width - 70
                    height: parent.height - 16
                    radius: 8
                    color: "#ffffff"
                    Item {
                        anchors.centerIn: parent
                        height: parent.height - 12
                        width: Math.min(parent.width - 20, height * zeile.modelData.verhaeltnis)
                        Zeichen {
                            an: ({ art: "unterschrift", x: 0, y: 0, b: 1, h: 1, zuege: zeile.modelData.zuege, farbe: zeile.modelData.farbe, breite: 1.4 })
                        }
                    }
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    flach: true
                    symbol: "delete"
                    Accessible.name: Sprache.t("Unterschrift löschen", "Delete signature")
                    onGedrueckt: wurzel.entferne(zeile.index)
                }
            }
        }
        Knopf {
            symbol: "add"
            text: Sprache.t("Neue Unterschrift …", "New signature …")
            onGedrueckt: {
                wurzel.zuege = [];
                wurzel.zeichnet = true;
            }
        }
    }

    // Zeichnen
    Column {
        visible: wurzel.zeichnet
        width: parent.width
        spacing: 10
        Schrift {
            width: parent.width
            text: Sprache.t("Mit Maus oder Touchpad auf der Linie unterschreiben.", "Sign on the line with the mouse or touchpad.")
            leise: true
            wrapMode: Text.Wrap
        }
        Rectangle {
            id: block
            width: parent.width
            height: 180
            radius: 12
            color: "#ffffff"
            border.width: 1
            border.color: Optik.linie
            Rectangle {
                x: 24
                y: parent.height - 46
                width: parent.width - 48
                height: 1.5
                color: "#c9ccd3"
            }
            Schrift {
                x: 26
                y: parent.height - 40
                text: "×"
                color: "#9aa0aa"
            }
            Canvas {
                id: tafel
                anchors.fill: parent
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.strokeStyle = wurzel.tinte;
                    c.lineWidth = 2.6;
                    c.lineCap = "round";
                    c.lineJoin = "round";
                    c.beginPath();
                    for (const z of wurzel.zuege)
                        z.forEach((p, i) => i === 0 ? c.moveTo(p[0], p[1]) : c.lineTo(p[0], p[1]));
                    c.stroke();
                }
                Connections {
                    target: wurzel
                    function onZuegeChanged() {
                        tafel.requestPaint();
                    }
                    function onTinteChanged() {
                        tafel.requestPaint();
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                onPressed: m => wurzel.zuege = wurzel.zuege.concat([[[m.x, m.y]]])
                onPositionChanged: m => {
                    const l = wurzel.zuege.slice(), z = l[l.length - 1];
                    l[l.length - 1] = z.concat([[m.x, m.y]]);
                    wurzel.zuege = l;
                }
            }
        }
        Row {
            spacing: 8
            Repeater {
                model: ["#1a3a8a", "#111111", "#2f6b3a"]
                Rectangle {
                    required property string modelData
                    width: 26
                    height: 26
                    radius: 13
                    color: modelData
                    border.width: Qt.colorEqual(wurzel.tinte, modelData) ? 3 : 0
                    border.color: Optik.akzent
                    MouseArea {
                        anchors.fill: parent
                        onClicked: wurzel.tinte = parent.modelData
                    }
                }
            }
        }
        Item {
            width: parent.width
            height: 40
            Knopf {
                anchors.left: parent.left
                flach: true
                text: Sprache.t("Löschen", "Clear")
                enabled: wurzel.zuege.length > 0
                onGedrueckt: wurzel.zuege = []
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                Knopf {
                    flach: true
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: wurzel.liste.length > 0 ? wurzel.zeichnet = false : wurzel.zu()
                }
                Knopf {
                    aktiv: true
                    symbol: "check"
                    text: Sprache.t("Sichern", "Save")
                    enabled: wurzel.zuege.length > 0
                    onGedrueckt: wurzel.speichern()
                }
            }
        }
    }
}
