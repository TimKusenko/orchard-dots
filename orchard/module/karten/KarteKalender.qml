import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Monat mit Punkten unter Tagen mit Terminen; daneben (breit) oder darunter (schmal) die nächsten Termine.
// Klick auf einen Tag öffnet ihn im Kalender.
Item {
    id: wurzel

    property int versatz: 0 // Monate ab heute
    readonly property date heute: uhr.date
    readonly property date erster: new Date(heute.getFullYear(), heute.getMonth() + versatz, 1)
    readonly property int beginn: Einstellungen.wert("uebersicht.woche", "mo") === "so" ? 0 : 1 // erster Tag der Woche
    readonly property int leer: (erster.getDay() - beginn + 7) % 7
    readonly property bool breit: width >= 430
    readonly property real monatB: breit ? Math.min(7 * 40 + 22, width * 0.52) : width
    readonly property real zelleB: Math.min(48, (monatB - 22) / 7)
    readonly property bool mitZeile: !breit && height >= 226
    readonly property real zelleH: Math.max(22, Math.min(32, (height - 68 - (mitZeile ? 30 : 0)) / 6))

    Component.onCompleted: Termine.gebraucht++
    Component.onDestruction: Termine.gebraucht--

    function zweistellig(n) {
        return String(n).padStart(2, "0");
    }
    function tagText(d) {
        return d.getFullYear() + "-" + zweistellig(d.getMonth() + 1) + "-" + zweistellig(d.getDate());
    }
    function oeffne(arg) {
        Quickshell.execDetached(["orchard-app", "kalender", arg]);
        Flaechen.schliesse();
    }
    // „Heute 14:00“, „Morgen“, „Fr. 27.“
    function wann(t) {
        const d = new Date(t.beginn.length > 10 ? t.beginn : t.beginn + "T00:00");
        const h = new Date(heute.getFullYear(), heute.getMonth(), heute.getDate());
        const tage = Math.round((new Date(d.getFullYear(), d.getMonth(), d.getDate()) - h) / 86400000);
        const tag = tage <= 0 ? Sprache.t("Heute", "Today") : tage === 1 ? Sprache.t("Morgen", "Tomorrow") : d.toLocaleDateString(Sprache.gebiet, "ddd d.");
        return t.ganztag ? tag : tag + " " + Qt.formatTime(d, "hh:mm");
    }

    SystemClock {
        id: uhr
        precision: SystemClock.Hours
    }
    Item {
        id: kopf
        x: 16
        y: 8
        width: wurzel.monatB - 20
        height: 30
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.erster.toLocaleString(Sprache.gebiet, "MMMM yyyy")
            font.weight: Font.DemiBold
            groesse: Optik.gross + 1
            MouseArea {
                anchors.fill: parent
                onClicked: wurzel.versatz = 0
            }
        }
        Row {
            anchors.right: parent.right
            Knopf {
                height: 28
                flach: true
                symbol: "chevron_left"
                Accessible.name: Sprache.t("Voriger Monat", "Previous month")
                onGedrueckt: wurzel.versatz--
            }
            Knopf {
                height: 28
                flach: true
                symbol: "chevron_right"
                Accessible.name: Sprache.t("Nächster Monat", "Next month")
                onGedrueckt: wurzel.versatz++
            }
        }
    }
    Grid {
        id: gitter
        anchors.top: kopf.bottom
        anchors.topMargin: 2
        x: (wurzel.monatB - width) / 2
        columns: 7
        Repeater {
            model: 7
            Schrift {
                required property int index
                width: wurzel.zelleB
                height: 20
                horizontalAlignment: Text.AlignHCenter
                leise: true
                groesse: Optik.klein - 1
                text: Sprache.gebiet.dayName((index + wurzel.beginn) % 7, Locale.ShortFormat).slice(0, 2)
            }
        }
        Repeater {
            model: 42
            Item {
                id: tag
                required property int index
                readonly property date datum: new Date(wurzel.erster.getFullYear(), wurzel.erster.getMonth(), index - wurzel.leer + 1)
                readonly property bool jetzt: datum.toDateString() === wurzel.heute.toDateString()
                readonly property bool hier: datum.getMonth() === wurzel.erster.getMonth()
                readonly property var punkte: Termine.tage[wurzel.tagText(datum)] ?? []
                width: wurzel.zelleB
                height: wurzel.zelleH
                Rectangle {
                    anchors.centerIn: parent
                    width: Math.min(28, wurzel.zelleH - 1)
                    height: width
                    radius: width / 2
                    visible: tag.jetzt || tagMaus.containsMouse
                    color: tag.jetzt ? Optik.akzent : Optik.beruehrt
                }
                Schrift {
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: tag.punkte.length > 0 && !tag.jetzt ? -2 : 0
                    text: tag.datum.getDate()
                    groesse: Optik.klein + 1
                    color: tag.jetzt ? Optik.aufAkzent : Optik.text
                    font.weight: tag.jetzt ? Font.Bold : Font.Normal
                    opacity: tag.hier ? 1 : 0.28
                }
                Row {
                    visible: !tag.jetzt && tag.hier
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: Math.max(1, (parent.height - 28) / 2 + 1)
                    spacing: 2
                    Repeater {
                        model: tag.punkte
                        Rectangle {
                            required property string modelData
                            width: 4
                            height: 4
                            radius: 2
                            color: modelData
                        }
                    }
                }
                MouseArea {
                    id: tagMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.oeffne("tag:" + wurzel.tagText(tag.datum))
                }
            }
        }
    }

    // Schmal: der nächste Termin in einer Zeile unter dem Monat.
    Item {
        visible: wurzel.mitZeile
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 16
            rightMargin: 14
            bottomMargin: 8
        }
        height: 22
        readonly property var t: Termine.termine.length > 0 ? Termine.termine[0] : null
        Rectangle {
            id: strich
            visible: parent.t !== null
            width: 3
            height: 16
            radius: 1.5
            anchors.verticalCenter: parent.verticalCenter
            color: parent.t?.farbe ?? Optik.akzent
        }
        Schrift {
            anchors.left: strich.right
            anchors.leftMargin: 7
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            groesse: Optik.klein
            leise: parent.t === null
            text: parent.t ? wurzel.wann(parent.t) + "  ·  " + parent.t.titel : Sprache.t("Keine Termine in den nächsten Tagen", "No events in the coming days")
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.oeffne(parent.t ? "tag:" + parent.t.beginn.slice(0, 10) : "")
        }
    }

    // Breit: Liste der nächsten Termine neben dem Monat.
    Column {
        visible: wurzel.breit
        x: wurzel.monatB + 8
        y: 12
        width: wurzel.width - x - 14
        spacing: 6
        Schrift {
            text: Sprache.t("Als Nächstes", "Up next")
            leise: true
            groesse: Optik.klein
            font.weight: Font.DemiBold
        }
        Schrift {
            visible: Termine.geladen && Termine.termine.length === 0
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            text: Sprache.t("Keine Termine in den nächsten zwei Wochen.", "No events in the next two weeks.")
        }
        Repeater {
            model: Termine.termine.slice(0, Math.max(1, Math.floor((wurzel.height - 40) / 46)))
            Item {
                id: zeile
                required property var modelData
                width: parent.width
                height: 40
                Rectangle {
                    anchors.fill: parent
                    radius: 10
                    color: zm.containsMouse ? Optik.beruehrt : "transparent"
                }
                Rectangle {
                    x: 6
                    width: 4
                    height: 30
                    radius: 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: zeile.modelData.farbe
                }
                Column {
                    x: 18
                    width: parent.width - 24
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.titel
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        text: wurzel.wann(zeile.modelData) + (zeile.modelData.ort !== "" ? "  ·  " + zeile.modelData.ort : "")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: zm
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.oeffne("tag:" + zeile.modelData.beginn.slice(0, 10))
                }
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real rest: 0
        onWheel: e => {
            rest += e.angleDelta.y;
            if (Math.abs(rest) < 120)
                return;
            wurzel.versatz += rest > 0 ? -1 : 1;
            rest = 0;
        }
    }
}
