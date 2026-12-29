import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Anklickbare Zeile in einer Liste.
Rectangle {
    id: wurzel

    property string symbol: ""
    property string initialen: "" // Kennzeichen im Kreis statt Symbol, z. B. bei Kunden
    property string titel: ""
    property string text: ""
    property string wert: ""
    property string neben: ""
    property string zustand: ""
    property color ton: Optik.text
    property string knopf: "" // z. B. „Jetzt eintragen": rechts mit Pfeil, damit man sieht, dass es weitergeht
    signal gewaehlt

    Layout.fillWidth: true
    implicitWidth: 300
    implicitHeight: 54
    radius: Math.max(6, Optik.rundung - 6)
    color: maus.containsMouse ? Optik.beruehrt : Optik.erhoben
    border.width: activeFocus ? 2 : 0
    border.color: Optik.akzent
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: [titel, text, wert, zustand !== "" ? Geschaeft.name(zustand) : ""].join(" ")
    Accessible.onPressAction: wurzel.gewaehlt()
    Keys.onReturnPressed: wurzel.gewaehlt()
    Keys.onSpacePressed: wurzel.gewaehlt()

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: wurzel.gewaehlt()
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        spacing: 12
        Rectangle {
            visible: wurzel.initialen !== ""
            implicitWidth: 34
            implicitHeight: 34
            radius: 17
            color: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.16)
            Schrift {
                anchors.centerIn: parent
                text: wurzel.initialen
                color: Optik.akzent
                stufe: "klein"
                font.weight: Font.DemiBold
            }
        }
        Symbol {
            visible: wurzel.symbol !== ""
            name: wurzel.symbol
            color: wurzel.ton
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Schrift {
                Layout.fillWidth: true
                text: wurzel.titel
                color: wurzel.ton
            }
            Schrift {
                Layout.fillWidth: true
                visible: text !== ""
                text: wurzel.text
                stufe: "klein"
            }
        }
        Row {
            visible: wurzel.knopf !== ""
            spacing: 2
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.knopf
                color: Optik.akzent
                font.weight: Font.DemiBold
            }
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "chevron_right"
                color: Optik.akzent
            }
        }
        Marke {
            visible: wurzel.zustand !== ""
            zustand: wurzel.zustand
        }
        ColumnLayout {
            visible: wurzel.wert !== "" || wurzel.neben !== ""
            Layout.minimumWidth: 90
            spacing: 1
            Schrift {
                Layout.alignment: Qt.AlignRight
                visible: text !== ""
                text: wurzel.wert
            }
            Schrift {
                Layout.alignment: Qt.AlignRight
                visible: text !== ""
                text: wurzel.neben
                stufe: "klein"
            }
        }
    }
}
