import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Kleiner Monat zum Wählen eines Datums (im Termin-Blatt unter dem Datumsfeld). Klick wählt, Esc oder Klick
// daneben schließt. Tippen im Feld geht weiterhin.
Item {
    id: wurzel

    property bool offen: false
    property date gewaehlt: new Date()
    property date monat: new Date()
    property var _dann: null
    readonly property int beginn: Einstellungen.wert("uebersicht.woche", "mo") === "so" ? 0 : 1
    readonly property date start: Z.wochenStart(monat, beginn)
    readonly property real zelle: 32

    // d: Vorauswahl, quelle: Element, unter dem die Karte erscheint, dann(date): Rückruf
    function zeige(d, quelle, dann) {
        gewaehlt = d && !isNaN(d) ? d : new Date();
        monat = new Date(gewaehlt.getFullYear(), gewaehlt.getMonth(), 1);
        _dann = dann;
        const p = quelle.mapToItem(wurzel, 0, quelle.height + 6);
        karte.x = Math.max(8, Math.min(width - karte.width - 8, p.x));
        karte.y = p.y + karte.height > height - 8 ? Math.max(8, p.y - quelle.height - 12 - karte.height) : p.y;
        offen = true;
        forceActiveFocus();
    }
    function waehle(d) {
        const f = _dann;
        offen = false;
        _dann = null;
        if (f)
            f(d);
    }

    anchors.fill: parent
    visible: karte.opacity > 0.01
    z: 300
    Keys.onEscapePressed: offen = false
    Keys.onLeftPressed: gewaehlt = Z.plusTage(gewaehlt, -1)
    Keys.onRightPressed: gewaehlt = Z.plusTage(gewaehlt, 1)
    Keys.onUpPressed: gewaehlt = Z.plusTage(gewaehlt, -7)
    Keys.onDownPressed: gewaehlt = Z.plusTage(gewaehlt, 7)
    Keys.onReturnPressed: waehle(gewaehlt)
    onGewaehltChanged: if (gewaehlt.getMonth() !== monat.getMonth() || gewaehlt.getFullYear() !== monat.getFullYear())
        monat = new Date(gewaehlt.getFullYear(), gewaehlt.getMonth(), 1)

    MouseArea {
        anchors.fill: parent
        enabled: wurzel.offen
        onPressed: wurzel.offen = false
    }
    Rectangle {
        id: karte
        width: wurzel.zelle * 7 + 20
        height: inhalt.implicitHeight + 20
        radius: 14
        color: Optik.dunkel ? "#2b2d34" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        opacity: wurzel.offen ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        MouseArea {
            anchors.fill: parent
        }
        Column {
            id: inhalt
            x: 10
            y: 10
            width: parent.width - 20
            Item {
                width: parent.width
                height: 30
                Schrift {
                    x: 6
                    anchors.verticalCenter: parent.verticalCenter
                    text: wurzel.monat.toLocaleDateString(Sprache.gebiet, "MMMM yyyy")
                    font.weight: Font.DemiBold
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    Knopf {
                        height: 26
                        flach: true
                        symbol: "chevron_left"
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Voriger Monat", "Previous month")
                        onGedrueckt: wurzel.monat = Z.plusMonate(wurzel.monat, -1)
                    }
                    Knopf {
                        height: 26
                        flach: true
                        symbol: "chevron_right"
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Nächster Monat", "Next month")
                        onGedrueckt: wurzel.monat = Z.plusMonate(wurzel.monat, 1)
                    }
                }
            }
            Grid {
                columns: 7
                Repeater {
                    model: 7
                    Schrift {
                        required property int index
                        width: wurzel.zelle
                        height: 20
                        horizontalAlignment: Text.AlignHCenter
                        text: Sprache.gebiet.dayName((index + wurzel.beginn) % 7, Locale.NarrowFormat)
                        stufe: "klein"
                        groesse: Optik.klein - 2
                    }
                }
                Repeater {
                    model: 42
                    Item {
                        id: t
                        required property int index
                        readonly property date d: Z.plusTage(wurzel.start, index)
                        readonly property bool an: Z.gleicherTag(d, wurzel.gewaehlt)
                        readonly property bool heute: Z.gleicherTag(d, new Date())
                        width: wurzel.zelle
                        height: 30
                        Rectangle {
                            anchors.centerIn: parent
                            width: 28
                            height: 28
                            radius: 14
                            color: t.an ? Optik.akzent : tm.containsMouse ? Optik.beruehrt : "transparent"
                            border.width: t.heute && !t.an ? 1 : 0
                            border.color: Optik.akzent
                        }
                        Schrift {
                            anchors.centerIn: parent
                            text: t.d.getDate()
                            groesse: Optik.klein
                            font.weight: t.an || t.heute ? Font.DemiBold : Font.Normal
                            font.features: ({ tnum: 1 })
                            color: t.an ? Optik.aufAkzent : t.heute ? Optik.akzent : Optik.text
                            opacity: t.d.getMonth() === wurzel.monat.getMonth() ? 1 : 0.35
                        }
                        MouseArea {
                            id: tm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.waehle(t.d)
                        }
                    }
                }
            }
            Item {
                width: parent.width
                height: 32
                Knopf {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    flach: true
                    text: Sprache.t("Heute", "Today")
                    onGedrueckt: wurzel.waehle(new Date())
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    flach: true
                    text: Sprache.t("Morgen", "Tomorrow")
                    onGedrueckt: wurzel.waehle(Z.plusTage(new Date(), 1))
                }
            }
        }
    }
}
