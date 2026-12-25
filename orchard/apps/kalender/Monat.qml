import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Monat: sechs Wochen, je Tag die Termine als Zeilen (ganztägige als Balken), zu viele als „+3“.
// Termine auf einen anderen Tag ziehen verschiebt sie, Doppelklick auf einen Tag legt einen an.
Item {
    id: wurzel

    required property var kal
    property date datum: new Date()
    readonly property int beginn: kal.wochenBeginn
    readonly property date start: Z.wochenStart(new Date(datum.getFullYear(), datum.getMonth(), 1), beginn)
    readonly property real zelleB: width / 7
    readonly property real zelleH: (height - kopf.height) / 6
    readonly property int zeilen: Math.max(1, Math.floor((zelleH - 28) / 19))
    property date jetzt: new Date()
    // Ziehen über Tage
    property var ziehT: null
    property int ziehZiel: -1

    Row {
        id: kopf
        width: parent.width
        height: 28
        Repeater {
            model: 7
            Schrift {
                required property int index
                width: wurzel.zelleB
                height: kopf.height
                horizontalAlignment: Text.AlignRight
                rightPadding: 10
                text: Sprache.gebiet.dayName((index + wurzel.beginn) % 7, Locale.ShortFormat)
                leise: true
                groesse: Optik.klein
            }
        }
    }
    Repeater {
        model: 42
        Item {
            id: zelle
            required property int index
            readonly property date d: Z.plusTage(wurzel.start, index)
            readonly property bool hier: d.getMonth() === wurzel.datum.getMonth()
            readonly property bool heute: Z.gleicherTag(d, wurzel.jetzt)
            readonly property var liste: Z.amTag(wurzel.kal.sichtbare, d).sort((a, b) => (b.ganztag - a.ganztag) || a.beginn.localeCompare(b.beginn))
            x: (index % 7) * wurzel.zelleB
            y: kopf.height + Math.floor(index / 7) * wurzel.zelleH
            width: wurzel.zelleB
            height: wurzel.zelleH
            Rectangle {
                anchors.fill: parent
                color: wurzel.ziehZiel === zelle.index ? Qt.alpha(Optik.akzent, 0.15) : zelle.d.getDay() === 0 || zelle.d.getDay() === 6 ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.02) : Qt.rgba(0, 0, 0, 0.02)) : "transparent"
                border.width: 0
            }
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Rectangle {
                width: 1
                height: parent.height
                color: Optik.linie
                visible: zelle.index % 7 !== 0
            }
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: wurzel.kal.neu(Z.tagText(zelle.d) + "T09:00", Z.tagText(zelle.d) + "T" + Z.zz(9 + Math.floor(Einstellungen.wert("kalender.dauer", 60) / 60)) + ":" + Z.zz(Einstellungen.wert("kalender.dauer", 60) % 60), false)
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 5
                y: 4
                width: Math.max(24, nr.implicitWidth + 10)
                height: 22
                radius: 11
                color: zelle.heute ? Optik.akzent : nrMaus.containsMouse ? Optik.beruehrt : "transparent"
                Schrift {
                    id: nr
                    anchors.centerIn: parent
                    text: zelle.d.getDate() === 1 ? zelle.d.toLocaleDateString(Sprache.gebiet, "d. MMM") : zelle.d.getDate()
                    font.weight: zelle.heute ? Font.Bold : Font.Normal
                    color: zelle.heute ? Optik.aufAkzent : Optik.text
                    opacity: zelle.hier ? 1 : 0.35
                }
                MouseArea {
                    id: nrMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kal.zeigeTag(zelle.d)
                }
            }
            Column {
                x: 3
                y: 28
                width: parent.width - 6
                spacing: 1
                opacity: zelle.hier ? 1 : 0.55
                Repeater {
                    model: zelle.liste.slice(0, zelle.liste.length > wurzel.zeilen ? wurzel.zeilen - 1 : wurzel.zeilen)
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool gewaehlt: wurzel.kal.gewaehlt === modelData.uid + modelData.instanz
                        width: parent.width
                        height: 18
                        radius: 4
                        color: modelData.ganztag ? (gewaehlt ? modelData.farbe : Qt.alpha(modelData.farbe, Optik.dunkel ? 0.35 : 0.25)) : gewaehlt ? modelData.farbe : cm.containsMouse ? Optik.beruehrt : "transparent"
                        Rectangle {
                            visible: !chip.modelData.ganztag
                            x: 4
                            width: 7
                            height: 7
                            radius: 3.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: chip.gewaehlt ? "#ffffff" : chip.modelData.farbe
                        }
                        Schrift {
                            x: chip.modelData.ganztag ? 6 : 15
                            width: parent.width - x - 3
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.ganztag ? chip.modelData.titel : chip.modelData.titel
                            groesse: Optik.klein
                            color: chip.gewaehlt ? "#ffffff" : chip.modelData.ganztag ? (Optik.dunkel ? Qt.lighter(chip.modelData.farbe, 1.6) : Qt.darker(chip.modelData.farbe, 1.7)) : Optik.text
                            rightPadding: zeitT.visible ? zeitT.width + 4 : 0
                        }
                        Schrift {
                            id: zeitT
                            visible: !chip.modelData.ganztag && chip.width > 110
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: Z.spanne(chip.modelData).slice(0, 5)
                            groesse: Optik.klein - 1
                            color: chip.gewaehlt ? "#ffffff" : Optik.leise
                            font.features: ({ tnum: 1 })
                        }
                        MouseArea {
                            id: cm
                            property bool zieht: false
                            property point ab
                            anchors.fill: parent
                            hoverEnabled: true
                            preventStealing: true
                            cursorShape: Qt.PointingHandCursor
                            onPressed: e => {
                                ab = mapToItem(wurzel, e.x, e.y);
                                zieht = false;
                            }
                            onPositionChanged: e => {
                                if (!pressed || chip.modelData.nurLesen)
                                    return;
                                const p = mapToItem(wurzel, e.x, e.y);
                                if (!zieht && (Math.abs(p.x - ab.x) > 10 || Math.abs(p.y - ab.y) > 10)) {
                                    zieht = true;
                                    wurzel.ziehT = chip.modelData;
                                }
                                if (zieht) {
                                    const s = Math.floor(p.x / wurzel.zelleB), r = Math.floor((p.y - kopf.height) / wurzel.zelleH);
                                    wurzel.ziehZiel = s >= 0 && s < 7 && r >= 0 && r < 6 ? r * 7 + s : -1;
                                    geist.x = p.x - 40;
                                    geist.y = p.y - 9;
                                }
                            }
                            onReleased: {
                                if (zieht) {
                                    const ziel = wurzel.ziehZiel, von = zelle.index;
                                    zieht = false;
                                    wurzel.ziehT = null;
                                    wurzel.ziehZiel = -1;
                                    if (ziel >= 0 && ziel !== von)
                                        wurzel.kal.verschiebe(chip.modelData, (ziel - von) * 1440, 0);
                                } else
                                    wurzel.kal.oeffne(chip.modelData);
                            }
                        }
                    }
                }
                Schrift {
                    visible: zelle.liste.length > wurzel.zeilen
                    x: 6
                    text: Sprache.t((zelle.liste.length - wurzel.zeilen + 1) + " weitere", (zelle.liste.length - wurzel.zeilen + 1) + " more")
                    leise: true
                    groesse: Optik.klein - 1
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.kal.zeigeTag(zelle.d)
                    }
                }
            }
        }
    }
    Rectangle {
        id: geist
        visible: wurzel.ziehT !== null
        z: 100
        width: 120
        height: 20
        radius: 5
        color: wurzel.ziehT?.farbe ?? Optik.akzent
        opacity: 0.9
        Schrift {
            x: 6
            width: parent.width - 10
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.ziehT?.titel ?? ""
            color: "#ffffff"
            groesse: Optik.klein
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real rest: 0
        onWheel: e => {
            rest += e.angleDelta.y;
            if (Math.abs(rest) < 120)
                return;
            wurzel.kal.blaettere(rest > 0 ? -1 : 1);
            rest = 0;
        }
    }
}
