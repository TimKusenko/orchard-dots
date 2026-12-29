import QtQuick
import qs.dienste
import qs.bausteine

// Kopf der Seite „Sicherheit“: Sicherheitswert 0–100 mit ruhigem Ring und drei Kacheln (Schwach, Mehrfach, Alt),
// die zugleich die Liste filtern. Gerechnet wird ohne Passwörter, nur aus Stufe, Doppelt-Zahl und Alter der Liste.
Item {
    id: wurzel

    property string art: "" // "" | schwach | doppelt | alt
    signal gewaehlt(string art)

    readonly property var p: Tresor.pruefung
    readonly property color ton: p.wert >= 90 ? Optik.gut : p.wert >= 60 ? "#e0a030" : Optik.warnung
    implicitHeight: spalte.implicitHeight + 20

    Column {
        id: spalte
        x: 4
        y: 4
        width: parent.width - 8
        spacing: 10

        Row {
            spacing: 12
            width: parent.width
            // Ring: malt nur, wenn sich der Wert ändert.
            Canvas {
                id: ring
                width: 52
                height: 52
                readonly property real anteil: wurzel.p.wert / 100
                readonly property color farbe: wurzel.ton
                onAnteilChanged: requestPaint()
                onFarbeChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d");
                    c.reset();
                    c.lineWidth = 5;
                    c.lineCap = "round";
                    c.strokeStyle = Optik.beruehrt;
                    c.beginPath();
                    c.arc(26, 26, 22, 0, Math.PI * 2);
                    c.stroke();
                    if (anteil > 0) {
                        c.strokeStyle = farbe;
                        c.beginPath();
                        c.arc(26, 26, 22, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * anteil);
                        c.stroke();
                    }
                }
                Schrift {
                    anchors.centerIn: parent
                    text: wurzel.p.wert
                    stufe: "ueberschrift"
                    font.features: ({ tnum: 1 })
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 64
                spacing: 1
                Schrift {
                    width: parent.width
                    stufe: "ueberschrift"
                    text: wurzel.p.wert >= 90 ? Sprache.t("Sehr gut", "Excellent") : wurzel.p.wert >= 60 ? Sprache.t("Geht besser", "Could be better") : Sprache.t("Handeln nötig", "Needs attention")
                }
                Schrift {
                    width: parent.width
                    stufe: "klein"
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    text: Sprache.t((wurzel.p.mitPw - Tresor.filtere("sicherheit", "", "").length) + " von " + wurzel.p.mitPw + " Passwörtern ohne Befund", (wurzel.p.mitPw - Tresor.filtere("sicherheit", "", "").length) + " of " + wurzel.p.mitPw + " passwords without issues")
                }
            }
        }
        Row {
            id: kacheln
            width: parent.width
            spacing: 6
            Repeater {
                model: [["schwach", "lock_open", "Schwach", "Weak"], ["doppelt", "content_copy", "Mehrfach", "Reused"], ["alt", "history", "Alt", "Old"]]
                Rectangle {
                    id: kachel
                    required property var modelData
                    readonly property bool an: wurzel.art === modelData[0]
                    readonly property int zahl: wurzel.p[modelData[0]]
                    width: (kacheln.width - 12) / 3
                    height: 58
                    radius: Optik.kartenRundung
                    color: an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.26 : 0.16) : maus.containsMouse ? Optik.beruehrt : Optik.erhoben
                    border.width: 1
                    border.color: an ? Qt.alpha(Optik.akzent, 0.5) : Optik.kartenLinie
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: Sprache.t(modelData[2], modelData[3]) + ": " + zahl
                    Keys.onSpacePressed: wurzel.gewaehlt(kachel.an ? "" : kachel.modelData[0])
                    Keys.onReturnPressed: wurzel.gewaehlt(kachel.an ? "" : kachel.modelData[0])
                    Fokusring {
                        rundung: Optik.kartenRundung
                    }
                    Symbol {
                        x: 10
                        y: 9
                        name: kachel.modelData[1]
                        groesse: 15
                        color: kachel.zahl > 0 ? Optik.warnung : Optik.leise
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        y: 6
                        text: kachel.zahl
                        stufe: "ueberschrift"
                        color: kachel.zahl > 0 ? Optik.text : Optik.leise
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        x: 10
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 8
                        width: parent.width - 20
                        text: Sprache.t(kachel.modelData[2], kachel.modelData[3])
                        stufe: "klein"
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.gewaehlt(kachel.an ? "" : kachel.modelData[0])
                    }
                }
            }
        }
    }
}
