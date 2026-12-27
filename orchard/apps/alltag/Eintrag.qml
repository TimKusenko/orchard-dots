import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eine Zeile in einer Kachel: farbiger Strich oder Kreis, Titel, leiser Zusatz, rechts eine Angabe.
Item {
    id: wurzel

    property string titel: ""
    property string text: ""
    property string rechts: ""
    property color farbe: Optik.akzent
    property bool kreis: false // Kreis zum Abhaken statt Strich
    property bool erledigt: false
    property bool klickbar: true
    signal gewaehlt
    signal abgehakt

    Layout.fillWidth: true
    implicitHeight: Math.max(34, spalte.implicitHeight + 8)

    Rectangle {
        anchors.fill: parent
        anchors.margins: -4
        radius: 8
        color: maus.containsMouse && wurzel.klickbar ? Optik.beruehrt : "transparent"
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: wurzel.klickbar ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (wurzel.klickbar)
            wurzel.gewaehlt()
    }
    Rectangle {
        id: marke
        visible: !wurzel.kreis
        x: 0
        anchors.verticalCenter: parent.verticalCenter
        width: 4
        height: parent.height - 10
        radius: 2
        color: wurzel.farbe
    }
    Rectangle {
        id: haken
        visible: wurzel.kreis
        anchors.verticalCenter: parent.verticalCenter
        width: 20
        height: 20
        radius: 10
        color: wurzel.erledigt ? wurzel.farbe : "transparent"
        border.width: 2
        border.color: wurzel.farbe
        Symbol {
            anchors.centerIn: parent
            visible: wurzel.erledigt
            name: "check"
            groesse: 14
            color: "white"
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.abgehakt()
        }
        Accessible.role: Accessible.CheckBox
        Accessible.checked: wurzel.erledigt
        Accessible.name: wurzel.titel
    }
    ColumnLayout {
        id: spalte
        anchors.left: parent.left
        anchors.leftMargin: wurzel.kreis ? 30 : 14
        anchors.right: rechtsText.left
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        spacing: 0
        Schrift {
            Layout.fillWidth: true
            text: wurzel.titel
            font.strikeout: wurzel.erledigt
            color: wurzel.erledigt ? Optik.leise : Optik.text
        }
        Schrift {
            Layout.fillWidth: true
            visible: text !== ""
            text: wurzel.text
            leise: true
            groesse: Optik.klein
        }
    }
    Schrift {
        id: rechtsText
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: wurzel.rechts
        leise: true
        groesse: Optik.klein
    }
}
