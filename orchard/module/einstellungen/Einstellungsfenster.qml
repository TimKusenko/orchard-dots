import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine

FloatingWindow {
    id: fenster

    property string seite: Flaechen.seite !== "" ? Flaechen.seite : "aussehen"
    readonly property var aktuell: Seiten.liste.find(s => s.id === seite) ?? Seiten.liste[0]
    readonly property var punkte: suche.text.trim() !== "" ? Seiten.suche(suche.text) : aktuell.punkte

    title: Sprache.t("Einstellungen", "Settings")
    implicitWidth: 900
    implicitHeight: 640
    minimumSize: Qt.size(640, 420)
    color: Optik.grund
    onVisibleChanged: if (!visible && Flaechen.offen === "einstellungen")
        Flaechen.schliesse()

    // Während eine neue Taste aufgenommen wird, darf Hyprland die alten Kürzel nicht auslösen.
    ShortcutInhibitor {
        window: fenster
        enabled: fenster.seite === "tasten"
    }

    RowLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            Layout.preferredWidth: 224
            Layout.fillHeight: true
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.035) : Qt.rgba(0, 0, 0, 0.035)
            Suchfeld {
                id: suche
                x: 12
                y: 14
                width: parent.width - 24
                hinweis: Sprache.t("Suchen", "Search")
                feld.Keys.onEscapePressed: text === "" ? Flaechen.schliesse() : text = ""
            }
            ListView {
                anchors {
                    top: suche.bottom
                    topMargin: 10
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                    leftMargin: 8
                    rightMargin: 8
                }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: Seiten.liste
                delegate: Item {
                    id: reiter
                    required property var modelData
                    readonly property bool an: fenster.seite === modelData.id && suche.text === ""
                    width: ListView.view.width
                    height: 40
                    activeFocusOnTab: true
                    Accessible.role: Accessible.PageTab
                    Accessible.name: Sprache.t(modelData.de, modelData.en)
                    function waehle() {
                        suche.text = "";
                        fenster.seite = modelData.id;
                        rolle.contentY = 0;
                    }
                    Keys.onReturnPressed: waehle()
                    Keys.onSpacePressed: waehle()
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: 2
                        radius: 10
                        color: reiter.an ? Optik.akzent : reiterMaus.containsMouse ? Optik.beruehrt : "transparent"
                        border.width: reiter.activeFocus ? 2 : 0
                        border.color: Optik.text
                    }
                    Row {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        Symbol {
                            name: reiter.modelData.symbol
                            voll: reiter.an
                            color: reiter.an ? Optik.aufAkzent : Optik.text
                        }
                        Schrift {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(reiter.modelData.de, reiter.modelData.en)
                            color: reiter.an ? Optik.aufAkzent : Optik.text
                        }
                    }
                    MouseArea {
                        id: reiterMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: reiter.waehle()
                    }
                }
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            RowLayout {
                id: kopf
                x: 24
                y: 16
                width: parent.width - 48
                height: 36
                Schrift {
                    Layout.fillWidth: true
                    text: suche.text.trim() !== "" ? Sprache.t("Treffer", "Results") : Sprache.t(fenster.aktuell.de, fenster.aktuell.en)
                    groesse: 21
                    font.weight: Font.Bold
                }
                Knopf {
                    visible: fenster.aktuell.gruppe !== "" && suche.text.trim() === ""
                    flach: true
                    symbol: "undo"
                    text: Sprache.t("Zurücksetzen", "Reset")
                    onGedrueckt: {
                        for (const p of fenster.aktuell.punkte)
                            if (p.w)
                                Einstellungen.zuruecksetzen(p.w);
                    }
                }
            }
            Flickable {
                id: rolle
                anchors {
                    top: kopf.bottom
                    topMargin: 12
                    left: parent.left
                    right: parent.right
                    bottom: parent.bottom
                }
                contentHeight: spalte.height + 24
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Column {
                    id: spalte
                    x: 24
                    width: rolle.width - 48
                    spacing: 8
                    Schrift {
                        visible: fenster.punkte.length === 0
                        leise: true
                        text: Sprache.t("Nichts gefunden.", "Nothing found.")
                    }
                    Repeater {
                        model: fenster.punkte
                        Punkt {
                            required property var modelData
                            width: spalte.width
                            p: modelData
                        }
                    }
                }
            }
        }
    }
}
