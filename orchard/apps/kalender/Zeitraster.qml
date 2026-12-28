import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Tag und Woche: oben die ganztägigen Termine, darunter die Stunden. Termine ziehen verschiebt sie
// (auch auf andere Tage), die untere Kante zieht die Dauer, Ziehen auf leerer Fläche legt einen neuen an.
Item {
    id: wurzel

    required property var kal // Kalender.qml
    property date start: new Date()
    property int tage: 7
    readonly property real stunde: Einstellungen.wert("kalender.stundenHoehe", 48)
    readonly property real zeitB: 52
    readonly property real spalteB: (width - zeitB - 8) / tage
    readonly property var balken: Z.balken(kal.sichtbare, start, tage)
    readonly property int reihen: Math.max(0, ...balken.map(b => b.reihe + 1))
    readonly property real ganzH: tage === 1 && reihen === 0 ? 30 : Math.max(30, Math.min(4, reihen) * 22 + 8)
    property date jetzt: new Date()
    readonly property int jetztMin: jetzt.getHours() * 60 + jetzt.getMinutes()
    readonly property bool dimmen: Einstellungen.wert("kalender.vergangene", true) === true
    readonly property int raster: 15

    function zuJetzt() {
        const h = gleicheWoche() ? jetzt.getHours() - 1.5 : 7.5;
        flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, h * stunde));
    }
    function gleicheWoche() {
        return jetzt >= start && jetzt < Z.plusTage(start, tage);
    }
    Component.onCompleted: Qt.callLater(zuJetzt)
    onStartChanged: Qt.callLater(zuJetzt)
    Timer {
        interval: 60000
        repeat: true
        running: true
        onTriggered: wurzel.jetzt = new Date()
    }

    // ── Kopf: Wochentage ──
    Row {
        id: kopf
        x: wurzel.zeitB
        width: parent.width - x
        height: 46
        Repeater {
            model: wurzel.tage
            Item {
                id: kt
                required property int index
                readonly property date d: Z.plusTage(wurzel.start, index)
                readonly property bool heute: Z.gleicherTag(d, wurzel.jetzt)
                width: wurzel.spalteB
                height: kopf.height
                Row {
                    anchors.centerIn: parent
                    spacing: wurzel.spalteB < 84 ? 3 : 6
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        // Schmale Spalten: nur der Anfangsbuchstabe, sehr schmale: nur die Zahl
                        visible: wurzel.spalteB >= 56
                        text: wurzel.spalteB < 84 ? Sprache.gebiet.dayName(kt.d.getDay(), Locale.NarrowFormat) : kt.d.toLocaleDateString(Sprache.gebiet, wurzel.tage === 1 ? "dddd" : "ddd")
                        stufe: "klein"
                        font.weight: kt.heute ? Font.DemiBold : Font.Normal
                        color: kt.heute ? Optik.akzent : Optik.leise
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(28, zahl.implicitWidth + 12)
                        height: 28
                        radius: 14
                        color: kt.heute ? Optik.akzent : "transparent"
                        Schrift {
                            id: zahl
                            anchors.centerIn: parent
                            text: kt.d.getDate()
                            stufe: "ueberschrift"
                            color: kt.heute ? Optik.aufAkzent : Optik.text
                        }
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    enabled: wurzel.tage > 1
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kal.zeigeTag(kt.d)
                }
            }
        }
    }

    // ── Ganztägig ──
    Item {
        id: ganz
        anchors.top: kopf.bottom
        width: parent.width
        height: wurzel.ganzH
        Schrift {
            width: wurzel.zeitB - 8
            height: 22
            y: 4
            horizontalAlignment: Text.AlignRight
            text: Sprache.t("ganzt.", "all-day")
            stufe: "klein"
            groesse: Optik.klein - 1
        }
        MouseArea {
            x: wurzel.zeitB
            width: parent.width - x
            height: parent.height
            onDoubleClicked: e => {
                const d = Z.plusTage(wurzel.start, Math.floor(e.x / wurzel.spalteB));
                wurzel.kal.neu(Z.tagText(d), Z.tagText(Z.plusTage(d, 1)), true);
            }
        }
        Repeater {
            model: wurzel.balken.filter(b => b.reihe < 4)
            TerminBalken {
                required property var modelData
                kal: wurzel.kal
                t: modelData.t
                x: wurzel.zeitB + modelData.von * wurzel.spalteB + 2
                y: 4 + modelData.reihe * 22
                width: (modelData.bis - modelData.von + 1) * wurzel.spalteB - 4
                height: 20
                spalteB: wurzel.spalteB
            }
        }
        Schrift {
            visible: wurzel.reihen > 4
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            text: "+" + wurzel.balken.filter(b => b.reihe >= 4).length
            stufe: "klein"
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Optik.linie
        }
    }

    // ── Stunden ──
    Flickable {
        id: flick
        anchors {
            top: ganz.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        contentHeight: 24 * wurzel.stunde + 12
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: !zieher.aktiv
        Item {
            id: flaeche
            width: flick.width
            height: flick.contentHeight
            Repeater {
                model: 25
                Item {
                    required property int index
                    y: index * wurzel.stunde + 6
                    width: flaeche.width
                    Schrift {
                        visible: index > 0 && index < 24
                        width: wurzel.zeitB - 10
                        y: -8
                        height: 16
                        horizontalAlignment: Text.AlignRight
                        text: String(index).padStart(2, "0") + ":00"
                        stufe: "klein"
                        groesse: Optik.klein - 1
                        // Neben der Jetzt-Marke ausblenden, sonst überlappen sich die Zahlen
                        opacity: wurzel.gleicheWoche() && Math.abs(index * 60 - wurzel.jetztMin) < 18 ? 0 : 1
                        font.features: ({ tnum: 1 })
                    }
                    Rectangle {
                        x: wurzel.zeitB
                        width: flaeche.width - x
                        height: 1
                        color: Optik.linie
                        opacity: 0.7
                    }
                }
            }
            // Jetzt: feine Linie über alle Tage der Woche, kräftig nur am heutigen Tag (unten je Tag)
            Rectangle {
                visible: wurzel.gleicheWoche() && wurzel.tage > 1
                z: 40
                x: wurzel.zeitB
                y: 6 + wurzel.jetztMin / 60 * wurzel.stunde
                width: flaeche.width - x
                height: 1
                color: Optik.warnung
                opacity: 0.4
            }
            // Jetzt: Uhrzeit als kleine Marke in der Stundenspalte
            Rectangle {
                visible: wurzel.gleicheWoche()
                z: 60
                x: 4
                y: 6 + wurzel.jetztMin / 60 * wurzel.stunde - height / 2
                width: wurzel.zeitB - 8
                height: 18
                radius: 9
                color: Optik.warnung
                Schrift {
                    anchors.centerIn: parent
                    text: Z.zz(wurzel.jetzt.getHours()) + ":" + Z.zz(wurzel.jetzt.getMinutes())
                    groesse: Optik.klein - 1
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                    color: "#ffffff"
                }
            }
            Repeater {
                model: wurzel.tage
                Rectangle {
                    required property int index
                    readonly property date d: Z.plusTage(wurzel.start, index)
                    x: wurzel.zeitB + index * wurzel.spalteB
                    y: 6
                    width: 1
                    height: 24 * wurzel.stunde
                    color: Optik.linie
                    opacity: 0.7
                    // Wochenende leicht abgesetzt
                    Rectangle {
                        visible: wurzel.tage > 1 && (parent.d.getDay() === 0 || parent.d.getDay() === 6)
                        x: 1
                        width: wurzel.spalteB - 1
                        height: parent.height
                        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.025) : Qt.rgba(0, 0, 0, 0.025)
                    }
                }
            }
            // Leere Fläche: Doppelklick legt an, Ziehen legt eine Spanne an
            MouseArea {
                id: zieher
                property bool aktiv: false
                property real vonM: 0
                property real bisM: 0
                property int spalte: 0
                x: wurzel.zeitB
                y: 6
                width: flaeche.width - x
                height: 24 * wurzel.stunde
                preventStealing: aktiv
                function minute(yy) {
                    return Math.max(0, Math.min(1440, Z.runde(yy / wurzel.stunde * 60, wurzel.raster)));
                }
                onPressed: e => {
                    spalte = Math.max(0, Math.min(wurzel.tage - 1, Math.floor(e.x / wurzel.spalteB)));
                    vonM = Math.floor(e.y / wurzel.stunde * 60 / wurzel.raster) * wurzel.raster;
                    bisM = vonM;
                    aktiv = false;
                }
                onPositionChanged: e => {
                    if (!pressed)
                        return;
                    const m = minute(e.y);
                    if (!aktiv && Math.abs(m - vonM) >= wurzel.raster)
                        aktiv = true;
                    if (aktiv)
                        bisM = m;
                }
                onReleased: {
                    if (aktiv) {
                        const a = Math.min(vonM, bisM), b = Math.max(vonM, bisM);
                        const d = Z.plusTage(wurzel.start, spalte);
                        wurzel.kal.neu(Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, a)), Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, Math.max(b, a + wurzel.raster))), false);
                    }
                    aktiv = false;
                }
                onDoubleClicked: e => {
                    const d = Z.plusTage(wurzel.start, spalte);
                    const m = Math.floor(e.y / wurzel.stunde * 2) * 30;
                    const dauer = Einstellungen.wert("kalender.dauer", 60);
                    wurzel.kal.neu(Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, m)), Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, m + dauer)), false);
                }
                Rectangle {
                    visible: zieher.aktiv
                    x: zieher.spalte * wurzel.spalteB + 2
                    y: Math.min(zieher.vonM, zieher.bisM) / 60 * wurzel.stunde
                    width: wurzel.spalteB - 4
                    height: Math.max(wurzel.stunde / 4, Math.abs(zieher.bisM - zieher.vonM) / 60 * wurzel.stunde)
                    radius: 6
                    color: Qt.alpha(Optik.akzent, 0.3)
                    border.width: 1
                    border.color: Optik.akzent
                }
            }
            // Termine je Tag
            Repeater {
                model: wurzel.tage
                Item {
                    id: tagSpalte
                    required property int index
                    readonly property date d: Z.plusTage(wurzel.start, index)
                    readonly property var gelegt: Z.lege(Z.amTag(wurzel.kal.sichtbare, d), d)
                    x: wurzel.zeitB + index * wurzel.spalteB
                    y: 6
                    width: wurzel.spalteB
                    height: 24 * wurzel.stunde
                    Repeater {
                        model: tagSpalte.gelegt
                        TerminBlock {
                            required property var modelData
                            kal: wurzel.kal
                            t: modelData.t
                            stunde: wurzel.stunde
                            spalteB: wurzel.spalteB
                            tageLinks: tagSpalte.index
                            tageRechts: wurzel.tage - 1 - tagSpalte.index
                            raster: wurzel.raster
                            vorbei: wurzel.dimmen && Z.lies(modelData.t.ende) <= wurzel.jetzt
                            x: 2 + modelData.spalte * (wurzel.spalteB - 4) / modelData.spalten
                            y: modelData.oben / 60 * wurzel.stunde
                            width: (wurzel.spalteB - 4) / modelData.spalten - (modelData.spalten > 1 ? 2 : 0)
                            height: Math.max(18, (modelData.unten - modelData.oben) / 60 * wurzel.stunde - 2)
                        }
                    }
                    // Jetzt-Linie
                    Rectangle {
                        visible: Z.gleicherTag(tagSpalte.d, wurzel.jetzt)
                        y: (wurzel.jetzt.getHours() * 60 + wurzel.jetzt.getMinutes()) / 60 * wurzel.stunde
                        width: parent.width
                        height: 2
                        color: Optik.warnung
                        z: 50
                        Rectangle {
                            x: -5
                            y: -4
                            width: 10
                            height: 10
                            radius: 5
                            color: Optik.warnung
                        }
                    }
                }
            }
        }
    }
    WheelHandler {
        // Strg + Rad: Stunden höher oder niedriger
        acceptedModifiers: Qt.ControlModifier
        onWheel: e => Einstellungen.setze("kalender.stundenHoehe", Math.max(32, Math.min(96, wurzel.stunde + (e.angleDelta.y > 0 ? 8 : -8))))
    }
}
