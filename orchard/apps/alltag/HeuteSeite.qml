import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import "gesundheit.js" as G

// „Heute“: der ganze Tag auf einen Blick – Termine, fällige Erinnerungen, Wetter, Musik, Notizen, Geschäft.
// Lädt nur, solange die Seite zu sehen ist; Wetter und Musik kommen live aus den Diensten der Oberfläche.
Seite {
    id: wurzel

    property var d: null
    readonly property bool breit: breite > 700
    readonly property bool geschaeftAn: Einstellungen.wert("geschaeft.an", false) === true

    function lade() {
        Alltag.hole("alltag", "heute", {
            notizen: Einstellungen.wert("notizen.ordner", "~/Documents/Notizen"),
            geschaeft: geschaeftAn
        }, o => wurzel.d = o);
    }
    function app(name, arg) {
        Quickshell.execDetached(["orchard-app", name].concat(arg ? [arg] : []));
    }
    function gruss() {
        const h = new Date().getHours();
        return h < 5 ? Sprache.t("Gute Nacht", "Good night") : h < 11 ? Sprache.t("Guten Morgen", "Good morning") : h < 18 ? Sprache.t("Guten Tag", "Good afternoon") : Sprache.t("Guten Abend", "Good evening");
    }
    onVisibleChanged: {
        _wetter(visible);
        if (visible)
            lade();
    }
    Component.onCompleted: {
        _wetter(visible);
        lade();
    }
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }
    // Wetter nur anfordern, solange „Heute“ sichtbar ist.
    property bool _wetterAn: false
    function _wetter(an) {
        if (an === _wetterAn)
            return;
        _wetterAn = an;
        Wetter.gebraucht += an ? 1 : -1;
    }
    Component.onDestruction: _wetter(false)

    // Kopf: Gruß, Datum, Wetter in einer Zeile
    RowLayout {
        Layout.fillWidth: true
        spacing: 16
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Schrift {
                Layout.fillWidth: true
                text: wurzel.gruss()
                groesse: Optik.gross + 13
                font.weight: Font.Bold
            }
            Schrift {
                Layout.fillWidth: true
                text: new Date().toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), Sprache.deutsch ? "dddd, d. MMMM yyyy" : "dddd, d MMMM yyyy")
                leise: true
            }
        }
        Row {
            visible: Wetter.da
            spacing: 10
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: Wetter.da ? Wetter.symbol(Wetter.daten.code, Wetter.daten.tag) : "cloud"
                groesse: 34
                color: Optik.akzent
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Schrift {
                    text: Wetter.da ? Wetter.daten.grad + "°  " + Wetter.wort(Wetter.daten.code) : ""
                    groesse: Optik.gross + 3
                    font.weight: Font.DemiBold
                }
                Schrift {
                    text: Wetter.da && Wetter.daten.tage.length > 0 ? Sprache.t("%1 · bis %2°, ab %3°", "%1 · up to %2°, from %3°").arg(Wetter.ort).arg(Wetter.daten.tage[0].hoch).arg(Wetter.daten.tage[0].tief) : ""
                    leise: true
                    groesse: Optik.klein
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: wurzel.breit ? 2 : 1
        columnSpacing: 14
        rowSpacing: 14
        uniformCellWidths: true

        // Termine heute und morgen
        Kachel {
            Layout.alignment: Qt.AlignTop
            symbol: "event"
            titel: Sprache.t("Termine", "Events")
            ton: "#ef4444"
            verweis: Sprache.t("Kalender", "Calendar")
            onVerweisGewaehlt: wurzel.app("kalender", "tag:" + Alltag.iso(new Date()))
            Schrift {
                visible: wurzel.d !== null && (wurzel.d.termine ?? []).length === 0
                Layout.fillWidth: true
                text: wurzel.d && !wurzel.d.kalenderDa ? Sprache.t("Der Kalender antwortet gerade nicht.", "The calendar is not answering right now.") : Sprache.t("Heute ist nichts eingetragen.", "Nothing planned today.")
                leise: true
                wrapMode: Text.Wrap
            }
            Repeater {
                model: (wurzel.d?.termine ?? []).slice(0, 6)
                Eintrag {
                    required property var modelData
                    titel: modelData.titel
                    text: modelData.ort ?? ""
                    rechts: modelData.ganztag ? Sprache.t("ganztägig", "all day") : Alltag.uhrzeit(modelData.beginn) + "–" + Alltag.uhrzeit(modelData.ende)
                    farbe: modelData.farbe
                    onGewaehlt: wurzel.app("kalender", "tag:" + modelData.beginn.slice(0, 10))
                }
            }
            Schrift {
                visible: (wurzel.d?.morgen ?? []).length > 0
                Layout.fillWidth: true
                Layout.topMargin: 4
                text: Sprache.t("Morgen", "Tomorrow")
                leise: true
                groesse: Optik.klein
                font.weight: Font.DemiBold
            }
            Repeater {
                model: (wurzel.d?.morgen ?? []).slice(0, 3)
                Eintrag {
                    required property var modelData
                    titel: modelData.titel
                    rechts: modelData.ganztag ? Sprache.t("ganztägig", "all day") : Alltag.uhrzeit(modelData.beginn)
                    farbe: modelData.farbe
                    opacity: 0.8
                    onGewaehlt: wurzel.app("kalender", "tag:" + modelData.beginn.slice(0, 10))
                }
            }
        }

        // Fällige und markierte Erinnerungen
        Kachel {
            Layout.alignment: Qt.AlignTop
            symbol: "task_alt"
            titel: Sprache.t("Zu erledigen", "To do")
            ton: "#3b82f6"
            verweis: wurzel.d && wurzel.d.offen > 0 ? Sprache.t("Alle %1", "All %1").arg(wurzel.d.offen) : ""
            onVerweisGewaehlt: Alltag.oeffne("aufgaben")
            Schrift {
                visible: wurzel.d !== null && (wurzel.d.aufgaben ?? []).length === 0
                Layout.fillWidth: true
                text: Sprache.t("Nichts fällig – schön.", "Nothing due – nice.")
                leise: true
            }
            Repeater {
                model: wurzel.d?.aufgaben ?? []
                Eintrag {
                    required property var modelData
                    kreis: true
                    titel: modelData.titel
                    farbe: modelData.farbe
                    text: modelData.faellig ? (modelData.faellig.slice(0, 10) < wurzel.d.datum ? Sprache.t("überfällig seit %1", "overdue since %1").arg(Alltag.tagName(modelData.faellig.slice(0, 10))) : modelData.faellig.length > 10 ? Alltag.uhrzeit(modelData.faellig) : "") : Sprache.t("markiert", "flagged")
                    onGewaehlt: Alltag.oeffne("aufgaben")
                    onAbgehakt: {
                        erledigt = true;
                        Alltag.tue("kalender", "erledigt", { liste: modelData.liste, uid: modelData.uid, an: true });
                    }
                }
            }
        }

        // Musik: was gerade läuft
        Kachel {
            Layout.alignment: Qt.AlignTop
            symbol: "music_note"
            titel: Sprache.t("Musik", "Music")
            ton: "#f2545b"
            verweis: Sprache.t("Öffnen", "Open")
            onVerweisGewaehlt: wurzel.app("musik")
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 56
                    Layout.preferredHeight: 56
                    radius: 10
                    color: Optik.erhoben
                    clip: true
                    Image {
                        anchors.fill: parent
                        visible: status === Image.Ready
                        source: Medien.da ? (Medien.spieler.trackArtUrl ?? "") : ""
                        sourceSize: Qt.size(112, 112)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Symbol {
                        anchors.centerIn: parent
                        visible: !Medien.da || (Medien.spieler.trackArtUrl ?? "") === ""
                        name: "music_note"
                        groesse: 24
                        color: Optik.leise
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Schrift {
                        Layout.fillWidth: true
                        text: Medien.da ? Medien.spieler.trackTitle : Sprache.t("Gerade läuft nichts", "Nothing playing")
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        Layout.fillWidth: true
                        visible: Medien.da
                        text: Medien.da ? (Medien.spieler.trackArtist || Medien.name(Medien.spieler)) : ""
                        leise: true
                        groesse: Optik.klein
                    }
                }
                Knopf {
                    visible: Medien.da && (Medien.spieler.canGoPrevious ?? false)
                    flach: true
                    symbol: "skip_previous"
                    Accessible.name: Sprache.t("Zurück", "Previous")
                    onGedrueckt: Medien.spieler.previous()
                }
                Knopf {
                    visible: Medien.da
                    symbol: Medien.laeuft ? "pause" : "play_arrow"
                    Accessible.name: Medien.laeuft ? Sprache.t("Anhalten", "Pause") : Sprache.t("Abspielen", "Play")
                    onGedrueckt: Medien.spieler.togglePlaying()
                }
                Knopf {
                    visible: Medien.da && (Medien.spieler.canGoNext ?? false)
                    flach: true
                    symbol: "skip_next"
                    Accessible.name: Sprache.t("Weiter", "Next")
                    onGedrueckt: Medien.spieler.next()
                }
            }
        }

        // Zuletzt bearbeitete Notizen
        Kachel {
            Layout.alignment: Qt.AlignTop
            symbol: "sticky_note_2"
            titel: Sprache.t("Notizen", "Notes")
            ton: "#e6a117"
            verweis: Sprache.t("Tagesnotiz", "Daily note")
            onVerweisGewaehlt: wurzel.app("notizen", ":heute")
            Schrift {
                visible: wurzel.d !== null && (wurzel.d.notizen ?? []).length === 0
                Layout.fillWidth: true
                text: Sprache.t("Noch keine Notizen.", "No notes yet.")
                leise: true
            }
            Repeater {
                model: wurzel.d?.notizen ?? []
                Eintrag {
                    required property var modelData
                    titel: modelData.titel
                    text: modelData.anfang
                    farbe: "#e6a117"
                    rechts: Alltag.tagName(Alltag.iso(new Date(modelData.zeit * 1000)))
                    onGewaehlt: wurzel.app("notizen", modelData.pfad)
                }
            }
        }

        // Gesundheit in Kürze (nur wenn Daten eingelesen sind)
        Kachel {
            visible: wurzel.d?.gesundheit || wurzel.d?.sport ? true : false
            Layout.alignment: Qt.AlignTop
            symbol: "monitor_heart"
            titel: Sprache.t("Gesundheit", "Health")
            ton: "#e0465e"
            verweis: Sprache.t("Mehr", "More")
            onVerweisGewaehlt: Alltag.oeffne("gesundheit")
            Eintrag {
                visible: wurzel.d?.sport ? true : false
                farbe: "#13a07f"
                titel: wurzel.d?.sport ? wurzel.d.sport.titel : ""
                text: wurzel.d?.sport ? wurzel.d.sport.planName : ""
                rechts: wurzel.d?.sport ? Alltag.tagName(wurzel.d.sport.datum) + " · " + G.dauer(wurzel.d.sport.dauer) : ""
                onGewaehlt: Alltag.oeffne("training")
            }
            Eintrag {
                visible: wurzel.d?.gesundheit ? true : false
                klickbar: false
                farbe: "#f08a24"
                titel: Sprache.t("Schritte heute", "Steps today")
                rechts: wurzel.d?.gesundheit?.schritte != null ? Alltag.zahl(wurzel.d.gesundheit.schritte) + " / " + Alltag.zahl(Einstellungen.wert("alltag.zielSchritte", 8000)) : "–"
            }
            Eintrag {
                visible: wurzel.d?.gesundheit ? true : false
                klickbar: false
                farbe: "#6b6bd6"
                titel: Sprache.t("Schlaf letzte Nacht", "Sleep last night")
                rechts: wurzel.d?.gesundheit?.schlaf != null ? G.dauer(wurzel.d.gesundheit.schlaf) : "–"
            }
            Eintrag {
                visible: wurzel.d?.gesundheit ? true : false
                klickbar: false
                farbe: "#13a07f"
                titel: Sprache.t("Training, 7 Tage", "Workouts, 7 days")
                rechts: G.dauer(wurzel.d?.gesundheit?.training ?? 0) + " / " + G.dauer(Einstellungen.wert("alltag.zielTraining", 150))
            }
        }

        // Geschäft in Kürze (nur wenn eingeschaltet)
        Kachel {
            visible: wurzel.geschaeftAn && wurzel.d?.geschaeft
            Layout.alignment: Qt.AlignTop
            symbol: "storefront"
            titel: Sprache.t("Geschäft", "Business")
            ton: "#c2803a"
            verweis: Sprache.t("Öffnen", "Open")
            onVerweisGewaehlt: wurzel.app("geschaeft")
            Eintrag {
                klickbar: false
                farbe: "#c2803a"
                titel: Sprache.t("Offene Rechnungen", "Open invoices")
                rechts: wurzel.d?.geschaeft ? (wurzel.d.geschaeft.offenCent / 100).toLocaleString(Qt.locale("de_DE"), "f", 2) + " €" : ""
            }
            Eintrag {
                visible: (wurzel.d?.geschaeft?.ueberfaellig ?? 0) > 0
                klickbar: false
                farbe: Optik.warnung
                titel: Sprache.t("Überfällig", "Overdue")
                rechts: String(wurzel.d?.geschaeft?.ueberfaellig ?? 0)
            }
            Eintrag {
                visible: (wurzel.d?.geschaeft?.wartungen ?? 0) > 0
                klickbar: false
                farbe: "#0f9d8a"
                titel: Sprache.t("Wartungen fällig", "Maintenance due")
                rechts: String(wurzel.d?.geschaeft?.wartungen ?? 0)
            }
        }
    }
}
