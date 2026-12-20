import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Einen Eintrag aus einer Liste wählen: [{id, name}]. Mit Suche, weil Kundenlisten lang werden.
Item {
    id: wurzel

    property string titel: ""
    property string hinweis: ""
    property var werte: []
    property int wahl: 0
    readonly property var gewaehlt: werte.find(w => w.id === wahl) ?? null
    signal geaendert(int neu)

    Layout.fillWidth: true
    implicitWidth: 180
    implicitHeight: kopf.implicitHeight + 41

    Schrift {
        id: kopf
        width: parent.width
        text: wurzel.titel
        leise: true
        groesse: Optik.klein
    }
    Rectangle {
        id: kasten
        y: kopf.implicitHeight + 5
        width: parent.width
        height: 36
        radius: Math.min(12, Optik.rundung * 0.7)
        color: maus.containsMouse ? Optik.beruehrt : Optik.erhoben
        border.width: activeFocus ? 2 : 1
        border.color: activeFocus ? Optik.akzent : Optik.linie
        activeFocusOnTab: true
        Accessible.role: Accessible.ComboBox
        Accessible.name: wurzel.titel
        Keys.onSpacePressed: liste.open()
        Keys.onReturnPressed: liste.open()
        Keys.onDownPressed: liste.open()
        Schrift {
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 34
            text: wurzel.gewaehlt ? wurzel.gewaehlt.name : wurzel.hinweis
            leise: !wurzel.gewaehlt
        }
        Symbol {
            anchors.right: parent.right
            anchors.rightMargin: 9
            anchors.verticalCenter: parent.verticalCenter
            name: "expand_more"
            color: Optik.leise
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: liste.open()
        }
    }
    Popup {
        id: liste
        y: wurzel.height + 4
        width: wurzel.width
        height: Math.min(300, 60 + treffer.count * 34)
        padding: 8
        onOpened: {
            suche.text = "";
            suche.feld.forceActiveFocus();
        }
        onClosed: kasten.forceActiveFocus()
        background: Rectangle {
            radius: Math.min(14, Optik.rundung)
            color: Optik.dunkel ? "#24262c" : "#ffffff"
            border.width: 1
            border.color: Optik.linie
        }
        contentItem: Item {
            Suchfeld {
                id: suche
                width: parent.width
                hinweis: Sprache.t("Suchen", "Search")
                feld.Keys.onDownPressed: treffer.incrementCurrentIndex()
                feld.Keys.onUpPressed: treffer.decrementCurrentIndex()
                onAngenommen: if (treffer.currentItem)
                    treffer.nimm(treffer.model[treffer.currentIndex].id)
            }
            ListView {
                id: treffer
                function nimm(id) {
                    liste.close();
                    if (id !== wurzel.wahl) {
                        wurzel.wahl = id;
                        wurzel.geaendert(id);
                    }
                }
                anchors.fill: parent
                anchors.topMargin: 42
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.werte.filter(w => w.name.toLowerCase().indexOf(suche.text.toLowerCase()) >= 0)
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 34
                    radius: 8
                    color: ListView.isCurrentItem || zeiger.containsMouse ? Optik.beruehrt : "transparent"
                    Schrift {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        text: parent.modelData.name
                    }
                    MouseArea {
                        id: zeiger
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: treffer.nimm(parent.modelData.id)
                    }
                }
            }
        }
    }
}
