import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import qs.dienste
import qs.bausteine

// Datei öffnen in Orchard-Optik (nach dem Ordnerbrowser der Programme): links feste Orte, rechts Ordner und
// passende Dateien (filter, z. B. ["*.pdf"]). Ein Klick auf eine Datei wählt sie. Esc oder daneben schließt.
FocusScope {
    id: wurzel

    property string titel: Sprache.t("Datei öffnen", "Open a file")
    property var filter: ["*.pdf"]
    property string pfad: heim
    readonly property string heim: Quickshell.env("HOME") || "/"
    property string dokumente: heim + "/Dokumente"
    property Item _vorher: null
    signal gewaehlt(string pfad)

    visible: false
    z: 95

    function oeffne(start) {
        const fenster = wurzel.Window.window;
        if (fenster && fenster.contentItem && parent !== fenster.contentItem)
            parent = fenster.contentItem;
        pfad = start && start.startsWith("/") ? start : heim;
        _vorher = fenster ? fenster.activeFocusItem : null;
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
        _vorher?.forceActiveFocus();
    }
    function hoch() {
        if (pfad !== "/")
            pfad = pfad.slice(0, pfad.lastIndexOf("/")) || "/";
    }
    function kurz(p) {
        return p === heim ? Sprache.t("Persönlicher Ordner", "Home") : p.startsWith(heim + "/") ? "~" + p.slice(heim.length) : p;
    }

    anchors.fill: parent
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Escape)
            zu();
        else if (e.key === Qt.Key_Backspace || e.key === Qt.Key_Left && e.modifiers & Qt.AltModifier)
            hoch();
        e.accepted = true;
    }

    FolderListModel {
        id: ordner
        folder: "file://" + wurzel.pfad
        showFiles: true
        showDirsFirst: true
        nameFilters: wurzel.filter
        showDotAndDotDot: false
        showHidden: false
        sortCaseSensitive: false
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: wurzel.zu()
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        id: karte
        anchors.centerIn: parent
        width: Math.min(620, parent.width - 48)
        height: Math.min(460, parent.height - 48)
        radius: 20
        color: Rahmen.karte
        border.width: 1
        border.color: Optik.kartenLinie
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }

        Schrift {
            id: kopf
            x: 24
            y: 20
            width: parent.width - 48
            text: wurzel.titel
            groesse: Optik.gross + 4
            font.weight: Font.Bold
        }
        // Hoch und Pfad
        Row {
            id: pfadZeile
            x: 16
            anchors.top: kopf.bottom
            anchors.topMargin: 10
            width: parent.width - 32
            spacing: 6
            Knopf {
                flach: true
                symbol: "arrow_upward"
                enabled: wurzel.pfad !== "/"
                Accessible.name: Sprache.t("Eine Ebene höher", "Up one level")
                onGedrueckt: wurzel.hoch()
            }
            Rectangle {
                width: parent.width - 40
                height: 34
                radius: 10
                color: Optik.erhoben
                Schrift {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    text: wurzel.kurz(wurzel.pfad)
                    elide: Text.ElideMiddle
                    font.weight: Font.DemiBold
                }
            }
        }
        // Feste Orte
        Column {
            id: orte
            x: 12
            anchors.top: pfadZeile.bottom
            anchors.topMargin: 12
            width: 170
            spacing: 2
            Repeater {
                model: [["home", Sprache.t("Heimordner", "Home"), wurzel.heim], ["description", Sprache.t("Dokumente", "Documents"), wurzel.dokumente], ["download", Sprache.t("Downloads", "Downloads"), wurzel.heim + "/Downloads"], ["hard_drive", Sprache.t("Laufwerke", "Drives"), "/run/media"], ["computer", Sprache.t("Computer", "Computer"), "/"]]
                LeistenZeile {
                    required property var modelData
                    width: orte.width
                    symbol: modelData[0]
                    text: modelData[1]
                    an: wurzel.pfad === modelData[2]
                    onGewaehlt: wurzel.pfad = modelData[2]
                }
            }
        }
        // Unterordner
        Rectangle {
            id: liste
            anchors {
                top: pfadZeile.bottom
                topMargin: 12
                left: orte.right
                leftMargin: 10
                right: parent.right
                rightMargin: 16
                bottom: unten.top
                bottomMargin: 12
            }
            radius: 12
            color: Optik.erhoben
            border.width: 1
            border.color: Optik.kartenLinie
            ListView {
                id: ansicht
                anchors.fill: parent
                anchors.margins: 6
                clip: true
                spacing: 2
                boundsBehavior: Flickable.StopAtBounds
                model: ordner
                delegate: LeistenZeile {
                    required property string fileName
                    required property string filePath
                    required property bool fileIsDir
                    width: ansicht.width
                    symbol: fileIsDir ? "folder" : /\.pdf$/i.test(fileName) ? "picture_as_pdf" : "image"
                    text: fileName
                    zusatz: fileIsDir ? "›" : ""
                    onGewaehlt: {
                        if (fileIsDir) {
                            wurzel.pfad = filePath;
                            return;
                        }
                        const p = filePath;
                        wurzel.zu();
                        wurzel.gewaehlt(p);
                    }
                }
            }
            Schrift {
                anchors.centerIn: parent
                visible: ordner.status === FolderListModel.Ready && ordner.count === 0
                text: Sprache.t("Nichts Passendes in diesem Ordner", "Nothing suitable in this folder")
                leise: true
            }
        }
        Item {
            id: unten
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 16
            }
            height: 40
            Knopf {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                implicitHeight: 38
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: wurzel.zu()
            }
        }
    }
}
