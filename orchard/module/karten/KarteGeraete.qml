import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

Item {
    Column {
        visible: Geraete.liste.length === 0
        anchors.centerIn: parent
        spacing: 8
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Geraete.an ? Sprache.t("Noch keine Geräte", "No devices yet") : Sprache.t("Geräteüberwachung ist aus", "Device monitoring is off")
            leise: true
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Einrichten", "Set up")
            onGedrueckt: {
                Flaechen.schliesse();
                Quickshell.execDetached(["orchard-app", "infrastruktur"]);
            }
        }
    }
    ListView {
        visible: Geraete.liste.length > 0
        anchors.fill: parent
        anchors.margins: 12
        clip: true
        spacing: 5
        boundsBehavior: Flickable.StopAtBounds
        model: Geraete.liste
        delegate: Item {
            id: zeile
            required property var modelData
            readonly property bool warnt: (modelData.warnungen ?? []).length > 0
            width: ListView.view.width
            height: 20
            Rectangle {
                id: punkt
                anchors.verticalCenter: parent.verticalCenter
                width: 9
                height: 9
                radius: 4.5
                color: !zeile.modelData.bereit || zeile.warnt ? Optik.warnung : Optik.gut
            }
            Schrift {
                anchors {
                    left: punkt.right
                    right: zustand.left
                    leftMargin: 9
                    rightMargin: 6
                    verticalCenter: parent.verticalCenter
                }
                text: zeile.modelData.name
            }
            Schrift {
                id: zustand
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                groesse: Optik.klein
                leise: true
                text: !zeile.modelData.bereit ? Sprache.t("weg", "offline") : zeile.warnt ? Sprache.t("Warnung", "warning") : "ok"
            }
        }
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: {
                Flaechen.schliesse();
                Quickshell.execDetached(["orchard-app", "infrastruktur"]);
            }
        }
    }
}
