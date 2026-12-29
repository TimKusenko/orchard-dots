import QtQuick
import qs.dienste
import qs.bausteine

// Passwort groß anzeigen – zum Abtippen auf einem anderen Gerät: jedes Zeichen in einem eigenen Kästchen,
// darunter die Stelle, Ziffern und Zeichen farbig. Das Passwort holt das Blatt erst beim Öffnen und vergisst
// es beim Schließen, nach 30 s, beim Sperren und beim Wechsel des Eintrags.
FocusScope {
    id: wurzel

    property string eintragId: ""
    property string titel: ""
    property string klartext: ""

    anchors.fill: parent
    visible: false
    z: 95

    function oeffne(id, t) {
        eintragId = id;
        titel = t;
        klartext = "";
        Tresor.tue("zeige", { id: id }, o => {
            if (id !== wurzel.eintragId)
                return;
            wurzel.klartext = o.passwort;
            wurzel.visible = true;
            wurzel.forceActiveFocus();
            vergessen.restart();
        });
    }
    function zu() {
        klartext = "";
        eintragId = "";
        visible = false;
    }
    Keys.onEscapePressed: zu()
    Keys.onSpacePressed: zu()
    Timer {
        id: vergessen
        interval: 30000
        onTriggered: wurzel.zu()
    }
    Connections {
        target: Tresor
        function onOffenChanged() {
            wurzel.zu();
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, Math.max(320, raster.breite + 48))
        height: spalte.implicitHeight + 44
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        MouseArea {
            anchors.fill: parent
            onClicked: wurzel.zu()
        }
        Column {
            id: spalte
            x: 24
            y: 22
            width: parent.width - 48
            spacing: 16
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                stufe: "ueberschrift"
                text: wurzel.titel
            }
            Flow {
                id: raster
                // Breite: so viele Kästchen, wie nebeneinander passen (höchstens 16 je Zeile).
                readonly property int jeZeile: Math.max(1, Math.min(16, wurzel.klartext.length, Math.floor((wurzel.width - 88) / 46)))
                readonly property real breite: jeZeile * 46 - 6
                width: breite
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Repeater {
                    model: wurzel.visible ? wurzel.klartext.length : 0
                    Column {
                        required property int index
                        readonly property string zeichen: wurzel.klartext.charAt(index)
                        spacing: 2
                        Rectangle {
                            width: 40
                            height: 52
                            radius: 8
                            color: Optik.erhoben
                            border.width: 1
                            border.color: Optik.kartenLinie
                            Text {
                                anchors.centerIn: parent
                                text: parent.parent.zeichen === " " ? "␣" : parent.parent.zeichen
                                font.family: Optik.schriftFest
                                font.pixelSize: 28
                                color: /[0-9]/.test(parent.parent.zeichen) ? Optik.akzent : /[A-Za-z]/.test(parent.parent.zeichen) ? Optik.text : Optik.gut
                            }
                        }
                        Schrift {
                            width: 40
                            horizontalAlignment: Text.AlignHCenter
                            stufe: "klein"
                            text: parent.index + 1
                        }
                    }
                }
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                stufe: "klein"
                text: Sprache.t("Klick oder Esc schließt · verschwindet nach 30 s", "Click or Esc closes · disappears after 30 s")
            }
        }
    }
}
