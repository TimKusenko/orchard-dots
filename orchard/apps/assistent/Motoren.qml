import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Assistent → Agent → Motor: welcher Agent denkt. Jede Karte zeigt die geschätzten Ressourcen gegen den
// freien Speicher dieses Rechners, installiert in fester Fassung (Prüfsumme), ohne Terminal und ohne root.
// Gehandelt wird immer über Orchards Werkzeuge mit Rückfrage – egal welcher Motor gewählt ist.
ColumnLayout {
    id: wurzel

    property var motoren: []
    property var speicher: ({})
    property string arbeitet: "" // Kennung des Motors, der gerade geladen wird
    property string schritt: ""
    property real anteil: 0
    property string meldung: ""
    readonly property string wahl: Einstellungen.wert("assistent.motor", "auto")

    spacing: 10
    Component.onCompleted: lies()
    function lies() {
        ruf.rufe(["orchard-agent", "motoren"]);
    }
    function tu(was, id) {
        meldung = "";
        arbeitet = id;
        schritt = was === "installiere" ? "laden" : "";
        anteil = 0;
        ruf.rufe(["orchard-agent", was, id]);
    }
    function mb(x) {
        return x >= 1000 ? (x / 1000).toLocaleString(Qt.locale(), "f", 1) + " GB" : x + " MB";
    }

    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (o.motoren) {
                wurzel.motoren = o.motoren;
                wurzel.speicher = o.speicher ?? {};
            } else if (o.schritt) {
                wurzel.schritt = o.schritt;
                wurzel.anteil = o.anteil ?? wurzel.anteil;
            } else if (o.fertig) {
                wurzel.arbeitet = "";
                wurzel.schritt = "";
                wurzel.lies();
            } else if (o.fehler)
                wurzel.meldung = Sprache.t(o.fehler, o.error ?? o.fehler);
        }
        onFertig: (code, text) => {
            if (code !== 0) {
                wurzel.arbeitet = "";
                wurzel.schritt = "";
                if (wurzel.meldung === "")
                    wurzel.meldung = text || Sprache.t("Das hat nicht geklappt.", "That did not work.");
            }
        }
    }

    Schrift {
        Layout.fillWidth: true
        visible: (wurzel.speicher.gesamtMb ?? 0) > 0
        text: Sprache.t("Dieser Rechner: %1 Speicher, gerade %2 frei. Geschätzt wird der Bedarf während einer Aufgabe; danach gibt der Motor den Speicher wieder frei.", "This computer: %1 memory, %2 free right now. Estimates are for while a task runs; afterwards the engine frees the memory.").arg(wurzel.mb(wurzel.speicher.gesamtMb ?? 0)).arg(wurzel.mb(wurzel.speicher.freiMb ?? 0))
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }

    Repeater {
        model: wurzel.motoren
        Karte {
            id: karte
            required property var modelData
            readonly property var m: modelData
            readonly property bool gewaehlt: m.gewaehlt
            readonly property bool laedt: wurzel.arbeitet === m.id
            Layout.fillWidth: true
            implicitHeight: inhalt.implicitHeight + 28
            opacity: m.verfuegbar ? 1 : 0.7
            border.width: gewaehlt ? 2 : 0
            border.color: Optik.akzent

            ColumnLayout {
                id: inhalt
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Symbol {
                        name: karte.gewaehlt ? "radio_button_checked" : "radio_button_unchecked"
                        groesse: 22
                        color: karte.gewaehlt ? Optik.akzent : Optik.leise
                    }
                    ColumnLayout {
                        spacing: 1
                        Schrift {
                            text: karte.m.name + (karte.m.fassung ? "  " + karte.m.fassung : "") + (karte.m.experimentell ? Sprache.t("  · experimentell", "  · experimental") : "") + (karte.m.id === "hermes" ? Sprache.t("  · Favorit", "  · favourite") : "")
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            text: karte.m.von + " · " + karte.m.lizenz
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    Knopf {
                        visible: karte.m.verfuegbar && !karte.m.installiert && !karte.laedt
                        text: karte.m.fehlt.length > 0 ? Sprache.t("Vorbereiten", "Prepare") : Sprache.t("Installieren", "Install")
                        symbol: karte.m.fehlt.length > 0 ? "terminal" : "download"
                        enabled: wurzel.arbeitet === ""
                        onGedrueckt: karte.m.fehlt.length > 0 ? ruf.rufe(["orchard-agent", "pakete", karte.m.id]) : wurzel.tu("installiere", karte.m.id)
                    }
                    Knopf {
                        visible: karte.m.installiert && karte.m.id !== "orchard" && !karte.laedt
                        flach: true
                        symbol: "delete"
                        Accessible.name: Sprache.t("Entfernen", "Remove")
                        enabled: wurzel.arbeitet === ""
                        onGedrueckt: {
                            if (karte.gewaehlt)
                                Einstellungen.setze("assistent.motor", "orchard");
                            wurzel.tu("entferne", karte.m.id);
                        }
                    }
                    Knopf {
                        visible: karte.m.installiert && !karte.gewaehlt
                        text: Sprache.t("Wählen", "Choose")
                        onGedrueckt: {
                            Einstellungen.setze("assistent.motor", karte.m.id);
                            ruf.rufe(["orchard-agent", "stopp"]);
                            wurzel.lies();
                        }
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    text: karte.m.text
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                // Ressourcen auf einen Blick; rot, wenn es auf diesem Rechner eng wird.
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [["memory", Sprache.t("RAM ", "RAM ") + karte.m.ram[0] + "–" + wurzel.mb(karte.m.ram[1]), !karte.m.passt], ["hard_drive", Sprache.t("Platte ", "Disk ") + (karte.m.platte > 0 ? wurzel.mb(karte.m.platte) : Sprache.t("nichts extra", "nothing extra")), false], ["timer", Sprache.t("Start ", "Start ") + (karte.m.start_s > 0 ? "~" + karte.m.start_s + " s" : Sprache.t("sofort", "instant")), false]]
                        Rectangle {
                            id: pille
                            required property var modelData
                            height: 26
                            width: pilleZeile.implicitWidth + 18
                            radius: 13
                            color: modelData[2] ? Qt.rgba(0.85, 0.25, 0.2, 0.18) : Optik.erhoben
                            Row {
                                id: pilleZeile
                                anchors.centerIn: parent
                                spacing: 5
                                Symbol {
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: pille.modelData[0]
                                    groesse: 15
                                }
                                Schrift {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: pille.modelData[1]
                                    groesse: Optik.klein
                                }
                            }
                        }
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    visible: karte.m.fehlt.length > 0
                    text: Sprache.t("Braucht noch: %1. „Vorbereiten“ installiert das sichtbar im Terminal.", "Still needs: %1. “Prepare” installs it visibly in the terminal.").arg(karte.m.fehlt.join(", "))
                    leise: true
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
                Rectangle {
                    Layout.fillWidth: true
                    visible: karte.laedt && wurzel.schritt !== ""
                    height: 6
                    radius: 3
                    color: Optik.beruehrt
                    Rectangle {
                        width: parent.width * (wurzel.schritt === "laden" ? wurzel.anteil : 1)
                        height: parent.height
                        radius: 3
                        color: Optik.akzent
                    }
                }
                Schrift {
                    visible: karte.laedt && wurzel.schritt !== ""
                    text: wurzel.schritt === "laden" ? Sprache.t("Wird geladen …", "Downloading …") : wurzel.schritt === "pruefen" ? Sprache.t("Prüfsumme wird geprüft …", "Checking the checksum …") : Sprache.t("Wird eingerichtet …", "Setting up …")
                    leise: true
                    groesse: Optik.klein
                }
            }
            MouseArea {
                anchors.fill: parent
                z: -1
                enabled: karte.m.installiert && !karte.gewaehlt
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: Einstellungen.setze("assistent.motor", karte.m.id)
            }
        }
    }
    Schrift {
        Layout.fillWidth: true
        visible: wurzel.meldung !== ""
        text: wurzel.meldung
        color: Optik.akzent
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
}
