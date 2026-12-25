import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Einstellungen → Assistent → Weckwort: Hinweis zum Mikrofon, Spracherkennung laden (feste Fassung, geprüft),
// eigene Aussprache anlernen, ausprobieren, entfernen. Kein Zeitgeber: gelesen wird beim Öffnen und nach
// jeder Aktion.
Item {
    id: wurzel

    property var stand: null // {eingerichtet, sprache, name, gelernt, dienst, lauscht, zuletzt, passt, groesse}
    property string schritt: "" // laden | pruefen | auspacken | entfernen | anlernen | probe
    property real anteil: 0
    property string meldung: ""
    property var runde: null // beim Anlernen {runde, von, zustand, gehoert}
    property string gehoert: "" // beim Ausprobieren
    property bool abgebrochen: false
    readonly property bool da: stand?.eingerichtet ?? false
    readonly property bool beschaeftigt: schritt !== ""
    readonly property string weckwort: ({ hey_orchard: "„Hey Orchard“", hallo_orchard: "„Hallo Orchard“", hey_computer: "„Hey Computer“", hallo_computer: "„Hallo Computer“", hey_jarvis: "„Hey Jarvis“" })[Einstellungen.wert("assistent.weckwortName", "hey_computer")] ?? "„Hey Computer“"

    implicitHeight: karte.implicitHeight
    Component.onCompleted: lies()
    function lies() {
        lesen.rufe(["orchard-weckwort", "status"]);
    }
    function tu(was) {
        meldung = "";
        gehoert = "";
        runde = null;
        anteil = 0;
        schritt = was === "entfernen" ? "entfernen" : was === "anlernen" ? "anlernen" : was === "hoere" ? "probe" : "laden";
        ruf.rufe(["orchard-weckwort", was]);
    }
    // Der Name kann sich hier ändern, ohne dass die Seite neu aufgeht.
    Connections {
        target: Einstellungen
        function onEigeneChanged() {
            if (!wurzel.beschaeftigt)
                lesen.rufe(["orchard-weckwort", "status"]);
        }
    }

    Ruf {
        id: lesen
        onZeile: o => {
            if (o.status)
                wurzel.stand = o.status;
        }
    }
    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (o.schritt) {
                wurzel.schritt = o.schritt;
                wurzel.anteil = o.anteil ?? wurzel.anteil;
            } else if (o.anlernen)
                wurzel.runde = o.anlernen;
            else if (o.zustand !== undefined)
                wurzel.gehoert = o.text ?? "";
            else if (o.fertig)
                wurzel.runde = null;
        }
        onFertig: (code, text) => {
            if (wurzel.abgebrochen)
                wurzel.abgebrochen = false;
            else if (code !== 0)
                wurzel.meldung = text || Sprache.t("Das hat nicht geklappt.", "That did not work.");
            else if (wurzel.schritt === "probe" && wurzel.gehoert === "")
                wurzel.meldung = Sprache.t("Nichts verstanden. Ist das richtige Mikrofon gewählt (Einstellungen → Ton)?", "Nothing understood. Is the right microphone selected (Settings → Sound)?");
            wurzel.schritt = "";
            wurzel.lies();
        }
    }

    Karte {
        id: karte
        width: parent.width
        implicitHeight: spalte.implicitHeight + 32
        ColumnLayout {
            id: spalte
            x: 16
            y: 16
            width: parent.width - 32
            spacing: 12

            RowLayout {
                Layout.fillWidth: true
                spacing: 14
                Rectangle {
                    Layout.preferredWidth: 44
                    Layout.preferredHeight: 44
                    radius: 22
                    color: wurzel.stand?.lauscht ? Optik.akzent : Optik.beruehrt
                    Symbol {
                        anchors.centerIn: parent
                        name: wurzel.beschaeftigt && wurzel.schritt !== "anlernen" && wurzel.schritt !== "probe" ? "downloading" : wurzel.stand?.lauscht || wurzel.schritt === "anlernen" || wurzel.schritt === "probe" ? "mic" : "mic_off"
                        groesse: 24
                        voll: true
                        color: wurzel.stand?.lauscht ? Optik.aufAkzent : Optik.text
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Schrift {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        groesse: 16
                        font.weight: Font.DemiBold
                        text: wurzel.schritt === "laden" ? Sprache.t("Wird geladen …", "Downloading …") : wurzel.schritt === "pruefen" ? Sprache.t("Wird geprüft …", "Verifying …") : wurzel.schritt === "auspacken" ? Sprache.t("Wird eingerichtet …", "Setting up …") : wurzel.schritt === "entfernen" ? Sprache.t("Wird entfernt …", "Removing …") : wurzel.stand === null ? Sprache.t("Weckwort", "Wake word") : !wurzel.stand.passt ? Sprache.t("Für diesen Rechner nicht verfügbar", "Not available for this computer") : !wurzel.da ? Sprache.t("Spracherkennung fehlt noch", "Speech recognition not downloaded yet") : wurzel.stand.lauscht ? Sprache.t("Hört auf ", "Listening for ") + wurzel.weckwort : wurzel.stand.dienst ? Sprache.t("Pausiert", "Paused") : Sprache.t("Bereit", "Ready")
                    }
                    Schrift {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        groesse: 13
                        color: Optik.leise
                        text: {
                            const z = wurzel.stand;
                            if (z === null)
                                return "";
                            if (!wurzel.da)
                                return Sprache.t("Einmal rund ", "A one-time download of about ") + Math.round(z.groesse / 1e6) + Sprache.t(" MB laden. Danach läuft alles ohne Internet auf diesem Rechner.", " MB. After that everything runs on this computer without internet.");
                            const zuletzt = z.zuletzt > 0 ? " · " + Sprache.t("zuletzt gehört ", "last heard ") + new Date(z.zuletzt * 1000).toLocaleTimeString(Sprache.gebiet, "HH:mm") : "";
                            return (z.lauscht ? Sprache.t("Sag ", "Say ") + wurzel.weckwort + Sprache.t(" und dann deine Frage.", " and then your question.") : z.dienst ? Sprache.t("Bei gesperrtem Bildschirm ist das Mikrofon zu.", "The microphone is closed while the screen is locked.") : Sprache.t("Startet gleich.", "Starting shortly.")) + zuletzt + (z.gelernt > 0 ? " · " + Sprache.t("eigene Aussprache gelernt", "own pronunciation learned") : "");
                        }
                    }
                }
            }

            // Hinweis beim Einschalten: was mit dem Mikrofon passiert.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: hinweis.implicitHeight + 20
                radius: Math.min(14, Optik.rundung)
                color: Optik.beruehrt
                RowLayout {
                    id: hinweis
                    x: 12
                    y: 10
                    width: parent.width - 24
                    spacing: 10
                    Symbol {
                        Layout.alignment: Qt.AlignTop
                        name: "shield_person"
                        groesse: 20
                        color: Optik.akzent
                    }
                    Schrift {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        groesse: 13
                        text: Sprache.t("Solange das Weckwort an ist, ist das Mikrofon offen. Erkannt wird nur hier auf dem Rechner: kein Ton wird gespeichert oder gesendet. Erst was du nach dem Weckwort sagst, geht als Text an den Assistenten. Bei gesperrtem Bildschirm hört nichts zu. Braucht etwa 150 MB Speicher.", "While the wake word is on, the microphone is open. Recognition happens only on this computer: no audio is stored or sent. Only what you say after the wake word goes to the assistant as text. Nothing listens while the screen is locked. Uses about 150 MB of memory.")
                    }
                }
            }

            // Fortschritt beim Laden
            Rectangle {
                visible: wurzel.schritt === "laden" || wurzel.schritt === "pruefen" || wurzel.schritt === "auspacken"
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: Optik.beruehrt
                Rectangle {
                    width: parent.width * (wurzel.schritt === "laden" ? wurzel.anteil : 1)
                    height: parent.height
                    radius: 3
                    color: Optik.akzent
                    Behavior on width {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
            }

            // Anlernen: Schritt für Schritt, mit Punkten für die Runden.
            ColumnLayout {
                visible: wurzel.schritt === "anlernen"
                Layout.fillWidth: true
                spacing: 8
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.weight: Font.DemiBold
                    text: wurzel.runde === null ? Sprache.t("Einen Moment …", "One moment …") : wurzel.runde.zustand === "sprich" ? Sprache.t("Sag jetzt deutlich ", "Now say clearly ") + wurzel.weckwort : wurzel.runde.zustand === "nichts" ? Sprache.t("Nicht verstanden – gleich nochmal.", "Didn’t catch that – once more.") : Sprache.t("Verstanden.", "Got it.")
                }
                Row {
                    spacing: 8
                    Repeater {
                        model: wurzel.runde?.von ?? 3
                        Rectangle {
                            required property int index
                            width: 10
                            height: 10
                            radius: 5
                            color: wurzel.runde !== null && index < wurzel.runde.runde - (wurzel.runde.zustand === "sprich" ? 1 : 0) ? Optik.akzent : Optik.beruehrt
                        }
                    }
                }
            }

            Schrift {
                visible: wurzel.schritt === "probe" || wurzel.gehoert !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: wurzel.schritt === "probe" && wurzel.gehoert === "" ? Sprache.t("Sprich einen Satz …", "Say a sentence …") : Sprache.t("Verstanden: „", "Understood: “") + wurzel.gehoert + Sprache.t("“", "”")
            }

            Schrift {
                visible: wurzel.meldung !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                groesse: 13
                color: Optik.warnung
                text: wurzel.meldung
            }

            Flow {
                visible: wurzel.stand !== null && wurzel.stand.passt && !wurzel.beschaeftigt
                Layout.fillWidth: true
                spacing: 8
                Knopf {
                    visible: !wurzel.da
                    aktiv: true
                    symbol: "download"
                    text: Sprache.t("Laden", "Download")
                    onGedrueckt: wurzel.tu("einrichten")
                }
                Knopf {
                    visible: wurzel.da
                    symbol: "record_voice_over"
                    text: Sprache.t("Aussprache anlernen", "Learn my pronunciation")
                    onGedrueckt: wurzel.tu("anlernen")
                }
                Knopf {
                    visible: wurzel.da
                    symbol: "mic"
                    text: Sprache.t("Ausprobieren", "Try it")
                    onGedrueckt: wurzel.tu("hoere")
                }
                Knopf {
                    visible: wurzel.da
                    flach: true
                    symbol: "delete"
                    text: Sprache.t("Entfernen", "Remove")
                    onGedrueckt: wurzel.tu("entfernen")
                }
            }
            Knopf {
                visible: wurzel.schritt === "anlernen" || wurzel.schritt === "probe"
                flach: true
                symbol: "close"
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: {
                    wurzel.abgebrochen = true;
                    ruf.abbrechen();
                }
            }
        }
    }
}
