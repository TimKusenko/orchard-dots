import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Projekte: jede Erinnerungsliste des Kalenders ist ein Projekt – mit Fortschritt, nächster Aufgabe und Ziel-Datum.
Seite {
    id: wurzel

    property bool archivierte: false
    property var liste: []
    readonly property string heute: Alltag.iso(new Date())

    function lade() {
        Alltag.ladeProjekte();
        Alltag.hole("alltag", "projekte", { archivierte: archivierte }, o => wurzel.liste = o.projekte ?? []);
    }
    function tageBis(ziel) {
        return Math.round((Alltag.ausIso(ziel) - Alltag.ausIso(heute)) / 86400000);
    }
    onArchivierteChanged: lade()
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
        Knopf {
            text: wurzel.archivierte ? Sprache.t("Archiv ausblenden", "Hide archive") : Sprache.t("Archiv zeigen", "Show archive")
            flach: true
            onGedrueckt: wurzel.archivierte = !wurzel.archivierte
        },
        Knopf {
            symbol: "add"
            text: Sprache.t("Neues Projekt", "New project")
            aktiv: true
            onGedrueckt: blatt.zeige(null)
        }
    ]

    Leer {
        visible: wurzel.liste.length === 0
        Layout.alignment: Qt.AlignHCenter
        Layout.topMargin: 30
        symbol: "folder_special"
        titel: Sprache.t("Noch keine Projekte", "No projects yet")
        text: Sprache.t("Ein Projekt bündelt Aufgaben – etwa „Umzug“ oder „Website“. Es erscheint auch als Liste in den Erinnerungen der Kalender-App.", "A project groups tasks – such as “Moving” or “Website”. It also appears as a list in the reminders of the Calendar app.")
        knopf: Sprache.t("Projekt anlegen", "Create project")
        onGedrueckt: blatt.zeige(null)
    }

    GridLayout {
        Layout.fillWidth: true
        columns: Math.max(1, Math.floor((wurzel.breite + 14) / 300))
        columnSpacing: 14
        rowSpacing: 14
        uniformCellWidths: true
        Repeater {
            model: wurzel.liste
            Karte {
                id: karte
                required property var modelData
                readonly property int gesamt: modelData.offen + modelData.erledigt
                Layout.fillWidth: true
                Layout.fillHeight: true
                implicitHeight: spalte.implicitHeight + 32
                opacity: modelData.archiviert ? 0.6 : 1
                beruehrt: maus.containsMouse
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Alltag.projekt = karte.modelData.id;
                        Alltag.oeffne("aufgaben");
                    }
                }
                ColumnLayout {
                    id: spalte
                    x: 16
                    y: 16
                    width: parent.width - 32
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Rectangle {
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            radius: 6
                            color: karte.modelData.farbe
                        }
                        Schrift {
                            Layout.fillWidth: true
                            text: karte.modelData.name
                            groesse: Optik.gross + 2
                            font.weight: Font.DemiBold
                        }
                        Knopf {
                            visible: !karte.modelData.nurLesen
                            flach: true
                            symbol: "more_horiz"
                            Accessible.name: Sprache.t("Bearbeiten", "Edit")
                            onGedrueckt: blatt.zeige(karte.modelData)
                        }
                    }
                    // Fortschritt
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 6
                        radius: 3
                        color: Optik.linie
                        Rectangle {
                            width: karte.gesamt > 0 ? parent.width * karte.modelData.erledigt / karte.gesamt : 0
                            height: parent.height
                            radius: 3
                            color: karte.modelData.farbe
                            Behavior on width {
                                NumberAnimation {
                                    duration: Bewegung.oeffnen
                                    easing.type: Easing.OutCubic
                                }
                            }
                        }
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: karte.gesamt === 0 ? Sprache.t("Noch keine Aufgaben", "No tasks yet") : Sprache.t("%1 von %2 erledigt", "%1 of %2 done").arg(karte.modelData.erledigt).arg(karte.gesamt) + (karte.modelData.ueberfaellig > 0 ? Sprache.t("  ·  %1 überfällig", "  ·  %1 overdue").arg(karte.modelData.ueberfaellig) : "")
                        leise: karte.modelData.ueberfaellig === 0
                        color: karte.modelData.ueberfaellig > 0 ? Optik.warnung : Optik.leise
                        groesse: Optik.klein
                    }
                    Schrift {
                        Layout.fillWidth: true
                        visible: karte.modelData.naechste !== ""
                        text: Sprache.t("Als Nächstes: %1", "Next: %1").arg(karte.modelData.naechste)
                    }
                    Schrift {
                        Layout.fillWidth: true
                        visible: karte.modelData.ziel !== ""
                        readonly property int tage: karte.modelData.ziel !== "" ? wurzel.tageBis(karte.modelData.ziel) : 0
                        text: Sprache.t("Ziel %1", "Goal %1").arg(Alltag.datumKurz(karte.modelData.ziel)) + "  ·  " + (tage > 1 ? Sprache.t("noch %1 Tage", "%1 days left").arg(tage) : tage === 1 ? Sprache.t("morgen", "tomorrow") : tage === 0 ? Sprache.t("heute", "today") : Sprache.t("seit %1 Tagen vorbei", "%1 days past").arg(-tage))
                        color: tage < 0 ? Optik.warnung : Optik.leise
                        groesse: Optik.klein
                    }
                    Schrift {
                        Layout.fillWidth: true
                        visible: karte.modelData.konto !== ""
                        text: Sprache.t("Aus %1", "From %1").arg(karte.modelData.konto)
                        leise: true
                        groesse: Optik.klein
                    }
                }
            }
        }
    }

    blaetter: Blatt {
        id: blatt
        property var p: null
        property string farbe: "#3b82f6"
        property bool archiviert: false
        titel: p ? Sprache.t("Projekt bearbeiten", "Edit project") : Sprache.t("Neues Projekt", "New project")
        function zeige(x) {
            p = x;
            nameFeld.text = x ? x.name : "";
            zielFeld.text = x && x.ziel ? Alltag.datumKurz(x.ziel) : "";
            notizFeld.text = x ? x.notiz : "";
            farbe = x ? x.farbe : "#3b82f6";
            archiviert = x ? x.archiviert : false;
            loeschFrage.visible = false;
            auf();
            nameFeld.fokus();
        }
        function sichern() {
            const z = Alltag.leseDatum(zielFeld.text);
            if (z === null) {
                zielFeld.falsch = true;
                return;
            }
            if (nameFeld.text.trim() === "") {
                nameFeld.falsch = true;
                return;
            }
            const a = { name: nameFeld.text.trim(), farbe: farbe, ziel: z, notiz: notizFeld.text, archiviert: archiviert };
            if (p)
                Alltag.tue("alltag", "projekt_aendere", Object.assign({ id: p.id }, a));
            else
                Alltag.tue("alltag", "projekt_neu", a);
            zu();
        }
        Feld {
            id: nameFeld
            width: parent.width
            titel: Sprache.t("Name", "Name")
            onAngenommen: blatt.sichern()
            eingabe.onTextChanged: falsch = false
        }
        Farbwahl {
            wert: blatt.farbe
            onGewaehlt: f => blatt.farbe = f
        }
        Feld {
            id: zielFeld
            width: parent.width
            titel: Sprache.t("Ziel-Datum (frei lassen, wenn keins)", "Goal date (leave empty if none)")
            hinweis: Sprache.t("z. B. 31.3.2027", "e.g. 31.3.2027")
            onAngenommen: blatt.sichern()
            eingabe.onTextChanged: falsch = false
        }
        Feld {
            id: notizFeld
            width: parent.width
            mehrzeilig: true
            titel: Sprache.t("Notiz", "Note")
        }
        Row {
            visible: blatt.p !== null
            spacing: 10
            Schalter {
                an: blatt.archiviert
                name: Sprache.t("Archiviert", "Archived")
                onUmgeschaltet: neu => blatt.archiviert = neu
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Archiviert (abgeschlossen, ausgeblendet)", "Archived (finished, hidden)")
            }
        }
        Rectangle {
            id: loeschFrage
            visible: false
            width: parent.width
            height: frageText.implicitHeight + 24
            radius: 10
            color: Qt.alpha(Optik.warnung, 0.12)
            Schrift {
                id: frageText
                x: 12
                y: 12
                width: parent.width - 24
                wrapMode: Text.Wrap
                text: Sprache.t("„%1“ samt aller Aufgaben löschen? Das lässt sich nicht rückgängig machen. Noch einmal „Löschen“ drücken.", "Delete “%1” with all its tasks? This cannot be undone. Press “Delete” again.").arg(blatt.p?.name ?? "")
            }
        }
        knoepfe: [
            Knopf {
                visible: blatt.p !== null && (blatt.p?.konto ?? "") === ""
                text: Sprache.t("Löschen", "Delete")
                farbe: loeschFrage.visible ? Optik.warnung : "transparent"
                flach: !loeschFrage.visible
                onGedrueckt: {
                    if (!loeschFrage.visible) {
                        loeschFrage.visible = true;
                        return;
                    }
                    Alltag.tue("alltag", "projekt_loesche", { id: blatt.p.id });
                    if (Alltag.projekt === blatt.p.id)
                        Alltag.projekt = "";
                    blatt.zu();
                }
            },
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: blatt.zu()
            },
            Knopf {
                text: blatt.p ? Sprache.t("Sichern", "Save") : Sprache.t("Anlegen", "Create")
                aktiv: true
                onGedrueckt: blatt.sichern()
            }
        ]
    }
}
