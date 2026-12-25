import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Einstellungen → Assistent: der Motor für Aufgaben. Zeigt, ob er da ist und ob er gerade arbeitet,
// lädt ihn (feste Fassung, geprüft), bringt ihn auf den neuen Stand oder entfernt ihn.
// Kein Zeitgeber: der Zustand wird beim Öffnen und nach jeder Aktion gelesen.
Item {
    id: wurzel

    property var stand: null // {installiert, fassung, aktuell, passt, laeuft, motor, speicherKb}
    property string schritt: "" // laden | pruefen | entfernen
    property real anteil: 0
    property string meldung: ""
    readonly property bool da: stand !== null && stand.installiert !== ""
    readonly property bool beschaeftigt: schritt !== ""

    implicitHeight: karte.implicitHeight
    Component.onCompleted: lies()
    function lies() {
        ruf.rufe(["orchard-agent", "zustand"]);
    }
    function tu(was) {
        meldung = "";
        schritt = was === "entferne" ? "entfernen" : "laden";
        anteil = 0;
        ruf.rufe(["orchard-agent", was]);
    }

    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (o.zustand)
                wurzel.stand = o.zustand;
            else if (o.schritt) {
                wurzel.schritt = o.schritt;
                wurzel.anteil = o.anteil ?? wurzel.anteil;
            } else if (o.fertig) {
                wurzel.schritt = "";
                wurzel.lies();
            }
        }
        onFertig: (code, text) => {
            if (code !== 0) {
                wurzel.schritt = "";
                wurzel.meldung = text || Sprache.t("Das hat nicht geklappt.", "That did not work.");
            }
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
                    color: wurzel.stand?.motor ? Optik.akzent : Optik.beruehrt
                    Symbol {
                        anchors.centerIn: parent
                        name: wurzel.beschaeftigt ? "downloading" : wurzel.stand?.motor ? "neurology" : wurzel.da ? "bedtime" : "smart_toy"
                        groesse: 24
                        voll: true
                        color: wurzel.stand?.motor ? Optik.aufAkzent : Optik.text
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
                        text: wurzel.schritt === "laden" ? Sprache.t("Wird geladen …", "Downloading …") : wurzel.schritt === "pruefen" ? Sprache.t("Wird geprüft …", "Verifying …") : wurzel.schritt === "entfernen" ? Sprache.t("Wird entfernt …", "Removing …") : wurzel.stand === null ? Sprache.t("Agent", "Agent") : !wurzel.stand.passt ? Sprache.t("Für diesen Rechner nicht verfügbar", "Not available for this computer") : !wurzel.da ? Sprache.t("Agent nicht installiert", "Agent not installed") : wurzel.stand.motor ? Sprache.t("Agent geladen", "Agent loaded") : Sprache.t("Agent bereit", "Agent ready")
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
                                return Sprache.t("Rund 11 MB. Plant Aufgaben in mehreren Schritten und benutzt dabei nur die Werkzeuge des Assistenten.", "About 11 MB. Plans tasks in several steps and only uses the assistant’s tools.");
                            const fassung = Sprache.t("Fassung ", "Version ") + z.installiert;
                            if (z.motor)
                                return fassung + " · " + Math.round(z.speicherKb / 1024) + " MB · " + Sprache.t("antwortet sofort und gibt den Speicher nach der Ruhezeit frei", "answers at once and frees the memory after the rest time");
                            if (!z.aktuell)
                                return fassung + " · " + Sprache.t("Fassung ", "Version ") + z.fassung + Sprache.t(" steht bereit", " is ready");
                            return fassung + " · " + Sprache.t("ruht und braucht keinen Speicher, bis du ihm eine Aufgabe gibst", "rests and uses no memory until you give it a task");
                        }
                    }
                }
            }

            // Fortschritt beim Laden
            Rectangle {
                visible: wurzel.schritt === "laden" || wurzel.schritt === "pruefen"
                Layout.fillWidth: true
                Layout.preferredHeight: 6
                radius: 3
                color: Optik.beruehrt
                Rectangle {
                    width: parent.width * (wurzel.schritt === "pruefen" ? 1 : wurzel.anteil)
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

            Schrift {
                visible: wurzel.meldung !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                groesse: 13
                color: Optik.warnung
                text: wurzel.meldung
            }

            RowLayout {
                visible: wurzel.stand !== null && wurzel.stand.passt && !wurzel.beschaeftigt
                Layout.fillWidth: true
                spacing: 8
                Knopf {
                    visible: !wurzel.da || !wurzel.stand.aktuell
                    aktiv: true
                    symbol: wurzel.da ? "update" : "download"
                    text: wurzel.da ? Sprache.t("Aktualisieren", "Update") : Sprache.t("Installieren", "Install")
                    onGedrueckt: wurzel.tu("installiere")
                }
                Knopf {
                    visible: wurzel.stand?.motor ?? false
                    symbol: "stop_circle"
                    text: Sprache.t("Jetzt beenden", "Stop now")
                    onGedrueckt: {
                        ruf.rufe(["orchard-agent", "stopp"]);
                        wurzel.lies();
                    }
                }
                Item {
                    Layout.fillWidth: true
                }
                Knopf {
                    visible: wurzel.da
                    flach: true
                    symbol: "delete"
                    text: Sprache.t("Entfernen", "Remove")
                    onGedrueckt: wurzel.tu("entferne")
                }
            }
        }
    }
}
