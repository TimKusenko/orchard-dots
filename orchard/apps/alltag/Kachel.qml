import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Karte für einen Bereich: Symbol in Farbe, Titel, rechts ein leiser Verweis („Alle ›“), darunter der Inhalt.
Karte {
    id: wurzel

    property string symbol: ""
    property string titel: ""
    property color ton: Optik.akzent
    property string verweis: "" // z. B. „Alle“: Klick führt zum Bereich
    default property alias inhalt: spalte.data
    property int innen: 16
    signal verweisGewaehlt

    Layout.fillWidth: true
    implicitHeight: spalte.implicitHeight + kopf.height + innen * 2 + 8
    implicitWidth: 280

    RowLayout {
        id: kopf
        x: wurzel.innen
        y: wurzel.innen - 2
        width: parent.width - wurzel.innen * 2
        height: 26
        spacing: 8
        Rectangle {
            Layout.preferredWidth: 26
            Layout.preferredHeight: 26
            radius: 8
            color: Qt.alpha(wurzel.ton, 0.16)
            Symbol {
                anchors.centerIn: parent
                name: wurzel.symbol
                groesse: 16
                color: wurzel.ton
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: wurzel.titel
            font.weight: Font.DemiBold
        }
        Item {
            visible: wurzel.verweis !== ""
            Layout.preferredWidth: verweisText.implicitWidth + 16
            Layout.preferredHeight: 26
            Schrift {
                id: verweisText
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.verweis
                color: Optik.akzent
                groesse: Optik.klein
            }
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                anchors.right: parent.right
                name: "chevron_right"
                groesse: 16
                color: Optik.akzent
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.verweisGewaehlt()
            }
            Accessible.role: Accessible.Link
            Accessible.name: wurzel.verweis
        }
    }
    ColumnLayout {
        id: spalte
        x: wurzel.innen
        anchors.top: kopf.bottom
        anchors.topMargin: 10
        width: parent.width - wurzel.innen * 2
        spacing: 6
    }
}
