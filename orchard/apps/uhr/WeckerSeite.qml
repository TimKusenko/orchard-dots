import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender
import "zeit.js" as Z

// Wecker: Liste mit großen Uhrzeiten und Schaltern; ein Blatt zum Stellen.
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

    Schrift {
        id: kopf
        x: Rahmen.rand
        y: 14
        width: parent.width - 2 * Rahmen.rand
        leise: true
        text: Wecker.naechsterWecker > 0 ? Sprache.t("Nächster Wecker ", "Next alarm ") + new Date(Wecker.naechsterWecker).toLocaleString(Sprache.gebiet, "ddd HH:mm") + "  ·  " + Z.bis(Wecker.naechsterWecker - wurzel.jetzt, Sprache.deutsch) : Sprache.t("Kein Wecker an", "No alarm on")
    }
    ListView {
        id: liste
        anchors {
            top: kopf.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: Wecker.wecker
        delegate: Item {
            id: z
            required property var modelData
            readonly property var schlaeft: Wecker.schlummer.find(s => s.id === modelData.id) ?? null
            width: liste.width
            height: 92
            Rectangle {
                x: Rahmen.rand - 8
                width: parent.width - 2 * x
                height: parent.height - 2
                radius: 14
                color: zm.containsMouse ? Optik.beruehrt : "transparent"
            }
            MouseArea {
                id: zm
                anchors.fill: parent
                hoverEnabled: true
                onClicked: blatt.zeige(z.modelData)
            }
            Column {
                x: Rahmen.rand
                anchors.verticalCenter: parent.verticalCenter
                opacity: z.modelData.an ? 1 : 0.5
                Schrift {
                    text: z.modelData.zeit
                    groesse: 46
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
                Schrift {
                    text: [z.modelData.name || Sprache.t("Wecker", "Alarm"), Z.tageText(z.modelData.tage, Sprache.deutsch)].join(", ") + (z.schlaeft ? Sprache.t("  ·  schlummert bis ", "  ·  snoozing until ") + new Date(z.schlaeft.bis).toLocaleTimeString(Sprache.gebiet, "HH:mm") : "")
                    leise: true
                }
            }
            Schalter {
                anchors.right: parent.right
                anchors.rightMargin: Rahmen.rand
                anchors.verticalCenter: parent.verticalCenter
                an: z.modelData.an
                name: Sprache.t("Wecker an", "Alarm on")
                onUmgeschaltet: n => Wecker.weckerSetze(Object.assign({}, z.modelData, { an: n }))
            }
            Rectangle {
                x: Rahmen.rand
                anchors.bottom: parent.bottom
                width: parent.width - 2 * Rahmen.rand
                height: 1
                color: Optik.linie
                opacity: 0.6
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: Wecker.wecker.length === 0
            symbol: "alarm"
            titel: Sprache.t("Kein Wecker", "No alarms")
            text: Sprache.t("Wecker klingeln auch bei gesperrtem Bildschirm.", "Alarms ring even when the screen is locked.")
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
        titel: w ? Sprache.t("Wecker ändern", "Edit alarm") : Sprache.t("Wecker stellen", "Set alarm")
        breite: 420
        function zeige(wecker) {
            w = wecker;
            const t = (wecker?.zeit ?? "07:00").split(":");
            stunde.setze(Number(t[0]));
            minute.setze(Number(t[1]));
            tage = wecker?.tage ?? [1, 2, 3, 4, 5];
            schlummern = wecker?.schlummern ?? true;
            name.text = wecker?.name ?? "";
            auf();
        }
        function speichern() {
            const o = { zeit: Z.zz(stunde.wert) + ":" + Z.zz(minute.wert), tage: tage, name: name.text.trim(), schlummern: schlummern, an: true };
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
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            leise: true
            groesse: Optik.klein
            text: Z.tageText(blatt.tage, Sprache.deutsch)
        }
        Feld {
            id: name
            width: parent.width
            hinweis: Sprache.t("Name, z. B. Aufstehen", "Label, e.g. Wake up")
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
