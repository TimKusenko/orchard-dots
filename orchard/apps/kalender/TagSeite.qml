import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Rechte Spalte der Tagesansicht: der Tag auf einen Blick – Termine, freie Zeit (8–20 Uhr) und fällige
// Erinnerungen zum Abhaken. Klick auf einen Termin zeigt die Kurzinfo, auf freie Zeit legt dort einen an.
Item {
    id: wurzel

    required property var kal
    property date tag: new Date()
    property date jetzt: new Date()
    readonly property bool heute: Z.gleicherTag(tag, jetzt)
    readonly property var termine: Z.amTag(kal.sichtbare, tag).sort((a, b) => (b.ganztag - a.ganztag) || a.beginn.localeCompare(b.beginn))
    readonly property var luecken: Z.frei(kal.sichtbare, tag, heute ? Math.max(8 * 60, Z.runde(jetzt.getHours() * 60 + jetzt.getMinutes() + 7, 15)) : 8 * 60, 20 * 60, 30)
    readonly property var faellig: kal.aufgaben.filter(a => !a.erledigt && a.faellig !== "" && (heute ? a.faellig.slice(0, 10) <= Z.tagText(tag) : a.faellig.slice(0, 10) === Z.tagText(tag)))

    function uhr(m) {
        return Z.zz(Math.floor(m / 60)) + ":" + Z.zz(m % 60);
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Optik.erhoben
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 16
        contentHeight: spalte.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: parent.width
            spacing: 6
            Schrift {
                width: parent.width
                text: wurzel.heute ? Sprache.t("Heute", "Today") : wurzel.tag.toLocaleDateString(Sprache.gebiet, "dddd")
                stufe: "abschnitt"
                color: wurzel.heute ? Optik.akzent : Optik.leise
            }
            Schrift {
                width: parent.width
                text: wurzel.tag.toLocaleDateString(Sprache.gebiet, "d. MMMM")
                stufe: "titel"
            }
            Schrift {
                width: parent.width
                wrapMode: Text.Wrap
                stufe: "klein"
                text: wurzel.termine.length === 0 ? Sprache.t("Keine Termine – der Tag ist frei.", "No events – the day is free.") : Sprache.t(wurzel.termine.length === 1 ? "1 Termin" : wurzel.termine.length + " Termine", wurzel.termine.length === 1 ? "1 event" : wurzel.termine.length + " events") + (wurzel.faellig.length > 0 ? Sprache.t(" · " + wurzel.faellig.length + " fällig", " · " + wurzel.faellig.length + " due") : "")
            }
            Item {
                width: 1
                height: 8
            }
            // Termine
            Repeater {
                model: wurzel.termine
                Rectangle {
                    id: z
                    required property var modelData
                    readonly property bool gewaehlt: wurzel.kal.gewaehlt === modelData.uid + modelData.instanz
                    width: spalte.width
                    height: 46
                    radius: 10
                    color: gewaehlt ? Qt.alpha(modelData.farbe, 0.22) : zm.containsMouse ? Optik.beruehrt : "transparent"
                    opacity: Einstellungen.wert("kalender.vergangene", true) === true && Z.lies(modelData.ende) <= wurzel.jetzt && !gewaehlt ? 0.55 : 1
                    Rectangle {
                        x: 8
                        width: 4
                        height: 30
                        radius: 2
                        anchors.verticalCenter: parent.verticalCenter
                        color: z.modelData.farbe
                    }
                    Column {
                        x: 20
                        width: parent.width - 28
                        anchors.verticalCenter: parent.verticalCenter
                        Schrift {
                            width: parent.width
                            text: z.modelData.titel || Sprache.t("Ohne Titel", "Untitled")
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            width: parent.width
                            text: (z.modelData.ganztag ? Sprache.t("ganztägig", "all-day") : Z.spanne(z.modelData)) + (z.modelData.ort !== "" ? " · " + z.modelData.ort : "")
                            stufe: "klein"
                            font.features: ({ tnum: 1 })
                        }
                    }
                    MouseArea {
                        id: zm
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.kal.oeffne(z.modelData, z)
                        onDoubleClicked: wurzel.kal.bearbeite(z.modelData)
                    }
                }
            }
            // Freie Zeit
            Schrift {
                visible: wurzel.luecken.length > 0
                topPadding: 12
                width: parent.width
                text: Sprache.t("Freie Zeit", "Free time")
                stufe: "abschnitt"
            }
            Flow {
                visible: wurzel.luecken.length > 0
                width: parent.width
                spacing: 6
                Repeater {
                    model: wurzel.luecken.slice(0, 6)
                    Rectangle {
                        id: lz
                        required property var modelData
                        width: lt.implicitWidth + 22
                        height: 28
                        radius: 14
                        color: lm.containsMouse ? Qt.alpha(Optik.akzent, 0.2) : Qt.alpha(Optik.akzent, 0.1)
                        Schrift {
                            id: lt
                            anchors.centerIn: parent
                            text: wurzel.uhr(lz.modelData[0]) + " – " + wurzel.uhr(lz.modelData[1])
                            stufe: "klein"
                            leise: false
                            color: Optik.akzent
                            font.features: ({ tnum: 1 })
                        }
                        MouseArea {
                            id: lm
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: Sprache.t("Hier einen Termin anlegen", "Add an event here")
                            onClicked: {
                                const d = wurzel.tag, a = lz.modelData[0];
                                const b = Math.min(lz.modelData[1], a + Einstellungen.wert("kalender.dauer", 60));
                                wurzel.kal.neu(Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, a)), Z.zeitText(new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, b)), false);
                            }
                        }
                    }
                }
            }
            // Fällige Erinnerungen
            Schrift {
                visible: wurzel.faellig.length > 0
                topPadding: 12
                width: parent.width
                text: Sprache.t("Erinnerungen", "Reminders")
                stufe: "abschnitt"
            }
            Repeater {
                model: wurzel.faellig
                Item {
                    id: a
                    required property var modelData
                    width: spalte.width
                    height: 34
                    Rectangle {
                        x: 6
                        width: 18
                        height: 18
                        radius: 9
                        anchors.verticalCenter: parent.verticalCenter
                        color: "transparent"
                        border.width: 2
                        border.color: a.modelData.farbe
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -6
                            cursorShape: Qt.PointingHandCursor
                            Accessible.name: Sprache.t("Erledigt", "Done")
                            onClicked: {
                                Klang.spiele("an");
                                wurzel.kal.erledige(a.modelData, true);
                            }
                        }
                    }
                    Schrift {
                        x: 34
                        width: parent.width - 34
                        anchors.verticalCenter: parent.verticalCenter
                        text: a.modelData.titel
                        color: a.modelData.faellig.slice(0, 10) < Z.tagText(wurzel.jetzt) ? Optik.warnung : Optik.text
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: wurzel.kal.oeffneAufgabe(a.modelData)
                        }
                    }
                }
            }
        }
    }
}
