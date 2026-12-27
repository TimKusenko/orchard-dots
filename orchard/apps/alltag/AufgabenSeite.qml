import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Aufgaben: die Erinnerungen der Kalender-App, nach Fälligkeit geordnet. Oben schnell anlegen (Enter),
// Klick auf eine Aufgabe öffnet sie zum Bearbeiten. Filter nach Ansicht und Projekt.
Seite {
    id: wurzel

    property var alle: []
    property string ansicht: "offen" // heute | offen | markiert | erledigt
    readonly property string heute: Alltag.iso(new Date())
    readonly property var listen: Alltag.projekte.filter(p => !p.nurLesen)
    readonly property string ziel: Alltag.projekt !== "" && listen.some(p => p.id === Alltag.projekt) ? Alltag.projekt : (listen[0]?.id ?? "")
    readonly property var gezeigt: {
        let l = alle.filter(x => Alltag.projekt === "" || x.liste === Alltag.projekt);
        if (ansicht === "heute")
            l = l.filter(x => !x.erledigt && (x.faellig !== "" && x.faellig.slice(0, 10) <= heute || x.markiert));
        else if (ansicht === "markiert")
            l = l.filter(x => !x.erledigt && x.markiert);
        else if (ansicht === "erledigt")
            l = l.filter(x => x.erledigt).slice(0, 200);
        else
            l = l.filter(x => !x.erledigt);
        return l;
    }
    // Gruppen: Überfällig, Heute, Morgen, Später, Ohne Datum (nur bei offenen)
    function gruppe(x) {
        if (x.erledigt)
            return Sprache.t("Erledigt", "Completed");
        if (!x.faellig)
            return Sprache.t("Ohne Datum", "No date");
        const d = x.faellig.slice(0, 10);
        if (d < heute)
            return Sprache.t("Überfällig", "Overdue");
        if (d === heute)
            return Sprache.t("Heute", "Today");
        if (d === Alltag.iso(new Date(Date.now() + 86400000)))
            return Sprache.t("Morgen", "Tomorrow");
        return Sprache.t("Später", "Later");
    }
    function lade() {
        Alltag.ladeProjekte();
        Alltag.hole("kalender", "aufgaben", { erledigte: true }, o => wurzel.alle = o.aufgaben ?? []);
    }
    function neu() {
        const titel = schnell.text.trim();
        if (titel === "" || ziel === "")
            return;
        schnell.text = "";
        Alltag.tue("kalender", "aufgabe", { liste: ziel, titel: titel, faellig: ansicht === "heute" ? heute : "", markiert: ansicht === "markiert" });
    }
    function abhaken(x) {
        Alltag.tue("kalender", "erledigt", { liste: x.liste, uid: x.uid, an: !x.erledigt });
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: lade()
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    aktionen: [
        Segmente {
            anchors.verticalCenter: parent.verticalCenter
            wert: wurzel.ansicht
            knapp: wurzel.width < 760
            werte: [["heute", "Heute", "Today", "today"], ["offen", "Offen", "Open", "radio_button_unchecked"], ["markiert", "Markiert", "Flagged", "flag"], ["erledigt", "Erledigt", "Done", "task_alt"]]
            onGewaehlt: id => wurzel.ansicht = id
        }
    ]

    // Projektfilter als Pillen
    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [{ id: "", name: Sprache.t("Alle Projekte", "All projects"), farbe: Optik.akzent }].concat(Alltag.projekte)
            Rectangle {
                required property var modelData
                readonly property bool an: Alltag.projekt === modelData.id
                height: 30
                width: pillenText.implicitWidth + 34
                radius: 15
                color: an ? Qt.alpha(modelData.farbe, 0.22) : Optik.erhoben
                border.width: an ? 1 : 0
                border.color: modelData.farbe
                Rectangle {
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: modelData.farbe
                }
                Schrift {
                    id: pillenText
                    x: 25
                    anchors.verticalCenter: parent.verticalCenter
                    text: modelData.name
                    groesse: Optik.klein + 1
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Alltag.projekt = modelData.id
                }
            }
        }
    }

    // Schnell anlegen
    RowLayout {
        Layout.fillWidth: true
        visible: wurzel.ansicht !== "erledigt"
        spacing: 8
        Feld {
            id: schnell
            Layout.fillWidth: true
            hinweis: wurzel.ziel === "" ? Sprache.t("Lege zuerst ein Projekt an", "Create a project first") : Sprache.t("Neue Aufgabe in „%1“ – Enter legt an", "New task in “%1” – Enter adds").arg(Alltag.projektVon(wurzel.ziel)?.name ?? "")
            enabled: wurzel.ziel !== ""
            onAngenommen: wurzel.neu()
        }
        Knopf {
            symbol: "add"
            aktiv: true
            enabled: schnell.text.trim() !== ""
            Accessible.name: Sprache.t("Aufgabe anlegen", "Add task")
            onGedrueckt: wurzel.neu()
        }
    }

    Leer {
        visible: wurzel.gezeigt.length === 0
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 30
        symbol: wurzel.ansicht === "erledigt" ? "history" : "task_alt"
        titel: wurzel.ansicht === "erledigt" ? Sprache.t("Noch nichts erledigt", "Nothing completed yet") : Sprache.t("Alles erledigt", "All done")
        text: wurzel.ansicht === "erledigt" ? "" : Sprache.t("Neue Aufgaben tippst du oben ein. Sie stehen auch in den Erinnerungen der Kalender-App.", "Type new tasks above. They also appear in the reminders of the Calendar app.")
    }

    Repeater {
        model: wurzel.gezeigt
        ColumnLayout {
            id: zeile
            required property var modelData
            required property int index
            readonly property string kopf: wurzel.gruppe(modelData)
            readonly property bool neueGruppe: index === 0 || wurzel.gruppe(wurzel.gezeigt[index - 1]) !== kopf
            Layout.fillWidth: true
            spacing: 4
            Schrift {
                visible: zeile.neueGruppe
                Layout.topMargin: zeile.index === 0 ? 0 : 10
                text: zeile.kopf
                font.weight: Font.DemiBold
                color: zeile.kopf === Sprache.t("Überfällig", "Overdue") ? Optik.warnung : Optik.leise
                groesse: Optik.klein + 1
            }
            Karte {
                Layout.fillWidth: true
                implicitHeight: eintrag.implicitHeight + 16
                Eintrag {
                    id: eintrag
                    x: 14
                    y: 8
                    width: parent.width - 28
                    kreis: true
                    erledigt: zeile.modelData.erledigt
                    farbe: zeile.modelData.farbe
                    titel: zeile.modelData.titel
                    text: [zeile.modelData.faellig ? Alltag.tagName(zeile.modelData.faellig.slice(0, 10)) + (zeile.modelData.faellig.length > 10 ? " " + Alltag.uhrzeit(zeile.modelData.faellig) : "") : "", Alltag.projekt === "" ? (Alltag.projektVon(zeile.modelData.liste)?.name ?? "") : "", zeile.modelData.notiz.split("\n")[0]].filter(t => t !== "").join("  ·  ")
                    rechts: zeile.modelData.markiert ? "⚑" : ""
                    onAbgehakt: wurzel.abhaken(zeile.modelData)
                    onGewaehlt: blatt.zeige(zeile.modelData)
                }
            }
        }
    }

    // Bearbeiten
    blaetter: Blatt {
        id: blatt
        property var a: null
        property string liste: ""
        property string faellig: ""
        property bool markiert: false
        titel: Sprache.t("Aufgabe", "Task")
        function zeige(x) {
            a = x;
            titelFeld.text = x.titel;
            notizFeld.text = x.notiz;
            liste = x.liste;
            faellig = x.faellig ? x.faellig.slice(0, 10) : "";
            datumFeld.text = faellig ? Alltag.datumKurz(faellig) : "";
            markiert = x.markiert;
            auf();
        }
        function sichern() {
            const f = Alltag.leseDatum(datumFeld.text);
            if (f === null) {
                datumFeld.falsch = true;
                return;
            }
            Alltag.tue("kalender", "aufgabe", { uid: a.uid, liste: liste, vonListe: a.liste, titel: titelFeld.text, notiz: notizFeld.text, faellig: f, markiert: markiert });
            zu();
        }
        Feld {
            id: titelFeld
            width: parent.width
            titel: Sprache.t("Titel", "Title")
            onAngenommen: blatt.sichern()
        }
        Feld {
            id: datumFeld
            width: parent.width
            titel: Sprache.t("Fällig am", "Due on")
            hinweis: Sprache.t("z. B. 24.12. – leer = ohne Datum", "e.g. 24.12. – empty = no date")
            onAngenommen: blatt.sichern()
            eingabe.onTextChanged: falsch = false
        }
        Row {
            spacing: 6
            Repeater {
                model: [[Sprache.t("Heute", "Today"), 0], [Sprache.t("Morgen", "Tomorrow"), 1], [Sprache.t("In einer Woche", "In a week"), 7], [Sprache.t("Ohne", "None"), -1]]
                Knopf {
                    required property var modelData
                    text: modelData[0]
                    onGedrueckt: datumFeld.text = modelData[1] < 0 ? "" : Alltag.datumKurz(Alltag.iso(new Date(Date.now() + modelData[1] * 86400000)))
                }
            }
        }
        Schrift {
            text: Sprache.t("Projekt", "Project")
            leise: true
            groesse: Optik.klein
        }
        Flow {
            width: parent.width
            spacing: 6
            Repeater {
                model: wurzel.listen
                Knopf {
                    required property var modelData
                    text: modelData.name
                    aktiv: blatt.liste === modelData.id
                    onGedrueckt: blatt.liste = modelData.id
                }
            }
        }
        Row {
            spacing: 10
            Schalter {
                an: blatt.markiert
                name: Sprache.t("Markiert", "Flagged")
                onUmgeschaltet: neu => blatt.markiert = neu
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Markiert (steht unter „Heute“)", "Flagged (shows under “Today”)")
            }
        }
        Feld {
            id: notizFeld
            width: parent.width
            mehrzeilig: true
            titel: Sprache.t("Notiz", "Note")
        }
        knoepfe: [
            Knopf {
                symbol: "delete"
                flach: true
                Accessible.name: Sprache.t("Löschen", "Delete")
                onGedrueckt: {
                    Alltag.tue("kalender", "aufgabe_loesche", { liste: blatt.a.liste, uid: blatt.a.uid });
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
