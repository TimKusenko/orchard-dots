import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Seitenleiste: kleiner Monat zum Springen, Kalender (Punkt = sichtbar), Erinnerungen mit Listen.
Item {
    id: wurzel

    required property var kal
    property date monat: new Date(kal.datum.getFullYear(), kal.datum.getMonth(), 1)
    readonly property date start: Z.wochenStart(monat, kal.wochenBeginn)
    readonly property real zelle: (width - 24) / 7
    Connections {
        target: wurzel.kal
        function onDatumChanged() {
            wurzel.monat = new Date(wurzel.kal.datum.getFullYear(), wurzel.kal.datum.getMonth(), 1);
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.topMargin: 6
        contentHeight: spalte.implicitHeight + 70
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            x: 12
            width: wurzel.width - 24
            spacing: 2
            // ── Kleiner Monat ──
            Item {
                width: parent.width
                height: 30
                Schrift {
                    x: 4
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
                        height: 18
                        horizontalAlignment: Text.AlignHCenter
                        text: Sprache.gebiet.dayName((index + wurzel.kal.wochenBeginn) % 7, Locale.NarrowFormat)
                        leise: true
                        groesse: Optik.klein - 2
                    }
                }
                Repeater {
                    model: 42
                    Item {
                        id: t
                        required property int index
                        readonly property date d: Z.plusTage(wurzel.start, index)
                        readonly property bool heute: Z.gleicherTag(d, new Date())
                        readonly property bool gewaehlt: Z.gleicherTag(d, wurzel.kal.datum)
                        readonly property bool imBereich: d >= wurzel.kal.von && d < wurzel.kal.bis && wurzel.kal.ansicht === "woche"
                        width: wurzel.zelle
                        height: 24
                        Rectangle {
                            anchors.fill: parent
                            anchors.topMargin: 1
                            anchors.bottomMargin: 1
                            color: t.imBereich ? Optik.beruehrt : "transparent"
                            radius: t.imBereich ? 0 : 0
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 22
                            height: 22
                            radius: 11
                            color: t.heute ? Optik.akzent : t.gewaehlt ? Optik.beruehrt : tm.containsMouse ? Optik.beruehrt : "transparent"
                        }
                        Schrift {
                            anchors.centerIn: parent
                            text: t.d.getDate()
                            groesse: Optik.klein
                            color: t.heute ? Optik.aufAkzent : Optik.text
                            opacity: t.d.getMonth() === wurzel.monat.getMonth() ? 1 : 0.35
                            font.weight: t.heute || t.gewaehlt ? Font.Bold : Font.Normal
                        }
                        MouseArea {
                            id: tm
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                wurzel.kal.datum = t.d;
                                if (wurzel.kal.ansicht === "jahr" || wurzel.kal.ansicht === "aufgaben")
                                    wurzel.kal.ansicht = "tag";
                            }
                        }
                    }
                }
            }
            Item {
                width: 1
                height: 10
            }
            // ── Kalender, nach Konten ──
            Repeater {
                model: wurzel.kal.gruppen
                Column {
                    id: gruppe
                    required property var modelData
                    width: spalte.width
                    spacing: 1
                    Schrift {
                        x: 6
                        height: 26
                        text: gruppe.modelData.name
                        leise: true
                        groesse: Optik.klein
                        font.weight: Font.DemiBold
                    }
                    // Abgleich ging zuletzt schief (z. B. Anmeldung abgelaufen): sagen, was zu tun ist.
                    Schrift {
                        x: 6
                        visible: (gruppe.modelData.fehler ?? "") !== ""
                        width: parent.width - 12
                        bottomPadding: 4
                        text: gruppe.modelData.fehler ?? ""
                        wrapMode: Text.Wrap
                        groesse: Optik.klein
                        color: Optik.warnung
                    }
                    Repeater {
                        model: gruppe.modelData.kalender
                        Rectangle {
                            id: k
                            required property var modelData
                            width: spalte.width
                            height: 30
                            radius: 8
                            color: km.containsMouse ? Optik.beruehrt : "transparent"
                            Rectangle {
                                x: 8
                                width: 16
                                height: 16
                                radius: 5
                                anchors.verticalCenter: parent.verticalCenter
                                color: k.modelData.sichtbar !== false ? k.modelData.farbe : "transparent"
                                border.width: 2
                                border.color: k.modelData.farbe
                                Symbol {
                                    anchors.centerIn: parent
                                    visible: k.modelData.sichtbar !== false
                                    name: "check"
                                    groesse: 12
                                    color: "#ffffff"
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -6
                                    onClicked: wurzel.kal.schalteSichtbar(k.modelData)
                                }
                            }
                            Schrift {
                                x: 32
                                width: parent.width - 66
                                anchors.verticalCenter: parent.verticalCenter
                                text: k.modelData.name
                            }
                            Symbol {
                                visible: k.modelData.nurLesen
                                anchors.right: parent.right
                                anchors.rightMargin: 30
                                anchors.verticalCenter: parent.verticalCenter
                                name: "rss_feed"
                                groesse: 14
                                color: Optik.leise
                            }
                            MouseArea {
                                id: km
                                x: 28
                                width: parent.width - 28
                                height: parent.height
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: e => e.button === Qt.RightButton ? wurzel.kal.bearbeiteKalender(k.modelData) : (wurzel.kal.ansicht === "aufgaben" ? wurzel.kal.ansicht = "woche" : null)
                                onDoubleClicked: wurzel.kal.bearbeiteKalender(k.modelData)
                            }
                            Knopf {
                                visible: km.containsMouse || beruehrt
                                anchors.right: parent.right
                                anchors.verticalCenter: parent.verticalCenter
                                height: 26
                                flach: true
                                symbol: "more_horiz"
                                symbolGroesse: 16
                                Accessible.name: Sprache.t("Kalender bearbeiten", "Edit calendar")
                                onGedrueckt: wurzel.kal.bearbeiteKalender(k.modelData)
                            }
                        }
                    }
                }
            }
            Item {
                width: 1
                height: 10
            }
            // ── Erinnerungen ──
            Schrift {
                x: 6
                height: 26
                text: Sprache.t("Erinnerungen", "Reminders")
                leise: true
                groesse: Optik.klein
                font.weight: Font.DemiBold
            }
            Grid {
                columns: 2
                spacing: 6
                Repeater {
                    model: [["heute", "Heute", "Today", "today"], ["geplant", "Geplant", "Scheduled", "event"], ["alle", "Alle", "All", "inbox"], ["markiert", "Markiert", "Flagged", "flag"]]
                    Rectangle {
                        id: kachel
                        required property var modelData
                        readonly property bool an: wurzel.kal.ansicht === "aufgaben" && wurzel.kal.liste === modelData[0]
                        readonly property int n: {
                            const h = Z.tagText(new Date()), l = wurzel.kal.aufgaben.filter(a => !a.erledigt);
                            return modelData[0] === "heute" ? l.filter(a => a.faellig !== "" && a.faellig.slice(0, 10) <= h).length : modelData[0] === "geplant" ? l.filter(a => a.faellig !== "").length : modelData[0] === "markiert" ? l.filter(a => a.markiert).length : l.length;
                        }
                        width: (spalte.width - 6) / 2
                        height: 54
                        radius: 12
                        color: an ? Optik.akzent : km2.containsMouse ? Optik.beruehrt : Optik.erhoben
                        Symbol {
                            x: 10
                            y: 8
                            name: kachel.modelData[3]
                            voll: true
                            groesse: 18
                            color: kachel.an ? Optik.aufAkzent : Optik.akzent
                        }
                        Schrift {
                            anchors.right: parent.right
                            anchors.rightMargin: 10
                            y: 6
                            text: kachel.n
                            groesse: Optik.gross + 3
                            font.weight: Font.Bold
                            color: kachel.an ? Optik.aufAkzent : Optik.text
                        }
                        Schrift {
                            x: 10
                            y: 30
                            width: parent.width - 20
                            text: Sprache.t(kachel.modelData[1], kachel.modelData[2])
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                            color: kachel.an ? Optik.aufAkzent : Optik.leise
                        }
                        MouseArea {
                            id: km2
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: wurzel.kal.zeigeAufgaben(kachel.modelData[0])
                        }
                    }
                }
            }
            Item {
                width: 1
                height: 6
            }
            Repeater {
                model: wurzel.kal.kalender.filter(k => k.aufgaben)
                Rectangle {
                    id: l
                    required property var modelData
                    readonly property bool an: wurzel.kal.ansicht === "aufgaben" && wurzel.kal.liste === modelData.id
                    width: spalte.width
                    height: 30
                    radius: 8
                    color: an ? Optik.beruehrt : lm.containsMouse ? Optik.beruehrt : "transparent"
                    Rectangle {
                        x: 8
                        width: 20
                        height: 20
                        radius: 10
                        anchors.verticalCenter: parent.verticalCenter
                        color: l.modelData.farbe
                        Symbol {
                            anchors.centerIn: parent
                            name: "list"
                            groesse: 13
                            color: "#ffffff"
                        }
                    }
                    Schrift {
                        x: 36
                        width: parent.width - 70
                        anchors.verticalCenter: parent.verticalCenter
                        text: l.modelData.name
                        font.weight: l.an ? Font.DemiBold : Font.Normal
                    }
                    Schrift {
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        text: wurzel.kal.aufgaben.filter(a => a.liste === l.modelData.id && !a.erledigt).length
                        leise: true
                    }
                    MouseArea {
                        id: lm
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: e => e.button === Qt.RightButton ? wurzel.kal.bearbeiteKalender(l.modelData) : wurzel.kal.zeigeAufgaben(l.modelData.id)
                        onDoubleClicked: wurzel.kal.bearbeiteKalender(l.modelData)
                    }
                }
            }
        }
    }
    Row {
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 6
        x: 8
        spacing: 2
        Knopf {
            flach: true
            symbol: "add"
            text: Sprache.t("Kalender", "Calendar")
            onGedrueckt: wurzel.kal.neuerKalender(false)
        }
        Knopf {
            flach: true
            symbol: "playlist_add"
            Accessible.name: Sprache.t("Neue Liste", "New list")
            onGedrueckt: wurzel.kal.neuerKalender(true)
        }
        Knopf {
            flach: true
            symbol: "cloud_sync"
            text: Sprache.t("Konto", "Account")
            Accessible.name: Sprache.t("Konto hinzufügen", "Add account")
            onGedrueckt: wurzel.kal.kontoBlatt()
        }
    }
}
