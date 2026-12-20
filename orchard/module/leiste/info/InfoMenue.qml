import QtQuick
import QtQml
import Quickshell
import qs.dienste
import qs.bausteine

// Menü eines Programmsymbols im eigenen Glas statt im fremden Kasten. Untermenüs öffnen an derselben Stelle.
Item {
    id: wurzel

    property var menue: null
    property var weg: [] // geöffnete Untermenüs
    readonly property var eintraege: (weg.length > 0 ? tiefe.objectAt(tiefe.count - 1) : oeffner)?.children?.values ?? []
    signal fertig
    implicitWidth: 230
    implicitHeight: reihe.height

    QsMenuOpener {
        id: oeffner
        menu: wurzel.menue
    }
    // Die oberen Ebenen bleiben offen, sonst verfallen ihre Untermenüs.
    Instantiator {
        id: tiefe
        model: ScriptModel {
            values: wurzel.weg
        }
        QsMenuOpener {
            required property var modelData
            menu: modelData
        }
    }
    component Zeile: Item {
        id: zeile
        property string text
        property string links // Symbol davor
        property string bild
        property string rechts
        signal gedrueckt
        width: wurzel.width
        height: 32
        opacity: enabled ? 1 : 0.4
        activeFocusOnTab: true
        Accessible.role: Accessible.MenuItem
        Accessible.name: text
        Rectangle {
            anchors.fill: parent
            radius: Math.min(height / 2, Optik.kartenRundung * 0.7)
            color: maus.containsMouse ? Optik.beruehrt : "transparent"
        }
        Symbol {
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            name: zeile.links
            groesse: 16
            color: Optik.akzent
        }
        Image {
            visible: zeile.bild !== "" && zeile.links === ""
            x: 9
            anchors.verticalCenter: parent.verticalCenter
            width: 16
            height: 16
            sourceSize: Qt.size(32, 32)
            source: zeile.bild
        }
        Schrift {
            x: 33
            width: parent.width - 33 - (zeile.rechts === "" ? 10 : 30)
            anchors.verticalCenter: parent.verticalCenter
            text: zeile.text
        }
        Symbol {
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            name: zeile.rechts
            groesse: 16
            color: Optik.leise
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: zeile.gedrueckt()
        }
    }
    Column {
        id: reihe
        width: parent.width
        spacing: 1
        Zeile {
            visible: wurzel.weg.length > 0
            links: "arrow_back"
            text: Sprache.t("Zurück", "Back")
            onGedrueckt: wurzel.weg = wurzel.weg.slice(0, -1)
        }
        Repeater {
            model: wurzel.eintraege
            Loader {
                id: platz
                required property var modelData
                sourceComponent: modelData.isSeparator ? strich : eintrag
                Component {
                    id: strich
                    Item {
                        width: wurzel.width
                        height: 9
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width - 18
                            height: 1
                            color: Optik.linie
                        }
                    }
                }
                Component {
                    id: eintrag
                    Zeile {
                        readonly property var e: platz.modelData
                        enabled: e.enabled
                        text: e.text.replace(/_(?!_)/, "")
                        links: e.buttonType !== QsMenuButtonType.None && e.checkState === Qt.Checked ? "check" : ""
                        bild: e.icon
                        rechts: e.hasChildren ? "chevron_right" : ""
                        onGedrueckt: {
                            if (e.hasChildren) {
                                wurzel.weg = wurzel.weg.concat([e]);
                            } else {
                                e.triggered();
                                wurzel.fertig();
                            }
                        }
                    }
                }
            }
        }
    }
}
