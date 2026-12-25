import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "zeit.js" as Z

// Erinnerungen: Liste mit runden Häkchen, fällig/überfällig, Priorität (!), markiert (Fähnchen).
// Oben eine Zeile zum schnellen Anlegen; „i“ öffnet die Einzelheiten.
Item {
    id: wurzel

    required property var kal
    property string liste: "heute" // heute | geplant | alle | markiert | <liste-id>
    property bool erledigteZeigen: false
    readonly property string heute: Z.tagText(new Date())
    readonly property var eigeneListe: kal.kalender.find(k => k.id === liste) ?? null
    readonly property var gefiltert: {
        let l = kal.aufgaben;
        if (liste === "heute")
            l = l.filter(a => a.faellig !== "" && a.faellig.slice(0, 10) <= heute);
        else if (liste === "geplant")
            l = l.filter(a => a.faellig !== "").sort((a, b) => a.faellig.localeCompare(b.faellig));
        else if (liste === "markiert")
            l = l.filter(a => a.markiert);
        else if (liste !== "alle")
            l = l.filter(a => a.liste === liste);
        return erledigteZeigen ? l : l.filter(a => !a.erledigt);
    }
    readonly property int erledigte: kal.aufgaben.filter(a => a.erledigt && (eigeneListe === null || a.liste === liste)).length
    readonly property string zielListe: eigeneListe?.id ?? kal.standardListe

    function faelligText(a) {
        if (a.faellig === "")
            return "";
        const d = Z.lies(a.faellig), h = Z.tag(new Date());
        const tage = Math.round((Z.tag(d) - h) / 86400000);
        const tag = tage === 0 ? Sprache.t("Heute", "Today") : tage === 1 ? Sprache.t("Morgen", "Tomorrow") : tage === -1 ? Sprache.t("Gestern", "Yesterday") : d.toLocaleDateString(Sprache.gebiet, Math.abs(tage) < 7 ? "dddd" : "d. MMM yyyy");
        return a.faellig.length > 10 ? tag + ", " + Z.zz(d.getHours()) + ":" + Z.zz(d.getMinutes()) : tag;
    }

    Item {
        id: kopf
        width: parent.width
        height: 64
        Schrift {
            x: Rahmen.rand
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.eigeneListe ? wurzel.eigeneListe.name : ({ heute: Sprache.t("Heute", "Today"), geplant: Sprache.t("Geplant", "Scheduled"), alle: Sprache.t("Alle", "All"), markiert: Sprache.t("Markiert", "Flagged") })[wurzel.liste]
            groesse: 28
            font.weight: Font.Bold
            color: wurzel.eigeneListe ? wurzel.eigeneListe.farbe : Optik.akzent
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: Rahmen.rand
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.gefiltert.filter(a => !a.erledigt).length
                groesse: 28
                font.weight: Font.Bold
                leise: true
            }
        }
    }
    Item {
        id: unterKopf
        anchors.top: kopf.bottom
        width: parent.width
        height: 28
        Schrift {
            x: Rahmen.rand
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t(wurzel.erledigte + " erledigt", wurzel.erledigte + " completed")
            leise: true
            groesse: Optik.klein
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: Rahmen.rand - 8
            anchors.verticalCenter: parent.verticalCenter
            height: 26
            flach: true
            text: wurzel.erledigteZeigen ? Sprache.t("Erledigte ausblenden", "Hide completed") : Sprache.t("Erledigte zeigen", "Show completed")
            onGedrueckt: wurzel.erledigteZeigen = !wurzel.erledigteZeigen
        }
    }
    // Schnell anlegen
    Item {
        id: neuZeile
        anchors.top: unterKopf.bottom
        anchors.topMargin: 4
        x: Rahmen.rand - 8
        width: parent.width - 2 * x
        height: 42
        visible: !(wurzel.kal.kalender.find(k => k.id === wurzel.zielListe)?.nurLesen ?? false)
        Rectangle {
            anchors.fill: parent
            radius: 12
            color: Optik.erhoben
        }
        Symbol {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            name: "add_circle"
            groesse: 22
            color: Optik.akzent
        }
        TextInput {
            id: schnell
            x: 44
            width: parent.width - 56
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            color: Optik.text
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 1
            selectByMouse: true
            Schrift {
                anchors.fill: parent
                visible: schnell.text === ""
                text: Sprache.t("Neue Erinnerung – Enter zum Hinzufügen", "New reminder – press Enter to add")
                leise: true
                groesse: Optik.gross + 1
            }
            Keys.onReturnPressed: {
                if (text.trim() === "")
                    return;
                const a = { liste: wurzel.zielListe, titel: text.trim() };
                if (wurzel.liste === "heute")
                    a.faellig = wurzel.heute;
                if (wurzel.liste === "markiert")
                    a.markiert = true;
                wurzel.kal.speichereAufgabe(a);
                text = "";
            }
        }
    }
    ListView {
        id: ansicht
        anchors {
            top: neuZeile.bottom
            topMargin: 8
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        spacing: 0
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.gefiltert
        delegate: Item {
            id: z
            required property var modelData
            required property int index
            readonly property bool ueber: modelData.faellig !== "" && !modelData.erledigt && modelData.faellig.slice(0, 10) < wurzel.heute
            width: ansicht.width
            height: Math.max(52, spalte.implicitHeight + 18)
            Rectangle {
                x: Rahmen.rand - 8
                width: parent.width - 2 * x
                height: parent.height
                radius: 12
                color: zm.containsMouse ? Optik.beruehrt : "transparent"
            }
            MouseArea {
                id: zm
                anchors.fill: parent
                hoverEnabled: true
                onDoubleClicked: wurzel.kal.oeffneAufgabe(z.modelData)
            }
            // Häkchen
            Rectangle {
                x: Rahmen.rand
                y: 14
                width: 22
                height: 22
                radius: 11
                color: z.modelData.erledigt ? z.modelData.farbe : "transparent"
                border.width: 2
                border.color: z.modelData.erledigt ? z.modelData.farbe : Optik.leise
                Symbol {
                    anchors.centerIn: parent
                    visible: z.modelData.erledigt
                    name: "check"
                    groesse: 15
                    color: "#ffffff"
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Klang.spiele(z.modelData.erledigt ? "aus" : "an");
                        wurzel.kal.erledige(z.modelData, !z.modelData.erledigt);
                    }
                }
            }
            Column {
                id: spalte
                x: Rahmen.rand + 36
                y: 12
                width: parent.width - x - Rahmen.rand - 70
                spacing: 2
                Row {
                    spacing: 4
                    Schrift {
                        visible: z.modelData.prioritaet > 0
                        text: z.modelData.prioritaet === 1 ? "!!!" : z.modelData.prioritaet === 5 ? "!!" : "!"
                        color: Optik.akzent
                        font.weight: Font.Bold
                        groesse: Optik.gross + 1
                    }
                    Schrift {
                        width: spalte.width - 40
                        text: z.modelData.titel
                        groesse: Optik.gross + 1
                        opacity: z.modelData.erledigt ? 0.55 : 1
                    }
                }
                Schrift {
                    visible: text !== ""
                    width: spalte.width
                    text: z.modelData.notiz.split("\n")[0]
                    leise: true
                    groesse: Optik.klein
                }
                Row {
                    visible: z.modelData.faellig !== "" || wurzel.eigeneListe === null
                    spacing: 8
                    Schrift {
                        visible: z.modelData.faellig !== ""
                        text: wurzel.faelligText(z.modelData)
                        groesse: Optik.klein
                        color: z.ueber ? Optik.warnung : Optik.leise
                    }
                    Schrift {
                        visible: wurzel.eigeneListe === null
                        text: wurzel.kal.kalender.find(k => k.id === z.modelData.liste)?.name ?? ""
                        groesse: Optik.klein
                        color: z.modelData.farbe
                    }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: Rahmen.rand - 4
                y: 10
                spacing: 2
                Symbol {
                    visible: z.modelData.markiert
                    anchors.verticalCenter: parent.verticalCenter
                    name: "flag"
                    voll: true
                    groesse: 18
                    color: "#f59e0b"
                }
                Knopf {
                    visible: zm.containsMouse || iKnopf.beruehrt
                    id: iKnopf
                    flach: true
                    height: 30
                    symbol: "info"
                    Accessible.name: Sprache.t("Einzelheiten", "Details")
                    onGedrueckt: wurzel.kal.oeffneAufgabe(z.modelData)
                }
            }
            Rectangle {
                x: Rahmen.rand + 36
                anchors.bottom: parent.bottom
                width: parent.width - x - Rahmen.rand
                height: 1
                color: Optik.linie
                opacity: 0.6
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: wurzel.gefiltert.length === 0
            symbol: "task_alt"
            titel: wurzel.liste === "heute" ? Sprache.t("Heute ist nichts fällig", "Nothing due today") : Sprache.t("Keine Erinnerungen", "No reminders")
            text: Sprache.t("Oben tippen und Enter drücken, um eine Erinnerung anzulegen.", "Type above and press Enter to add a reminder.")
        }
    }
}
