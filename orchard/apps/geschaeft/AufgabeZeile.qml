import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eine Aufgabe: Kreis zum Abhaken, Text, darunter Kunde und Fälligkeit. Überfälliges in Warnfarbe.
Rectangle {
    id: wurzel

    required property var aufgabe
    property bool mitKunde: true
    property string heute: ""
    readonly property bool erledigt: !!aufgabe.erledigt
    readonly property bool ueber: !erledigt && !!aufgabe.faellig && heute !== "" && aufgabe.faellig < heute

    Layout.fillWidth: true
    implicitHeight: 48
    radius: Math.max(6, Optik.rundung - 6)
    color: maus.containsMouse ? Optik.beruehrt : Optik.erhoben
    Accessible.role: Accessible.CheckBox
    Accessible.name: aufgabe.text
    Accessible.checked: erledigt
    Accessible.onToggleAction: wurzel.umschalten()
    activeFocusOnTab: true
    Keys.onSpacePressed: wurzel.umschalten()
    border.width: activeFocus ? 2 : 0
    border.color: Optik.akzent

    function umschalten() {
        Geschaeft.tue("aufgabe-erledigt", { id: aufgabe.id, erledigt: !erledigt });
    }

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: wurzel.umschalten()
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 6
        spacing: 12
        Rectangle {
            implicitWidth: 20
            implicitHeight: 20
            radius: 10
            color: wurzel.erledigt ? Optik.gut : "transparent"
            border.width: wurzel.erledigt ? 0 : 2
            border.color: wurzel.ueber ? Optik.warnung : Optik.leise
            Symbol {
                anchors.centerIn: parent
                visible: wurzel.erledigt
                name: "check"
                groesse: 14
                color: "#ffffff"
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1
            Schrift {
                Layout.fillWidth: true
                text: wurzel.aufgabe.text
                font.strikeout: wurzel.erledigt
                color: wurzel.erledigt ? Optik.leise : Optik.text
            }
            Schrift {
                Layout.fillWidth: true
                readonly property string wann: !wurzel.aufgabe.faellig ? "" : wurzel.aufgabe.faellig === wurzel.heute ? Sprache.t("heute", "today") : (wurzel.ueber ? Sprache.t("überfällig seit ", "overdue since ") : Sprache.t("bis ", "by ")) + Geschaeft.tag(wurzel.aufgabe.faellig)
                visible: text !== ""
                text: [wurzel.mitKunde ? (wurzel.aufgabe.kunde ?? "") : "", wann].filter(t => t !== "").join(" · ")
                stufe: "klein"
                color: wurzel.ueber ? Optik.warnung : Optik.leise
            }
        }
        Knopf {
            symbol: "close"
            flach: true
            opacity: maus.containsMouse || beruehrt || activeFocus ? 1 : 0.35
            Accessible.name: Sprache.t("Aufgabe löschen", "Delete task")
            onGedrueckt: Geschaeft.tue("aufgabe-loeschen", { id: wurzel.aufgabe.id })
        }
    }
}
