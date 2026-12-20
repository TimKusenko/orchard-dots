import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Ein Gerät in der Übersicht.
Item {
    id: wurzel

    property var g: ({})
    readonly property var warnungen: g.warnungen ?? []
    readonly property bool geprueft: g.bereit !== undefined
    readonly property bool schlecht: geprueft && (!g.bereit || warnungen.length > 0)
    signal gewaehlt

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (g.name ?? "") + (schlecht ? " – " + stand.text : "")
    Accessible.onPressAction: gewaehlt()
    Keys.onReturnPressed: gewaehlt()
    Keys.onSpacePressed: gewaehlt()

    Karte {
        anchors.fill: parent
        anchors.rightMargin: 12
        anchors.bottomMargin: 12
        color: maus.containsMouse ? Optik.beruehrt : Optik.erhoben
        border.width: wurzel.activeFocus ? 2 : wurzel.schlecht ? 1 : 0
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.warnung

        Symbol {
            id: bild
            x: 14
            y: 13
            name: Infra.art(wurzel.g.art).symbol
            groesse: 22
            color: wurzel.schlecht ? Optik.warnung : Optik.akzent
        }
        Schrift {
            id: name
            anchors {
                left: bild.right
                right: punkt.left
                leftMargin: 10
                rightMargin: 8
                verticalCenter: bild.verticalCenter
            }
            text: wurzel.g.name ?? ""
            font.weight: Font.DemiBold
        }
        Rectangle {
            id: punkt
            anchors.right: parent.right
            anchors.rightMargin: 15
            anchors.verticalCenter: bild.verticalCenter
            width: 9
            height: 9
            radius: 4.5
            color: !wurzel.geprueft ? Optik.leise : wurzel.schlecht ? Optik.warnung : Optik.gut
        }
        Schrift {
            id: stand
            anchors {
                left: parent.left
                right: parent.right
                top: bild.bottom
                leftMargin: 15
                rightMargin: 15
                topMargin: 8
            }
            readonly property string fehler: wurzel.geprueft && !wurzel.g.bereit ? Sprache.t(wurzel.g.fehler ?? "", wurzel.g.error ?? "") : ""
            text: !wurzel.geprueft ? Sprache.t("Noch nicht geprüft", "Not checked yet") : fehler !== "" ? fehler : wurzel.warnungen.length > 0 ? wurzel.warnungen.map(w => Infra.text(w)).join("\n") : ""
            visible: text !== ""
            color: wurzel.geprueft ? Optik.warnung : Optik.leise
            groesse: Optik.klein
            wrapMode: Text.Wrap
            maximumLineCount: fehler !== "" ? 4 : 2
        }
        // Platz für höchstens vier Werte; bei Warnungen rücken sie nach unten und es werden zwei.
        GridLayout {
            anchors {
                left: parent.left
                right: parent.right
                bottom: kurve.top
                leftMargin: 15
                rightMargin: 15
                bottomMargin: 6
            }
            columns: 2
            rowSpacing: 4
            columnSpacing: 12
            visible: stand.fehler === ""
            Repeater {
                model: Infra.zeilen(wurzel.g).filter(z => ["system", "laufzeit"].indexOf(z[2]) < 0).slice(0, wurzel.warnungen.length > 0 ? 2 : 4)
                ColumnLayout {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 0
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData[0]
                        leise: true
                        groesse: Optik.klein - 1
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: modelData[1]
                        font.weight: Font.DemiBold
                    }
                }
            }
        }
        Kurve {
            id: kurve
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 12
            }
            height: 26
            opacity: 0.8
            punkte: Infra.verlauf[wurzel.g.id] ?? []
            hoechstens: Infra.werte[Infra.art(wurzel.g.art).kurve]?.[3] === "%" ? 100 : 0
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                Klang.spiele("klick");
                wurzel.gewaehlt();
            }
        }
    }
}
