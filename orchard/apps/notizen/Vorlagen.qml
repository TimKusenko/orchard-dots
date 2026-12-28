import QtQuick
import qs.dienste
import qs.bausteine
import "Editor.js" as E

// Vorlagen-Galerie: links die Vorlagen als Karten, rechts eine Vorschau des echten Textes.
// Enter oder „Verwenden“ legt eine neue Seite damit an; Esc oder ein Klick daneben schließt.
Item {
    id: gal
    anchors.fill: parent
    z: 80
    visible: false
    focus: visible
    property int wahl: 0
    readonly property var liste: E.vorlagen()
    readonly property var gewaehlt: liste[Math.max(0, Math.min(wahl, liste.length - 1))]
    readonly property string text: visible && gewaehlt ? E.vorlage(gewaehlt.id, Sprache.deutsch, new Date()) : ""
    signal verwenden(string id)
    signal leer

    function auf() {
        wahl = 0;
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
    }
    Keys.onEscapePressed: zu()
    Keys.onReturnPressed: {
        zu();
        verwenden(gewaehlt.id);
    }
    Keys.onEnterPressed: Keys.onReturnPressed(null)
    Keys.onRightPressed: wahl = (wahl + 1) % liste.length
    Keys.onLeftPressed: wahl = (wahl - 1 + liste.length) % liste.length
    Keys.onDownPressed: wahl = Math.min(liste.length - 1, wahl + 2)
    Keys.onUpPressed: wahl = Math.max(0, wahl - 2)

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.5 : 0.3)
        opacity: gal.visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: gal.zu()
            onWheel: w => w.accepted = true
        }
    }
    Rectangle {
        id: kasten
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 940)
        height: Math.min(parent.height - 48, 600)
        radius: 18
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        scale: gal.visible ? 1 : 0.97
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutCubic
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Schrift {
            id: kopfText
            x: 24
            y: 20
            text: Sprache.t("Vorlagen", "Templates")
            groesse: Optik.gross + 8
            font.weight: Font.Bold
        }
        Schrift {
            x: 24
            anchors.top: kopfText.bottom
            anchors.topMargin: 2
            text: Sprache.t("Wähle eine Vorlage – sie wird eine neue Seite, die du frei ändern kannst.", "Pick a template – it becomes a new page you can change freely.")
            leise: true
            groesse: Optik.klein
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: 14
            y: 16
            width: 34
            height: 34
            flach: true
            symbol: "close"
            Accessible.name: Sprache.t("Schließen", "Close")
            onGedrueckt: gal.zu()
        }
        // Karten
        Grid {
            id: karten
            x: 24
            y: 92
            columns: 2
            spacing: 10
            readonly property real b: (kasten.width * 0.5 - 24 - 10) / 2
            Repeater {
                model: gal.liste
                Rectangle {
                    id: karte
                    required property var modelData
                    required property int index
                    readonly property bool an: gal.wahl === index
                    width: karten.b
                    height: 104
                    radius: 12
                    color: an ? Qt.alpha(Optik.akzent, 0.16) : kMaus.containsMouse ? Optik.beruehrt : Qt.alpha(Optik.text, Optik.dunkel ? 0.04 : 0.03)
                    border.width: 1
                    border.color: an ? Qt.alpha(Optik.akzent, 0.7) : Optik.linie
                    Symbol {
                        x: 14
                        y: 14
                        name: karte.modelData.symbol
                        groesse: 24
                        color: karte.an ? Optik.akzent : Optik.text
                    }
                    Schrift {
                        x: 14
                        y: 46
                        width: parent.width - 28
                        text: Sprache.deutsch ? karte.modelData.de : karte.modelData.en
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        x: 14
                        y: 68
                        width: parent.width - 28
                        text: Sprache.deutsch ? karte.modelData.ide : karte.modelData.ien
                        leise: true
                        groesse: Optik.klein
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                    }
                    MouseArea {
                        id: kMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: gal.wahl = karte.index
                        onDoubleClicked: {
                            gal.zu();
                            gal.verwenden(karte.modelData.id);
                        }
                    }
                }
            }
        }
        // Vorschau
        Rectangle {
            id: vorschau
            x: kasten.width * 0.5 + 6
            y: 92
            width: kasten.width - x - 24
            height: kasten.height - y - 76
            radius: 12
            color: Rahmen.inhalt
            border.width: 1
            border.color: Optik.linie
            clip: true
            Flickable {
                anchors.fill: parent
                anchors.margins: 18
                contentHeight: vorschauText.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                Text {
                    id: vorschauText
                    width: parent.width
                    // Schlicht, aber lesbar: Überschriften groß, Listen mit Punkt, Kästchen als ☐
                    textFormat: Text.StyledText
                    wrapMode: Text.Wrap
                    color: Optik.text
                    font.family: Optik.schrift
                    font.pixelSize: Optik.gross
                    lineHeight: 1.15
                    text: E.vorschauHtml(gal.text)
                }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 24
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 20
            spacing: 8
            Knopf {
                height: 36
                symbol: "note_add"
                text: Sprache.t("Leere Seite", "Blank page")
                onGedrueckt: {
                    gal.zu();
                    gal.leer();
                }
            }
            Knopf {
                height: 36
                aktiv: true
                symbol: "check"
                text: Sprache.t("Verwenden", "Use template")
                onGedrueckt: {
                    gal.zu();
                    gal.verwenden(gal.gewaehlt.id);
                }
            }
        }
    }
}
