import QtQuick
import QtQml
import qs.dienste
import qs.bausteine

// Aufklappmenü der Menüleiste (Ablage, Bearbeiten …): Zeilen mit Haken, Tastenkürzel rechts, Trennstriche.
// Die überfahrene Zeile leuchtet in der Akzentfarbe. Gewählt → gewaehlt(id); Ausgegrautes reagiert nicht.
Item {
    id: wurzel

    property var punkte: []
    signal gewaehlt(string id)

    // Platz für Haken nur, wenn ein Punkt einen haben kann.
    readonly property bool mitHaken: punkte.some(p => p.haken)
    readonly property real links: mitHaken ? 26 : 12
    readonly property bool englisch: Sprache.t("de", "en") === "en"
    function taste(t) {
        return !t ? "" : englisch ? t.replace(/Strg/g, "Ctrl").replace(/Umschalt/g, "Shift") : t;
    }
    // Breite nach dem längsten Eintrag, damit Tastenkürzel eine eigene Spalte bekommen.
    readonly property real textBreite: breiteste(texte)
    readonly property real tastenBreite: breiteste(tasten)
    function breiteste(l) {
        let b = 0;
        for (let i = 0; i < l.count; i++)
            b = Math.max(b, l.objectAt(i)?.advanceWidth ?? 0);
        return Math.ceil(b);
    }
    Instantiator {
        id: texte
        model: wurzel.punkte
        delegate: TextMetrics {
            required property var modelData
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            text: modelData.strich ? "" : Sprache.t(modelData.de, modelData.en)
        }
    }
    Instantiator {
        id: tasten
        model: wurzel.punkte
        delegate: TextMetrics {
            required property var modelData
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            text: modelData.strich ? "" : wurzel.taste(modelData.taste)
        }
    }
    implicitWidth: Math.max(200, Math.min(420, links + 2 + textBreite + (tastenBreite > 0 ? 28 + tastenBreite : 0) + 14))
    implicitHeight: spalte.height

    Column {
        id: spalte
        width: wurzel.width
        spacing: 1
        Repeater {
            model: wurzel.punkte
            Loader {
                id: platz
                required property var modelData
                width: wurzel.width
                sourceComponent: modelData.strich ? strich : zeile
                Component {
                    id: strich
                    Item {
                        height: 9
                        Rectangle {
                            x: 10
                            width: wurzel.width - 20
                            anchors.verticalCenter: parent.verticalCenter
                            height: 1
                            color: Optik.linie
                        }
                    }
                }
                Component {
                    id: zeile
                    Item {
                        id: z
                        readonly property var p: platz.modelData
                        readonly property bool hell: maus.containsMouse && !p.aus
                        height: 28
                        opacity: p.aus ? 0.42 : 1
                        activeFocusOnTab: !p.aus
                        Accessible.role: Accessible.MenuItem
                        Accessible.name: Sprache.t(p.de, p.en)
                        Accessible.onPressAction: if (!p.aus)
                            wurzel.gewaehlt(p.id)
                        Rectangle {
                            anchors.fill: parent
                            radius: Math.min(8, Optik.kartenRundung * 0.5)
                            color: z.hell ? Optik.akzent : "transparent"
                        }
                        Symbol {
                            visible: z.p.haken
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            name: "check"
                            groesse: 15
                            color: z.hell ? Optik.aufAkzent : Optik.text
                        }
                        Schrift {
                            x: wurzel.links
                            width: parent.width - x - (wurzel.tastenBreite > 0 ? wurzel.tastenBreite + 24 : 10)
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(z.p.de, z.p.en)
                            color: z.hell ? Optik.aufAkzent : Optik.text
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: wurzel.taste(z.p.taste)
                            groesse: Optik.klein
                            color: z.hell ? Qt.alpha(Optik.aufAkzent, 0.8) : Optik.leise
                        }
                        MouseArea {
                            id: maus
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: if (!z.p.aus) {
                                Klang.spiele("klick");
                                wurzel.gewaehlt(z.p.id);
                            }
                        }
                    }
                }
            }
        }
    }
}
