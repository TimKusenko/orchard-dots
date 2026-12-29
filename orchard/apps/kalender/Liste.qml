import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "zeit.js" as Z

// Liste: die nächsten Tage mit Terminen untereinander (Tag links groß, Termine rechts mit Uhrzeit, Ort,
// Kalender). Klick zeigt die Kurzinfo, Doppelklick bearbeitet, Klick auf den Tag öffnet ihn.
Item {
    id: wurzel

    required property var kal
    readonly property var tage: Z.nachTagen(kal.sichtbare, kal.von, kal.bis)
    property date jetzt: new Date()

    function relativ(d) {
        const n = Math.round((Z.tag(d) - Z.tag(jetzt)) / 86400000);
        return n === 0 ? Sprache.t("Heute", "Today") : n === 1 ? Sprache.t("Morgen", "Tomorrow") : n === -1 ? Sprache.t("Gestern", "Yesterday") : d.toLocaleDateString(Sprache.gebiet, "dddd");
    }

    ListView {
        id: ansicht
        anchors.fill: parent
        anchors.topMargin: 4
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.tage
        delegate: Item {
            id: tagZeile
            required property var modelData
            readonly property bool heute: Z.gleicherTag(modelData.tag, wurzel.jetzt)
            width: ansicht.width
            height: termine.implicitHeight + 12
            Rectangle {
                anchors.fill: parent
                radius: 14
                color: tagZeile.heute ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.08 : 0.06) : Optik.erhoben
            }
            // Tag
            Item {
                id: tagKopf
                x: 14
                y: 10
                width: 124
                height: 48
                Schrift {
                    id: tagZahl
                    text: tagZeile.modelData.tag.getDate()
                    stufe: "titel"
                    color: tagZeile.heute ? Optik.akzent : Optik.text
                    font.features: ({ tnum: 1 })
                }
                Column {
                    anchors.left: tagZahl.right
                    anchors.leftMargin: 8
                    anchors.verticalCenter: tagZahl.verticalCenter
                    width: parent.width - tagZahl.width - 8
                    Schrift {
                        width: parent.width
                        text: wurzel.relativ(tagZeile.modelData.tag)
                        stufe: "klein"
                        leise: !tagZeile.heute
                        color: tagZeile.heute ? Optik.akzent : Optik.leise
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        text: tagZeile.modelData.tag.toLocaleDateString(Sprache.gebiet, "MMM yyyy")
                        stufe: "klein"
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.kal.zeigeTag(tagZeile.modelData.tag)
                }
            }
            Column {
                id: termine
                x: tagKopf.x + tagKopf.width + 12
                y: 6
                width: parent.width - x - 8
                Repeater {
                    model: tagZeile.modelData.termine
                    Rectangle {
                        id: zeile
                        required property var modelData
                        readonly property bool gewaehlt: wurzel.kal.gewaehlt === modelData.uid + modelData.instanz
                        readonly property bool vorbei: Einstellungen.wert("kalender.vergangene", true) === true && Z.lies(modelData.ende) <= wurzel.jetzt
                        readonly property date s: Z.lies(modelData.beginn)
                        readonly property date e: Z.lies(modelData.ende)
                        width: termine.width
                        height: 44
                        radius: 10
                        color: gewaehlt ? Qt.alpha(modelData.farbe, 0.22) : zm.containsMouse ? Optik.beruehrt : "transparent"
                        opacity: vorbei && !gewaehlt ? 0.55 : 1
                        // Uhrzeit
                        Column {
                            x: 10
                            width: 92
                            anchors.verticalCenter: parent.verticalCenter
                            Schrift {
                                width: parent.width
                                text: zeile.modelData.ganztag ? Sprache.t("ganztägig", "all-day") : Z.gleicherTag(zeile.s, tagZeile.modelData.tag) ? Z.zz(zeile.s.getHours()) + ":" + Z.zz(zeile.s.getMinutes()) : Sprache.t("bis ", "until ") + Z.zz(zeile.e.getHours()) + ":" + Z.zz(zeile.e.getMinutes())
                                font.weight: Font.DemiBold
                                font.features: ({ tnum: 1 })
                            }
                            Schrift {
                                visible: !zeile.modelData.ganztag && Z.gleicherTag(zeile.s, tagZeile.modelData.tag)
                                width: parent.width
                                text: Z.zz(zeile.e.getHours()) + ":" + Z.zz(zeile.e.getMinutes())
                                stufe: "klein"
                                font.features: ({ tnum: 1 })
                            }
                        }
                        Rectangle {
                            x: 108
                            width: 4
                            height: 30
                            radius: 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: zeile.modelData.farbe
                        }
                        Column {
                            x: 124
                            width: parent.width - x - kalName.width - 24
                            anchors.verticalCenter: parent.verticalCenter
                            Schrift {
                                width: parent.width
                                text: zeile.modelData.titel || Sprache.t("Ohne Titel", "Untitled")
                                font.weight: Font.DemiBold
                                font.strikeout: zeile.modelData.status === "CANCELLED"
                            }
                            Schrift {
                                visible: text !== ""
                                width: parent.width
                                text: [zeile.modelData.ort, zeile.modelData.wiederholt ? Sprache.t("wiederholt sich", "repeats") : ""].filter(x => x !== "").join(" · ")
                                stufe: "klein"
                            }
                        }
                        Schrift {
                            id: kalName
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, 160)
                            visible: termine.width > 520
                            text: wurzel.kal.kalender.find(k => k.id === zeile.modelData.kalender)?.name ?? ""
                            stufe: "klein"
                            color: zeile.modelData.farbe
                        }
                        MouseArea {
                            id: zm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.kal.oeffne(zeile.modelData, zeile)
                            onDoubleClicked: wurzel.kal.bearbeite(zeile.modelData)
                        }
                    }
                }
            }
        }
        footer: Item {
            width: ansicht.width
            height: wurzel.tage.length > 0 ? 56 : 0
            Knopf {
                visible: wurzel.tage.length > 0
                anchors.centerIn: parent
                flach: true
                symbol: "expand_more"
                text: Sprache.t("Weitere " + wurzel.kal.listeTage + " Tage", "Next " + wurzel.kal.listeTage + " days")
                onGedrueckt: wurzel.kal.blaettere(1)
            }
        }
    }
    Leer {
        anchors.centerIn: parent
        visible: wurzel.tage.length === 0
        symbol: "event_available"
        titel: Sprache.t("Keine Termine", "No events")
        text: Sprache.t("In den nächsten " + wurzel.kal.listeTage + " Tagen ist nichts eingetragen.", "Nothing is planned for the next " + wurzel.kal.listeTage + " days.")
        knopf: Sprache.t("Neuer Termin", "New event")
        knopfSymbol: "add"
        onGedrueckt: wurzel.kal.neuSchnell()
    }
}
