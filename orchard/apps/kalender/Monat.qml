import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Monat: sechs Wochen. Ganztägige und mehrtägige Termine laufen als Balken über die Tage, darunter je Tag die
// Termine mit Uhrzeit, zu viele als „3 weitere“. Termine auf einen anderen Tag ziehen verschiebt sie,
// Doppelklick auf einen Tag legt einen an. Links auf Wunsch die Kalenderwoche (Klick: Woche).
Item {
    id: wurzel

    required property var kal
    property date datum: new Date()
    readonly property int beginn: kal.wochenBeginn
    readonly property date start: Z.wochenStart(new Date(datum.getFullYear(), datum.getMonth(), 1), beginn)
    readonly property bool mitKw: Einstellungen.wert("kalender.kw", true) === true
    readonly property real kwB: mitKw ? 30 : 0
    readonly property real zelleB: (width - kwB) / 7
    readonly property real zelleH: (height - kopf.height) / 6
    readonly property real zeileH: 18
    readonly property int zeilen: Math.max(1, Math.floor((zelleH - 28) / zeileH))
    property date jetzt: new Date()
    // Balken je Woche: [{ t, von, bis, reihe }], dazu wie viele Reihen davon Platz haben
    readonly property var wochen: {
        const l = [];
        for (let w = 0; w < 6; w++) {
            const b = Z.balken(kal.sichtbare, Z.plusTage(start, w * 7), 7);
            const r = Math.max(0, ...b.map(x => x.reihe + 1));
            l.push({ balken: b, reihen: Math.min(r, Math.max(0, zeilen - 1)) });
        }
        return l;
    }
    // Ziehen über Tage
    property var ziehT: null
    property int ziehZiel: -1

    Row {
        id: kopf
        x: wurzel.kwB
        width: parent.width - x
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
                stufe: "klein"
            }
        }
    }
    // Kalenderwochen
    Repeater {
        model: wurzel.mitKw ? 6 : 0
        Item {
            id: kwZelle
            required property int index
            readonly property date d: Z.plusTage(wurzel.start, index * 7)
            y: kopf.height + index * wurzel.zelleH
            width: wurzel.kwB
            height: wurzel.zelleH
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Schrift {
                y: 6
                width: parent.width - 4
                height: 18
                horizontalAlignment: Text.AlignHCenter
                text: Z.kw(Z.plusTage(kwZelle.d, wurzel.beginn === 1 ? 3 : 4))
                stufe: "klein"
                groesse: Optik.klein - 1
                color: kwMaus.containsMouse ? Optik.akzent : Optik.leise
                font.features: ({ tnum: 1 })
            }
            MouseArea {
                id: kwMaus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                Accessible.name: Sprache.t("Woche zeigen", "Show week")
                onClicked: {
                    wurzel.kal.datum = kwZelle.d;
                    wurzel.kal.ansicht = "woche";
                }
            }
        }
    }
    Repeater {
        model: 42
        Item {
            id: zelle
            required property int index
            readonly property int woche: Math.floor(index / 7)
            readonly property int spalte: index % 7
            readonly property date d: Z.plusTage(wurzel.start, index)
            readonly property bool hier: d.getMonth() === wurzel.datum.getMonth()
            readonly property bool heute: Z.gleicherTag(d, wurzel.jetzt)
            readonly property var anTag: wurzel.wochen[woche].balken.filter(b => b.von <= spalte && b.bis >= spalte)
            // Reihen, die Balken an diesem Tag belegen (Tage ohne Balken fangen oben an)
            readonly property int reihen: Math.min(wurzel.wochen[woche].reihen, Math.max(0, ...anTag.map(b => b.reihe + 1)))
            // Balken an diesem Tag, die keinen Platz mehr haben
            readonly property int versteckt: anTag.filter(b => b.reihe >= wurzel.wochen[woche].reihen).length
            readonly property var mitZeit: Z.amTag(wurzel.kal.sichtbare, d).filter(t => !t.ganztag && !Z.mehrtaegig(t)).sort((a, b) => a.beginn.localeCompare(b.beginn))
            readonly property int frei: wurzel.zeilen - reihen
            readonly property bool voll: mitZeit.length + (versteckt > 0 ? 1 : 0) > frei
            readonly property int zeigen: voll ? Math.max(0, frei - 1) : mitZeit.length
            readonly property int weitere: mitZeit.length - zeigen + versteckt
            x: wurzel.kwB + spalte * wurzel.zelleB
            y: kopf.height + woche * wurzel.zelleH
            width: wurzel.zelleB
            height: wurzel.zelleH
            Rectangle {
                anchors.fill: parent
                color: wurzel.ziehZiel === zelle.index ? Qt.alpha(Optik.akzent, 0.15) : zelle.heute ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.08 : 0.06) : zelle.d.getDay() === 0 || zelle.d.getDay() === 6 ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.025)) : "transparent"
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
                visible: zelle.spalte !== 0 || wurzel.mitKw
            }
            MouseArea {
                anchors.fill: parent
                onDoubleClicked: wurzel.kal.neu(Z.tagText(zelle.d) + "T09:00", Z.tagText(zelle.d) + "T" + Z.zz(9 + Math.floor(Einstellungen.wert("kalender.dauer", 60) / 60)) + ":" + Z.zz(Einstellungen.wert("kalender.dauer", 60) % 60), false)
            }
            Rectangle {
                anchors.right: parent.right
                anchors.rightMargin: 5
                y: 3
                width: Math.max(24, nr.implicitWidth + 12)
                height: 22
                radius: 11
                color: zelle.heute ? Optik.akzent : nrMaus.containsMouse ? Optik.beruehrt : "transparent"
                Schrift {
                    id: nr
                    anchors.centerIn: parent
                    text: zelle.d.getDate() === 1 ? zelle.d.toLocaleDateString(Sprache.gebiet, "d. MMM") : zelle.d.getDate()
                    font.weight: zelle.heute || zelle.d.getDate() === 1 ? Font.DemiBold : Font.Normal
                    font.features: ({ tnum: 1 })
                    color: zelle.heute ? Optik.aufAkzent : Optik.text
                    opacity: zelle.hier || zelle.heute ? 1 : 0.35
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
                y: 27 + zelle.reihen * wurzel.zeileH
                width: parent.width - 6
                spacing: 1
                opacity: zelle.hier ? 1 : 0.55
                Repeater {
                    model: zelle.mitZeit.slice(0, zelle.zeigen)
                    Rectangle {
                        id: chip
                        required property var modelData
                        readonly property bool gewaehlt: wurzel.kal.gewaehlt === modelData.uid + modelData.instanz
                        readonly property bool vorbei: Einstellungen.wert("kalender.vergangene", true) === true && Z.lies(modelData.ende) <= wurzel.jetzt
                        width: parent.width
                        height: wurzel.zeileH - 1
                        radius: 5
                        color: gewaehlt ? modelData.farbe : cm.containsMouse ? Optik.beruehrt : "transparent"
                        opacity: vorbei && !gewaehlt ? 0.6 : 1
                        Rectangle {
                            x: 5
                            width: 7
                            height: 7
                            radius: 3.5
                            anchors.verticalCenter: parent.verticalCenter
                            color: chip.gewaehlt ? "#ffffff" : chip.modelData.farbe
                        }
                        Schrift {
                            x: 16
                            width: parent.width - x - 3
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.titel
                            stufe: "klein"
                            leise: false
                            color: chip.gewaehlt ? "#ffffff" : Optik.text
                            rightPadding: zeitT.visible ? zeitT.width + 4 : 0
                        }
                        Schrift {
                            id: zeitT
                            visible: chip.width > 110
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: Z.spanne(chip.modelData).slice(0, 5)
                            stufe: "klein"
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
                                    const s = Math.floor((p.x - wurzel.kwB) / wurzel.zelleB), r = Math.floor((p.y - kopf.height) / wurzel.zelleH);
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
                                    wurzel.kal.oeffne(chip.modelData, chip);
                            }
                            onDoubleClicked: wurzel.kal.bearbeite(chip.modelData)
                        }
                    }
                }
                Schrift {
                    visible: zelle.weitere > 0
                    x: 6
                    height: wurzel.zeileH - 1
                    text: Sprache.t(zelle.weitere + " weitere", zelle.weitere + " more")
                    stufe: "klein"
                    groesse: Optik.klein - 1
                    font.weight: Font.DemiBold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.kal.zeigeTag(zelle.d)
                    }
                }
            }
        }
    }
    // Ganztägige und mehrtägige Termine als durchgehende Balken je Woche
    Repeater {
        model: 6
        Item {
            id: wochenZeile
            required property int index
            readonly property var w: wurzel.wochen[index]
            x: wurzel.kwB
            y: kopf.height + index * wurzel.zelleH + 27
            width: wurzel.zelleB * 7
            Repeater {
                model: wochenZeile.w.balken.filter(b => b.reihe < wochenZeile.w.reihen)
                TerminBalken {
                    required property var modelData
                    kal: wurzel.kal
                    t: modelData.t
                    spalteB: wurzel.zelleB
                    x: modelData.von * wurzel.zelleB + 3
                    y: modelData.reihe * wurzel.zeileH
                    width: (modelData.bis - modelData.von + 1) * wurzel.zelleB - 6
                    height: wurzel.zeileH - 1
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
            stufe: "klein"
            leise: false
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
