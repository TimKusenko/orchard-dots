import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import "plan.js" as P

// Tagesplan: ein Tag als Zeitleiste mit allen Terminen; eigene Zeitblöcke (Kalender „Tagesplan“) lassen sich
// anlegen, ändern und abhaken. Rechts die offenen Aufgaben zum Einplanen – ein Klick legt einen Block in die nächste Lücke.
Seite {
    id: wurzel

    property string tag: Alltag.iso(new Date())
    property var d: null
    readonly property int stunde: 54
    readonly property bool breit: breite > 820
    readonly property int dauer: Math.max(15, Einstellungen.wert("alltag.blockMinuten", 60))
    readonly property int frueh: Math.max(0, Math.min(23, Einstellungen.wert("alltag.tagBeginn", 7))) * 60
    readonly property var zeitlich: (d?.termine ?? []).filter(x => !x.ganztag).map(x => Object.assign({}, x, { von: P.minuten(x.beginn, tag), bis: P.minuten(x.ende, tag) }))
    readonly property var lagen: P.spalten(zeitlich)
    property int jetzt: _minuteJetzt()

    function _minuteJetzt() {
        const n = new Date();
        return n.getHours() * 60 + n.getMinutes();
    }
    function lade() {
        Alltag.hole("alltag", "plan", { datum: tag }, o => {
            wurzel.d = o;
        });
    }
    function blaettere(n) {
        tag = Alltag.iso(new Date(Alltag.ausIso(tag).getTime() + n * 86400000 + 3600000));
    }
    function einplanen(a) {
        const ab = tag === Alltag.iso(new Date()) ? jetzt : frueh;
        const s = P.frei(zeitlich, ab, dauer, frueh);
        if (s < 0) {
            Alltag.melde(Sprache.t("An diesem Tag ist keine Lücke mehr frei.", "There is no free slot left on this day."), false);
            return;
        }
        Alltag.tue("alltag", "block", { datum: tag, von: P.uhr(s), bis: P.uhr(s + dauer), titel: a.titel, aufgabe: { liste: a.liste, uid: a.uid, titel: a.titel }, erinnerung: Einstellungen.wert("alltag.blockErinnerung", 5) }, () => Alltag.melde(Sprache.t("Eingeplant um %1", "Planned at %1").arg(P.uhr(s)), true));
    }
    // Heute: etwas vor „jetzt“; sonst der Tagesbeginn – aber nie über das Ende hinaus.
    function rolle() {
        const m = tag === Alltag.iso(new Date()) ? Math.max(0, jetzt - 90) : frueh;
        const y = leiste.mapToItem(sicht.contentItem, 0, 0).y + 6 + m * stunde / 60 - 12;
        sicht.contentY = Math.max(0, Math.min(sicht.contentHeight - sicht.height, y));
    }
    onTagChanged: {
        lade();
        Qt.callLater(rolle);
    }
    onVisibleChanged: if (visible) {
        jetzt = _minuteJetzt();
        lade();
    }
    Component.onCompleted: {
        lade();
        Qt.callLater(rolle);
    }
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }
    // Die Linie „jetzt“ rückt jede Minute weiter – nur solange die Seite zu sehen ist.
    Timer {
        interval: 60000
        repeat: true
        running: wurzel.visible
        onTriggered: wurzel.jetzt = wurzel._minuteJetzt()
    }

    aktionen: [
        Knopf {
            flach: true
            symbol: "chevron_left"
            Accessible.name: Sprache.t("Tag davor", "Previous day")
            onGedrueckt: wurzel.blaettere(-1)
        },
        Knopf {
            text: Alltag.tagName(wurzel.tag)
            aktiv: wurzel.tag === Alltag.iso(new Date())
            onGedrueckt: wurzel.tag = Alltag.iso(new Date())
        },
        Knopf {
            flach: true
            symbol: "chevron_right"
            Accessible.name: Sprache.t("Tag danach", "Next day")
            onGedrueckt: wurzel.blaettere(1)
        },
        Knopf {
            symbol: "add"
            text: Sprache.t("Zeitblock", "Time block")
            aktiv: true
            onGedrueckt: blatt.neu(P.frei(wurzel.zeitlich, wurzel.tag === Alltag.iso(new Date()) ? wurzel.jetzt : wurzel.frueh, wurzel.dauer, wurzel.frueh))
        }
    ]

    // Ganztägiges oben
    Flow {
        Layout.fillWidth: true
        visible: (wurzel.d?.termine ?? []).some(x => x.ganztag)
        spacing: 6
        Repeater {
            model: (wurzel.d?.termine ?? []).filter(x => x.ganztag)
            Rectangle {
                required property var modelData
                height: 28
                width: Math.min(260, ganzText.implicitWidth + 24)
                radius: 8
                color: Qt.alpha(modelData.farbe, 0.2)
                Schrift {
                    id: ganzText
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    text: modelData.titel
                    groesse: Optik.klein + 1
                }
            }
        }
    }

    RowLayout {
        id: reihe
        Layout.fillWidth: true
        spacing: 18

        // Zeitleiste
        Item {
            id: leiste
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            Layout.preferredHeight: 24 * wurzel.stunde + 12
            readonly property int links: 52

            // Stundenlinien und Beschriftung
            Repeater {
                model: 25
                Item {
                    required property int index
                    y: 6 + index * wurzel.stunde
                    width: leiste.width
                    Schrift {
                        width: leiste.links - 10
                        y: -8
                        height: 16
                        horizontalAlignment: Text.AlignRight
                        text: String(index).padStart(2, "0") + ":00"
                        leise: true
                        groesse: Optik.klein
                    }
                    Rectangle {
                        x: leiste.links
                        width: leiste.width - leiste.links
                        height: 1
                        color: Optik.linie
                    }
                }
            }
            // Klick ins Leere: neuer Block zu dieser halben Stunde
            MouseArea {
                x: leiste.links
                y: 6
                width: leiste.width - leiste.links
                height: 24 * wurzel.stunde
                cursorShape: Qt.PointingHandCursor
                onClicked: m => blatt.neu(Math.floor(m.y / wurzel.stunde * 2) * 30)
            }
            // Termine und Blöcke
            Repeater {
                model: wurzel.zeitlich
                Rectangle {
                    id: kasten
                    required property var modelData
                    required property int index
                    readonly property var lage: wurzel.lagen[index] ?? { spalte: 0, anzahl: 1 }
                    readonly property real spaltenBreite: (leiste.width - leiste.links - 6) / lage.anzahl
                    x: leiste.links + 4 + lage.spalte * spaltenBreite
                    y: 6 + modelData.von * wurzel.stunde / 60 + 1
                    width: spaltenBreite - 4
                    height: Math.max(22, (Math.max(modelData.bis, modelData.von + 15) - modelData.von) * wurzel.stunde / 60 - 2)
                    radius: 8
                    color: Qt.alpha(modelData.farbe, modelData.block ? (modelData.erledigt ? 0.14 : 0.3) : 0.18)
                    border.width: modelData.block ? 1 : 0
                    border.color: Qt.alpha(modelData.farbe, 0.7)
                    clip: true
                    Rectangle {
                        width: 4
                        height: parent.height
                        radius: 2
                        color: kasten.modelData.farbe
                    }
                    Rectangle {
                        id: haken
                        visible: kasten.modelData.block
                        x: parent.width - 28
                        y: 5
                        width: 20
                        height: 20
                        radius: 10
                        color: kasten.modelData.erledigt ? kasten.modelData.farbe : "transparent"
                        border.width: 2
                        border.color: kasten.modelData.farbe
                        z: 2
                        Symbol {
                            anchors.centerIn: parent
                            visible: kasten.modelData.erledigt
                            name: "check"
                            groesse: 14
                            color: "white"
                        }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -4
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Alltag.tue("alltag", "block_erledigt", { uid: kasten.modelData.uid, an: !kasten.modelData.erledigt })
                        }
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: kasten.modelData.erledigt
                        Accessible.name: Sprache.t("Erledigt", "Done")
                    }
                    Column {
                        x: 12
                        y: 4
                        width: parent.width - (kasten.modelData.block ? 44 : 18)
                        Schrift {
                            width: parent.width
                            text: kasten.modelData.titel + (kasten.height > 40 ? "" : "   " + P.uhr(kasten.modelData.von) + "–" + P.uhr(kasten.modelData.bis))
                            elide: Text.ElideRight
                            font.weight: Font.DemiBold
                            font.strikeout: kasten.modelData.erledigt
                            groesse: Optik.klein + 1
                        }
                        Schrift {
                            visible: kasten.height > 40
                            width: parent.width
                            text: P.uhr(kasten.modelData.von) + "–" + P.uhr(kasten.modelData.bis) + (kasten.modelData.ort ? "  ·  " + kasten.modelData.ort : "")
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: kasten.modelData.block ? blatt.zeige(kasten.modelData) : Quickshell.execDetached(["orchard-app", "kalender", "tag:" + wurzel.tag])
                    }
                }
            }
            // Jetzt
            Rectangle {
                visible: wurzel.tag === Alltag.iso(new Date())
                x: leiste.links - 5
                y: 6 + wurzel.jetzt * wurzel.stunde / 60 - 1
                width: leiste.width - leiste.links + 5
                height: 2
                color: Optik.warnung
                z: 5
                Rectangle {
                    width: 10
                    height: 10
                    radius: 5
                    y: -4
                    color: Optik.warnung
                }
            }
        }

        // Offene Aufgaben zum Einplanen
        Kachel {
            id: einplanen
            visible: wurzel.breit
            // bleibt beim Scrollen im Blick (verschoben statt neu angeordnet)
            transform: Translate {
                y: Math.max(0, Math.min(leiste.height - einplanen.height, wurzel.sicht.contentY - reihe.mapToItem(wurzel.sicht.contentItem, 0, 0).y - einplanen.y + 12))
            }
            Layout.preferredWidth: 280
            Layout.fillWidth: false
            Layout.alignment: Qt.AlignTop
            symbol: "playlist_add"
            titel: Sprache.t("Einplanen", "Schedule")
            ton: "#13a07f"
            Schrift {
                Layout.fillWidth: true
                text: (wurzel.d?.offen ?? []).length === 0 ? Sprache.t("Keine offenen Aufgaben.", "No open tasks.") : Sprache.t("Klick legt einen Block von %1 Minuten in die nächste Lücke.", "A click puts a %1-minute block into the next free slot.").arg(wurzel.dauer)
                leise: true
                wrapMode: Text.Wrap
                groesse: Optik.klein
            }
            Repeater {
                model: (wurzel.d?.offen ?? []).slice(0, 14)
                Eintrag {
                    required property var modelData
                    titel: modelData.titel
                    text: modelData.faellig ? Alltag.tagName(modelData.faellig.slice(0, 10)) : ""
                    farbe: modelData.farbe
                    rechts: "+"
                    onGewaehlt: wurzel.einplanen(modelData)
                }
            }
        }
    }

    blaetter: Blatt {
        id: blatt
        property var b: null
        property int erinnerung: 5
        titel: b ? Sprache.t("Zeitblock", "Time block") : Sprache.t("Neuer Zeitblock", "New time block")
        breite: 420
        function neu(minute) {
            const m = minute < 0 ? wurzel.frueh : minute;
            b = null;
            titelFeld.text = "";
            vonFeld.text = P.uhr(m);
            bisFeld.text = P.uhr(Math.min(24 * 60, m + wurzel.dauer));
            notizFeld.text = "";
            erinnerung = Einstellungen.wert("alltag.blockErinnerung", 5);
            auf();
            titelFeld.fokus();
        }
        function zeige(x) {
            b = x;
            titelFeld.text = x.titel;
            vonFeld.text = P.uhr(x.von);
            bisFeld.text = P.uhr(x.bis);
            notizFeld.text = x.notiz ?? "";
            erinnerung = (x.erinnerung ?? []).length > 0 ? x.erinnerung[0] : -1;
            auf();
        }
        function sichern() {
            const v = P.lies(vonFeld.text), z = P.lies(bisFeld.text);
            vonFeld.falsch = v < 0;
            bisFeld.falsch = z < 0;
            if (v < 0 || z < 0)
                return;
            const a = { datum: wurzel.tag, von: P.uhr(v), bis: P.uhr(z), titel: titelFeld.text, notiz: notizFeld.text, erinnerung: erinnerung };
            if (b)
                a.uid = b.uid;
            Alltag.tue("alltag", "block", a);
            zu();
        }
        Feld {
            id: titelFeld
            width: parent.width
            titel: Sprache.t("Was", "What")
            hinweis: Sprache.t("z. B. Konzentriert arbeiten", "e.g. Focused work")
            onAngenommen: blatt.sichern()
        }
        Row {
            spacing: 10
            Feld {
                id: vonFeld
                width: 120
                titel: Sprache.t("Von", "From")
                onAngenommen: blatt.sichern()
                eingabe.onTextChanged: falsch = false
            }
            Feld {
                id: bisFeld
                width: 120
                titel: Sprache.t("Bis", "Until")
                onAngenommen: blatt.sichern()
                eingabe.onTextChanged: falsch = false
            }
        }
        Schrift {
            text: Sprache.t("Erinnern", "Remind")
            leise: true
            groesse: Optik.klein
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: [[-1, "Nicht", "Off"], [0, "Zum Beginn", "At start"], [5, "5 min vorher", "5 min before"], [15, "15 min vorher", "15 min before"]]
                Knopf {
                    required property var modelData
                    text: Sprache.t(modelData[1], modelData[2])
                    aktiv: blatt.erinnerung === modelData[0]
                    onGedrueckt: blatt.erinnerung = modelData[0]
                }
            }
        }
        Schrift {
            visible: blatt.b?.aufgabe ?? false
            width: parent.width
            text: Sprache.t("Gehört zur Aufgabe „%1“ – abhaken hakt sie mit ab.", "Belongs to the task “%1” – checking it off completes the task too.").arg(blatt.b?.aufgabe?.titel ?? "")
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
        }
        Feld {
            id: notizFeld
            width: parent.width
            mehrzeilig: true
            titel: Sprache.t("Notiz", "Note")
        }
        knoepfe: [
            Knopf {
                visible: blatt.b !== null
                symbol: "delete"
                flach: true
                Accessible.name: Sprache.t("Löschen", "Delete")
                onGedrueckt: {
                    Alltag.tue("alltag", "block_loesche", { uid: blatt.b.uid });
                    blatt.zu();
                }
            },
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: blatt.zu()
            },
            Knopf {
                text: Sprache.t("Sichern", "Save")
                aktiv: true
                onGedrueckt: blatt.sichern()
            }
        ]
    }
}
