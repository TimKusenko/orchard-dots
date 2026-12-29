import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "../gemeinsam" as G

// Fehler-Sammler: Brüche (Versionen, Bibliotheken) mit Reparatur-Knopf, Abstürze, gruppierte Fehlermeldungen aller
// Programme und Dienste. Gesammelt wird nur beim Öffnen und auf Knopfdruck (orchard-bericht), nie im Hintergrund.
// „Dem Assistenten geben“ zeigt erst den geschwärzten Bericht, gesendet wird erst im Assistenten selbst.
Item {
    id: wurzel

    property var d: null
    property bool laedt: false
    property string meldung: ""
    property string vorschau: "" // geschwärzter Kurzbericht vor dem Übergeben
    property bool nurNeu: false // nur, was seit „Alles als gesehen markieren“ dazukam
    property real gesammelt: 0 // Zeit der letzten Sammlung (ms)
    readonly property var brueche: d?.brueche ?? []
    readonly property var abstuerze: (d?.abstuerze ?? []).filter(a => !nurNeu || a.zeit > (d?.gesehen ?? 0))
    readonly property var gruppen: (d?.gruppen ?? []).filter(g => !nurNeu || g.neu)
    readonly property bool leer: d !== null && brueche.length + abstuerze.length + gruppen.length === 0

    Component.onCompleted: sammle(true)
    function sammle(gruendlich) {
        laedt = true;
        meldung = "";
        sammler.rufe(["orchard-bericht", "sammeln"].concat(gruendlich ? ["--gruendlich"] : []), "");
    }
    function zeit(s) {
        if (!s)
            return "";
        const z = new Date(s * 1000), h = new Date();
        const uhr = Qt.formatTime(z, "HH:mm");
        return z.toDateString() === h.toDateString() ? Sprache.t("heute ", "today ") + uhr : Qt.formatDate(z, "dd.MM.") + " " + uhr;
    }
    function farbe(schwere) {
        return schwere === "hoch" ? Optik.warnung : schwere === "mittel" ? "#e6a117" : Optik.leise;
    }

    Ruf {
        id: sammler
        onZeile: o => {
            if (o.brueche !== undefined && o.gruppen !== undefined) {
                wurzel.d = o;
                wurzel.gesammelt = Date.now();
            }
            else if (o.ergebnis?.kopiert)
                wurzel.meldung = Sprache.t("Bericht kopiert.", "Report copied.");
            else if (o.ergebnis?.gestartet)
                wurzel.meldung = Sprache.t("Reparatur läuft im Terminal.", "Repair is running in the terminal.");
        }
        onFertig: (c, m) => {
            wurzel.laedt = false;
            if (c !== 0)
                wurzel.meldung = m !== "" ? m : Sprache.t("Das ging nicht.", "That did not work.");
        }
    }
    Ruf {
        id: tat
        reihe: true
        onZeile: o => sammler.zeile(o)
        onFertig: (c, m) => {
            if (c !== 0)
                wurzel.meldung = m;
        }
    }
    Process {
        id: kurz
        command: ["orchard-bericht", "text", "--kurz"]
        stdout: StdioCollector {
            onStreamFinished: wurzel.vorschau = text
        }
    }

    // ── Kopf ──
    Row {
        id: kopf
        x: 20
        y: 14
        width: parent.width - 40
        spacing: 8
        Column {
            width: parent.width - knoepfe.width - 8
            anchors.verticalCenter: parent.verticalCenter
            // Zähler statt einer zweiten Überschrift (der Seitentitel steht schon oben)
            Row {
                spacing: 6
                height: 28
                Repeater {
                    model: wurzel.d === null ? [] : [
                        [wurzel.brueche.length, Sprache.t(wurzel.brueche.length === 1 ? "Bruch" : "Brüche", wurzel.brueche.length === 1 ? "breakage" : "breakages"), Optik.warnung],
                        [wurzel.abstuerze.length, Sprache.t(wurzel.abstuerze.length === 1 ? "Absturz" : "Abstürze", wurzel.abstuerze.length === 1 ? "crash" : "crashes"), "#e6a117"],
                        [wurzel.gruppen.length, Sprache.t(wurzel.gruppen.length === 1 ? "Meldung" : "Meldungen", wurzel.gruppen.length === 1 ? "message" : "messages"), Optik.akzent]
                    ]
                    Rectangle {
                        required property var modelData
                        anchors.verticalCenter: parent.verticalCenter
                        width: zaehler.implicitWidth + 20
                        height: 26
                        radius: 13
                        color: modelData[0] > 0 ? Qt.alpha(modelData[2], 0.16) : Optik.erhoben
                        Schrift {
                            id: zaehler
                            anchors.centerIn: parent
                            stufe: "klein"
                            leise: modelData[0] === 0
                            font.weight: Font.DemiBold
                            font.features: ({ tnum: 1 })
                            color: modelData[0] > 0 ? modelData[2] : Optik.leise
                            text: modelData[0] + " " + modelData[1]
                        }
                    }
                }
                G.Segmente {
                    visible: wurzel.d !== null
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28
                    knapp: kopf.width < 900
                    werte: [["alle", "Alle", "All", "list"], ["neu", "Nur neue", "New only", "new_releases"]]
                    wert: wurzel.nurNeu ? "neu" : "alle"
                    onGewaehlt: id => wurzel.nurNeu = id === "neu"
                }
            }
            Schrift {
                width: parent.width
                stufe: "klein"
                elide: Text.ElideRight
                text: wurzel.laedt ? Sprache.t("Sammle aus Protokollen, Journal und Absturzberichten …", "Collecting from logs, journal and crash reports …") : wurzel.gesammelt > 0 ? Sprache.t("Geprüft um %1 – gesammelt wird nur hier und auf Knopfdruck.", "Checked at %1 – collected only here and on request.").arg(Qt.formatTime(new Date(wurzel.gesammelt), "HH:mm")) : ""
            }
        }
        Row {
            id: knoepfe
            spacing: 6
            anchors.verticalCenter: parent.verticalCenter
            Knopf {
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu prüfen", "Check again")
                enabled: !wurzel.laedt
                onGedrueckt: wurzel.sammle(true)
            }
            Knopf {
                symbol: "content_copy"
                text: Sprache.t("Kopieren", "Copy")
                onGedrueckt: tat.rufe(["orchard-bericht", "kopieren"], "")
            }
            Knopf {
                objectName: "assistentGeben"
                aktiv: true
                symbol: "auto_awesome"
                text: Sprache.t("Dem Assistenten geben", "Give to assistant")
                onGedrueckt: {
                    wurzel.vorschau = "";
                    kurz.running = true;
                    vorschauKarte.visible = true;
                }
            }
        }
    }

    // Leerzustand nur bauen, wenn er gebraucht wird (spart Speicher)
    Loader {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 30
        active: wurzel.leer && wurzel.meldung === "" && !vorschauKarte.visible
        sourceComponent: G.Leer {
            width: Math.min(380, wurzel.width - 48)
            symbol: "verified"
            titel: wurzel.nurNeu ? Sprache.t("Nichts Neues", "Nothing new") : Sprache.t("Alles in Ordnung", "All good")
            text: wurzel.nurNeu ? Sprache.t("Seit dem letzten Ansehen ist kein Fehler dazugekommen.", "No error has appeared since you last looked.") : Sprache.t("Keine Brüche, keine Abstürze und keine Fehlermeldungen in den Protokollen.", "No breakages, no crashes and no error messages in the logs.")
            knopf: wurzel.nurNeu ? Sprache.t("Alle zeigen", "Show all") : ""
            knopfSymbol: "list"
            onGedrueckt: wurzel.nurNeu = false
        }
    }
    // ── Liste ──
    Flickable {
        id: liste
        anchors.fill: parent
        anchors.topMargin: kopf.y + kopf.height + 10
        visible: !vorschauKarte.visible && !(wurzel.leer && wurzel.meldung === "")
        contentHeight: inhalt.height + 30
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: inhalt
            x: 20
            width: liste.width - 40
            spacing: 8

            Schrift {
                width: parent.width
                visible: wurzel.meldung !== ""
                color: Optik.akzent
                wrapMode: Text.Wrap
                text: wurzel.meldung
            }

            // Brüche zuerst: sie erklären oft alles andere (z. B. Quickshell ↔ Qt).
            Repeater {
                model: wurzel.brueche
                Rectangle {
                    id: bk
                    required property var modelData
                    width: inhalt.width
                    height: bkInhalt.height + 24
                    radius: Optik.rundung * 0.7
                    color: Qt.alpha(wurzel.farbe(modelData.schwere), 0.1)
                    border.width: 1
                    border.color: Qt.alpha(wurzel.farbe(modelData.schwere), 0.45)
                    Row {
                        id: bkInhalt
                        x: 14
                        y: 12
                        width: parent.width - 28
                        spacing: 12
                        Symbol {
                            name: bk.modelData.schwere === "hoch" ? "error" : "warning"
                            groesse: 24
                            color: wurzel.farbe(bk.modelData.schwere)
                        }
                        Column {
                            width: parent.width - 36 - reparieren.width - 12
                            spacing: 2
                            Schrift {
                                width: parent.width
                                text: bk.modelData.titel
                                font.weight: Font.Bold
                                wrapMode: Text.Wrap
                            }
                            Schrift {
                                width: parent.width
                                stufe: "klein"
                                wrapMode: Text.Wrap
                                text: bk.modelData.text
                            }
                        }
                        Knopf {
                            id: reparieren
                            anchors.verticalCenter: parent.verticalCenter
                            aktiv: bk.modelData.schwere === "hoch"
                            symbol: "build"
                            text: bk.modelData.knopf
                            onGedrueckt: tat.rufe(["orchard-bericht", "reparieren", bk.modelData.id], "")
                        }
                    }
                }
            }

            Schrift {
                visible: wurzel.abstuerze.length > 0
                topPadding: 6
                text: Sprache.t("Abstürze", "Crashes")
                font.weight: Font.Bold
            }
            Repeater {
                model: wurzel.abstuerze.slice(0, 12)
                LeistenZeile {
                    required property var modelData
                    width: inhalt.width
                    height: 38
                    symbol: "heart_broken"
                    text: modelData.app
                    zusatz: (modelData.anzahl > 1 ? "×" + modelData.anzahl + Sprache.t(" · zuletzt ", " · last ") : "") + wurzel.zeit(modelData.zeit) + " · " + (modelData.code !== undefined && modelData.code !== null ? Sprache.t("Code ", "code ") + modelData.code : Sprache.t("Signal ", "signal ") + (modelData.signal ?? "?")) + (modelData.zeit > (wurzel.d?.gesehen ?? 0) ? Sprache.t(" · neu", " · new") : "")
                }
            }

            Schrift {
                visible: wurzel.gruppen.length > 0
                topPadding: 6
                text: Sprache.t("Meldungen (gleiche zusammengefasst, neueste zuerst)", "Messages (same ones grouped, newest first)")
                font.weight: Font.Bold
            }
            Repeater {
                model: wurzel.gruppen
                Rectangle {
                    id: gz
                    required property var modelData
                    width: inhalt.width
                    height: gzText.height + 18
                    radius: 10
                    color: gzm.containsMouse ? Optik.beruehrt : Optik.erhoben
                    Rectangle {
                        visible: gz.modelData.neu
                        x: 8
                        y: 14
                        width: 7
                        height: 7
                        radius: 4
                        color: Optik.akzent
                    }
                    Column {
                        id: gzText
                        x: 22
                        y: 9
                        width: parent.width - 34
                        Schrift {
                            width: parent.width
                            stufe: "klein"
                            elide: Text.ElideRight
                            text: gz.modelData.app + " · ×" + gz.modelData.anzahl + " · " + wurzel.zeit(gz.modelData.zuletzt) + " · " + gz.modelData.quelle
                        }
                        Schrift {
                            width: parent.width
                            wrapMode: Text.WrapAnywhere
                            maximumLineCount: gzm.containsMouse ? 8 : 2
                            elide: Text.ElideRight
                            font.family: "monospace"
                            groesse: Optik.klein
                            text: gz.modelData.meldung
                        }
                    }
                    MouseArea {
                        id: gzm
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.RightButton
                        onClicked: Quickshell.clipboardText = gz.modelData.app + ": " + gz.modelData.meldung
                    }
                }
            }

            Schrift {
                visible: wurzel.d !== null
                width: parent.width
                topPadding: 10
                stufe: "klein"
                wrapMode: Text.Wrap
                text: Sprache.t("Protokolle: ", "Logs: ") + ((wurzel.d?.orte ?? []).map(o => o.pfad).join(", ") || Sprache.t("noch keine (Programme schreiben sie beim nächsten Start)", "none yet (apps write them on their next start)"))
            }
            Row {
                spacing: 8
                Knopf {
                    flach: true
                    symbol: "done_all"
                    text: Sprache.t("Alles als gesehen markieren", "Mark all as seen")
                    onGedrueckt: {
                        tat.rufe(["orchard-bericht", "gesehen"], "");
                        wurzel.sammle(false);
                    }
                }
                Knopf {
                    flach: true
                    symbol: "folder_open"
                    text: Sprache.t("Protokoll-Ordner", "Log folder")
                    onGedrueckt: Quickshell.execDetached(["orchard-app", "dateien", Einstellungen.zustandOrdner])
                }
            }
        }
    }

    // ── Vorschau vor dem Übergeben ──
    Column {
        id: vorschauKarte
        visible: false
        anchors.fill: parent
        anchors.topMargin: kopf.y + kopf.height + 10
        anchors.margins: 20
        spacing: 10
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            text: Sprache.t("Das bekommt der Assistent – ohne persönliche Daten (Heimordner als ~, Mail-Adressen, Schlüssel, Passwörter und Adressen geschwärzt). Ist ein Cloud-Modell eingestellt, geht der Text dorthin. Gesendet wird erst, wenn du im Assistenten auf Senden drückst.", "This is what the assistant gets – without personal data (home folder as ~, mail addresses, keys, passwords and addresses blacked out). If a cloud model is set up, the text goes there. Nothing is sent until you press Send in the assistant.")
        }
        Rectangle {
            width: parent.width
            height: parent.height - 120
            radius: 10
            color: Optik.erhoben
            Flickable {
                id: vf
                anchors.fill: parent
                anchors.margins: 10
                contentHeight: vt.height
                clip: true
                Schrift {
                    id: vt
                    width: vf.width
                    wrapMode: Text.WrapAnywhere
                    font.family: "monospace"
                    groesse: Optik.klein
                    text: wurzel.vorschau !== "" ? wurzel.vorschau : Sprache.t("Bericht wird erstellt …", "Building the report …")
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Zurück", "Back")
                onGedrueckt: vorschauKarte.visible = false
            }
            Knopf {
                aktiv: true
                symbol: "send"
                enabled: wurzel.vorschau !== ""
                text: Sprache.t("Im Assistenten öffnen", "Open in assistant")
                onGedrueckt: {
                    Quickshell.execDetached(["orchard-app", "assistent", Sprache.t("Bitte analysiere diesen Orchard-Fehlerbericht: Was ist die wahrscheinlichste Ursache, was soll ich zuerst tun, und welche Fehler hängen zusammen?\n\n", "Please analyse this Orchard error report: what is the most likely cause, what should I do first, and which errors are related?\n\n") + wurzel.vorschau]);
                    vorschauKarte.visible = false;
                }
            }
        }
    }
}
