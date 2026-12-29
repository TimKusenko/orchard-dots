import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender
import "zeit.js" as Z

// Wecker: Karten mit großer Uhrzeit, Wochentagen, Restzeit und Schalter; ein Blatt zum Stellen.
// Geklingelt wird in der Oberfläche (dienste/Wecker) – auch wenn die Uhr zu ist.
Item {
    id: wurzel

    property real jetzt: Date.now()
    Timer {
        interval: 20000
        repeat: true
        running: wurzel.visible
        onTriggered: wurzel.jetzt = Date.now()
    }
    function neu() {
        blatt.zeige(null);
    }

    // Kopf: wann der nächste Wecker klingelt
    Column {
        id: kopf
        x: Rahmen.rand
        y: 14
        width: parent.width - 2 * Rahmen.rand
        spacing: 2
        Schrift {
            stufe: "abschnitt"
            text: Sprache.t("Nächster Wecker", "Next alarm")
            visible: Wecker.naechsterWecker > 0
        }
        Schrift {
            width: parent.width
            stufe: "ueberschrift"
            text: Wecker.naechsterWecker > 0 ? new Date(Wecker.naechsterWecker).toLocaleString(Sprache.gebiet, "dddd, HH:mm") + "  ·  " + Z.bis(Wecker.naechsterWecker - wurzel.jetzt, Sprache.deutsch) : Sprache.t("Kein Wecker an", "No alarm on")
            visible: Wecker.wecker.length > 0
        }
    }
    ListView {
        id: liste
        anchors {
            top: kopf.bottom
            topMargin: 12
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        model: Wecker.wecker
        delegate: Item {
            id: zeile
            required property var modelData
            readonly property var schlaeft: Wecker.schlummer.find(s => s.id === modelData.id) ?? null
            readonly property real naechstes: Wecker.naechstesMal(modelData, wurzel.jetzt)
            readonly property bool ausgelassen: (modelData.auslassen ?? 0) > wurzel.jetzt
            width: liste.width
            height: 104
            Rectangle {
                id: karte
                x: Rahmen.rand
                width: parent.width - 2 * Rahmen.rand
                height: parent.height
                radius: Optik.kartenRundung
                color: zm.containsMouse ? Qt.tint(Rahmen.karte, Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03)) : Rahmen.karte
                border.width: 1
                border.color: Optik.kartenLinie
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            MouseArea {
                id: zm
                anchors.fill: karte
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: blatt.zeige(zeile.modelData)
            }
            Column {
                x: karte.x + 20
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                opacity: zeile.modelData.an ? 1 : 0.5
                Row {
                    spacing: 12
                    Schrift {
                        id: zeitText
                        text: zeile.modelData.zeit
                        groesse: 42
                        font.weight: Font.Light
                        font.features: { "tnum": 1 }
                    }
                    Schrift {
                        anchors.baseline: zeitText.baseline
                        text: zeile.modelData.name || Sprache.t("Wecker", "Alarm")
                        stufe: "ueberschrift"
                        font.weight: Font.Normal
                    }
                }
                // Wochentage als kleine Marken (Mo zuerst)
                Row {
                    spacing: 4
                    Repeater {
                        model: [1, 2, 3, 4, 5, 6, 0]
                        Rectangle {
                            id: tm
                            required property int modelData
                            readonly property bool an: (zeile.modelData.tage ?? []).indexOf(modelData) >= 0
                            visible: (zeile.modelData.tage ?? []).length > 0
                            width: 26
                            height: 20
                            radius: 6
                            color: an ? Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.22) : "transparent"
                            Schrift {
                                anchors.centerIn: parent
                                groesse: Optik.klein - 1
                                font.weight: tm.an ? Font.DemiBold : Font.Normal
                                color: tm.an ? Optik.text : Optik.leise
                                opacity: tm.an ? 1 : 0.6
                                text: Sprache.gebiet.dayName(tm.modelData, Locale.ShortFormat).slice(0, 2)
                            }
                        }
                    }
                    Schrift {
                        visible: (zeile.modelData.tage ?? []).length === 0
                        stufe: "klein"
                        text: Z.tageText([], Sprache.deutsch)
                    }
                }
            }
            Row {
                anchors.right: karte.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    stufe: "klein"
                    horizontalAlignment: Text.AlignRight
                    visible: zeile.modelData.an && karte.width > 520
                    text: zeile.schlaeft ? Sprache.t("schlummert bis ", "snoozing until ") + new Date(zeile.schlaeft.bis).toLocaleTimeString(Sprache.gebiet, "HH:mm") : zeile.ausgelassen ? Sprache.t("Nächstes Mal ausgelassen", "Next one skipped") : zeile.naechstes > 0 ? Z.bis(zeile.naechstes - wurzel.jetzt, Sprache.deutsch) : ""
                }
                // Nur bei Wiederholung: das nächste Klingeln auslassen (Urlaub, Feiertag).
                Knopf {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: zeile.modelData.an && (zeile.modelData.tage ?? []).length > 0
                    // ruhig, bis man über die Karte fährt (mit Tab erreichbar bleibt er immer)
                    opacity: zm.containsMouse || beruehrt || activeFocus || zeile.ausgelassen ? 1 : 0.35
                    flach: !zeile.ausgelassen
                    symbol: zeile.ausgelassen ? "event_repeat" : "event_busy"
                    Accessible.name: zeile.ausgelassen ? Sprache.t("Doch klingeln", "Ring after all") : Sprache.t("Nächstes Mal auslassen", "Skip next")
                    onGedrueckt: Wecker.weckerAuslassen(zeile.modelData.id)
                }
                Schalter {
                    anchors.verticalCenter: parent.verticalCenter
                    an: zeile.modelData.an
                    name: Sprache.t("Wecker an", "Alarm on")
                    onUmgeschaltet: n => Wecker.weckerSetze(Object.assign({}, zeile.modelData, { an: n, auslassen: 0 }))
                }
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: Wecker.wecker.length === 0
            symbol: "alarm"
            titel: Sprache.t("Kein Wecker", "No alarms")
            text: Sprache.t("Wecker klingeln auch bei geschlossener Uhr und gesperrtem Bildschirm.", "Alarms ring even with Clock closed and the screen locked.")
            knopf: Sprache.t("Wecker stellen", "Set alarm")
            knopfSymbol: "add"
            onGedrueckt: wurzel.neu()
        }
    }

    Blatt {
        id: blatt
        property var w: null
        property var tage: []
        property bool schlummern: true
        property string ton: ""
        titel: w ? Sprache.t("Wecker ändern", "Edit alarm") : Sprache.t("Wecker stellen", "Set alarm")
        breite: 420
        function zeige(wecker) {
            w = wecker;
            const t = (wecker?.zeit ?? "07:00").split(":");
            stunde.setze(Number(t[0]));
            minute.setze(Number(t[1]));
            tage = wecker?.tage ?? [1, 2, 3, 4, 5];
            schlummern = wecker?.schlummern ?? true;
            ton = wecker?.ton ?? "";
            name.text = wecker?.name ?? "";
            auf();
        }
        function speichern() {
            const o = { zeit: Z.zz(stunde.wert) + ":" + Z.zz(minute.wert), tage: tage, name: name.text.trim(), schlummern: schlummern, ton: ton, an: true, auslassen: 0 };
            if (w)
                o.id = w.id;
            Wecker.weckerSetze(o);
            zu();
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Rad {
                id: stunde
                bis: 24
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: ":"
                groesse: 36
            }
            Rad {
                id: minute
                bis: 60
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Repeater {
                model: [1, 2, 3, 4, 5, 6, 0]
                Rectangle {
                    id: tg
                    required property int modelData
                    readonly property bool an: blatt.tage.indexOf(modelData) >= 0
                    width: 40
                    height: 40
                    radius: 20
                    color: an ? Optik.akzent : Optik.erhoben
                    Schrift {
                        anchors.centerIn: parent
                        text: Sprache.gebiet.dayName(tg.modelData, Locale.ShortFormat).slice(0, 2)
                        color: tg.an ? Optik.aufAkzent : Optik.text
                        groesse: Optik.klein
                        font.weight: Font.DemiBold
                    }
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: blatt.tage = tg.an ? blatt.tage.filter(x => x !== tg.modelData) : blatt.tage.concat([tg.modelData])
                    }
                }
            }
        }
        // Schnellwahl für die Tage
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Repeater {
                model: [[[1, 2, 3, 4, 5], "Werktags", "Weekdays"], [[0, 6], "Wochenende", "Weekend"], [[0, 1, 2, 3, 4, 5, 6], "Täglich", "Daily"], [[], "Einmal", "Once"]]
                Knopf {
                    required property var modelData
                    readonly property bool gleich: blatt.tage.slice().sort().join() === modelData[0].slice().sort().join()
                    height: 28
                    aktiv: gleich
                    text: Sprache.t(modelData[1], modelData[2])
                    onGedrueckt: blatt.tage = modelData[0].slice()
                }
            }
        }
        Feld {
            id: name
            width: parent.width
            hinweis: Sprache.t("Name, z. B. Aufstehen", "Label, e.g. Wake up")
        }
        // Ton für diesen Wecker; ein Klick spielt ihn kurz vor.
        Column {
            width: parent.width
            spacing: 6
            Schrift {
                stufe: "abschnitt"
                text: Sprache.t("Ton", "Sound")
            }
            Row {
                spacing: 6
                Repeater {
                    model: [["", "Standard", "Default"], ["sanft", "Sanft", "Gentle"], ["glocke", "Glocke", "Bell"], ["puls", "Piepen", "Beeps"]]
                    Knopf {
                        required property var modelData
                        height: 28
                        aktiv: blatt.ton === modelData[0]
                        text: Sprache.t(modelData[1], modelData[2])
                        onGedrueckt: {
                            blatt.ton = modelData[0];
                            if (modelData[0] !== "")
                                Quickshell.execDetached(["pw-play", "--volume", (Math.max(10, Math.min(100, Einstellungen.wert("uhr.lautstaerke", 70))) / 200).toFixed(2), Quickshell.shellPath("klang/wecker/" + modelData[0] + ".wav")]);
                        }
                    }
                }
            }
        }
        Row {
            spacing: 10
            Schalter {
                anchors.verticalCenter: parent.verticalCenter
                an: blatt.schlummern
                onUmgeschaltet: n => blatt.schlummern = n
            }
            Schrift {
                height: 34
                verticalAlignment: Text.AlignVCenter
                text: Sprache.t("Schlummern erlauben (" + Einstellungen.wert("uhr.schlummerMinuten", 9) + " Min.)", "Allow snooze (" + Einstellungen.wert("uhr.schlummerMinuten", 9) + " min)")
            }
        }
        knoepfe: [
            Knopf {
                visible: blatt.w !== null
                symbol: "delete"
                text: Sprache.t("Löschen", "Delete")
                onGedrueckt: {
                    Wecker.weckerWeg(blatt.w.id);
                    blatt.zu();
                }
            },
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: blatt.zu()
            },
            Knopf {
                aktiv: true
                text: Sprache.t("Sichern", "Save")
                onGedrueckt: blatt.speichern()
            }
        ]
    }
}
