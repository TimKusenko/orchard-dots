import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Ein angebundenes Dashboard als Karte. Fragt nur, solange die Karte zu sehen ist, und dann
// höchstens alle paar Minuten (Einstellungen → Geschäft).
Karte {
    id: wurzel

    property var d: ({})
    property bool sichtbar: false
    property var dienst: null
    readonly property var daten: _daten
    property var _daten: null
    property string fehler: ""
    property bool laedt: false
    property double _zuletzt: 0
    readonly property int minuten: Math.max(1, Einstellungen.wert("geschaeft.dashboardMinuten", 5))
    signal bearbeiten
    signal oeffnen(string link)

    function hole(sofort) {
        if (d.art === "web" || !d.id)
            return;
        if (!sofort && Date.now() - _zuletzt < 30000)
            return;
        _zuletzt = Date.now();
        laedt = true;
        ruf.rufe(Dashboards.befehl("abfragen"), JSON.stringify({ id: d.id }));
    }
    onSichtbarChanged: if (sichtbar)
        hole(false)
    onDChanged: {
        _daten = null;
        fehler = "";
        if (sichtbar)
            hole(true);
    }
    Component.onCompleted: if (sichtbar)
        hole(true)
    Timer {
        running: wurzel.sichtbar && wurzel.d.art !== "web"
        repeat: true
        interval: wurzel.minuten * 60000
        onTriggered: wurzel.hole(true)
    }
    Ruf {
        id: ruf
        onZeile: o => {
            wurzel._daten = o;
            wurzel.fehler = "";
        }
        onFertig: (code, text) => {
            wurzel.laedt = false;
            if (code !== 0)
                wurzel.fehler = text !== "" ? text : Sprache.t("Keine Antwort.", "No answer.");
        }
    }

    Layout.fillWidth: true
    implicitHeight: spalte.implicitHeight + 28

    ColumnLayout {
        id: spalte
        x: 16
        y: 14
        width: parent.width - 32
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 38
                Layout.preferredHeight: 38
                radius: Math.min(12, Optik.kartenRundung * 0.6)
                color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.22 : 0.14)
                Symbol {
                    anchors.centerIn: parent
                    name: Dashboards.symbol(wurzel.d.art)
                    groesse: 21
                    color: Optik.akzent
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Schrift {
                    Layout.fillWidth: true
                    text: wurzel.d.name ?? ""
                    font.weight: Font.DemiBold
                }
                Schrift {
                    Layout.fillWidth: true
                    text: Dashboards.artName(wurzel.d) + " · " + Dashboards.rechner(wurzel.d.adresse)
                    leise: true
                    groesse: Optik.klein
                }
            }
            Knopf {
                visible: wurzel.d.art !== "web" && !wurzel.laedt
                flach: true
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu laden", "Reload")
                onGedrueckt: wurzel.hole(true)
            }
            Knopf {
                flach: true
                symbol: "edit"
                Accessible.name: Sprache.t("Bearbeiten", "Edit")
                onGedrueckt: wurzel.bearbeiten()
            }
            Knopf {
                symbol: "open_in_new"
                text: wurzel.width > 420 ? Sprache.t("Öffnen", "Open") : ""
                aktiv: wurzel.d.art === "web"
                Accessible.name: Sprache.t("Als eigenes Fenster öffnen", "Open as its own window")
                onGedrueckt: wurzel.oeffnen(wurzel.daten?.link ?? "")
            }
        }

        // Fehler und Laden
        RowLayout {
            Layout.fillWidth: true
            visible: wurzel.fehler !== ""
            spacing: 8
            Symbol {
                name: "error"
                color: Optik.warnung
            }
            Schrift {
                Layout.fillWidth: true
                text: wurzel.fehler
                color: Optik.warnung
                wrapMode: Text.Wrap
            }
        }
        Schrift {
            visible: wurzel.laedt && wurzel.daten === null && wurzel.fehler === ""
            text: Sprache.t("Lädt …", "Loading …")
            leise: true
        }

        // Web-Adresse
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.d.art === "web"
            text: wurzel.d.dock ? Sprache.t("Öffnet als eigenes Fenster und steht im Dock und in der Programmliste.", "Opens as its own window and appears in the dock and app list.") : Sprache.t("Öffnet als eigenes Fenster ohne Browser-Leisten.", "Opens as its own window without browser bars.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }

        // Finanzen: eine große Zahl
        ColumnLayout {
            visible: wurzel.d.art === "finanz" && wurzel.daten !== null
            spacing: 2
            Schrift {
                text: wurzel.daten ? Dashboards.zahl(wurzel.daten.wert, wurzel.daten.einheit) : ""
                groesse: Optik.gross + 13
                font.weight: Font.DemiBold
                font.features: ({ tnum: 1 })
                color: (wurzel.daten?.wert ?? 0) < 0 ? Optik.warnung : Optik.text
            }
            Schrift {
                text: Dashboards.kennzahlName(wurzel.d) + (wurzel.daten?.anzahl !== undefined ? " · " + (wurzel.daten.anzahl === 1 ? Sprache.t("1 Rechnung", "1 invoice") : Sprache.t("%1 Rechnungen", "%1 invoices").arg(wurzel.daten.anzahl)) : "")
                leise: true
                groesse: Optik.klein
            }
        }

        // Grafana: Kennzahlen der Panels als kleine Kacheln
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.d.art === "grafana" && wurzel.daten !== null && !wurzel.d.uid
            text: Sprache.t("Wähle unter „Bearbeiten“ ein Dashboard aus, dessen Kennzahlen hier stehen sollen.", "Choose a dashboard under “Edit” whose figures should appear here.")
            leise: true
            wrapMode: Text.Wrap
        }
        GridLayout {
            Layout.fillWidth: true
            visible: wurzel.d.art === "grafana" && (wurzel.daten?.panels?.length ?? 0) > 0
            columns: Math.max(1, Math.floor(width / 150))
            columnSpacing: 8
            rowSpacing: 8
            uniformCellWidths: true
            Repeater {
                model: wurzel.d.art === "grafana" ? (wurzel.daten?.panels ?? []) : []
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 62
                    radius: Math.max(8, Optik.kartenRundung - 6)
                    color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.035)
                    Column {
                        x: 12
                        y: 9
                        width: parent.width - 24
                        spacing: 2
                        Schrift {
                            width: parent.width
                            text: modelData.titel
                            leise: true
                            groesse: Optik.klein
                        }
                        Schrift {
                            width: parent.width
                            text: modelData.wert === null ? "–" : Dashboards.zahl(modelData.wert, modelData.einheit, modelData.stellen)
                            groesse: Optik.gross + 5
                            font.weight: Font.DemiBold
                            font.features: ({ tnum: 1 })
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Optik.klein
                        }
                    }
                }
            }
        }
        RowLayout {
            visible: wurzel.d.art === "grafana" && wurzel.daten?.alarme !== null && wurzel.daten?.alarme !== undefined
            spacing: 6
            Symbol {
                name: (wurzel.daten?.alarme ?? 0) > 0 ? "notifications_active" : "check_circle"
                color: (wurzel.daten?.alarme ?? 0) > 0 ? Optik.warnung : Optik.gut
            }
            Schrift {
                text: (wurzel.daten?.alarme ?? 0) === 0 ? Sprache.t("Keine Alarme", "No alerts") : wurzel.daten.alarme === 1 ? Sprache.t("1 Alarm aktiv", "1 alert firing") : Sprache.t("%1 Alarme aktiv", "%1 alerts firing").arg(wurzel.daten.alarme)
                color: (wurzel.daten?.alarme ?? 0) > 0 ? Optik.warnung : Optik.text
            }
        }

        // Uptime Kuma: Zusammenfassung und je Dienst eine Zeile
        RowLayout {
            visible: wurzel.d.art === "uptime" && wurzel.daten !== null
            spacing: 6
            Symbol {
                name: (wurzel.daten?.runter ?? 0) > 0 ? "error" : "check_circle"
                voll: true
                color: (wurzel.daten?.runter ?? 0) > 0 ? Optik.warnung : Optik.gut
            }
            Schrift {
                text: Sprache.t("%1 von %2 erreichbar", "%1 of %2 up").arg(wurzel.daten?.hoch ?? 0).arg(wurzel.daten?.monitore?.length ?? 0)
                font.weight: Font.DemiBold
            }
        }
        Repeater {
            model: wurzel.d.art === "uptime" ? (wurzel.daten?.monitore ?? []).slice(0, 12) : []
            RowLayout {
                required property var modelData
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    Layout.preferredWidth: 9
                    Layout.preferredHeight: 9
                    radius: 5
                    color: Dashboards.zustandFarbe(modelData.zustand)
                }
                Schrift {
                    Layout.fillWidth: true
                    text: modelData.name + (modelData.zustand === "runter" && modelData.meldung !== "" ? " – " + modelData.meldung : "")
                    color: modelData.zustand === "runter" ? Optik.warnung : Optik.text
                }
                Schrift {
                    visible: modelData.ping !== null && modelData.zustand === "hoch"
                    text: (modelData.ping ?? 0) + " ms"
                    leise: true
                    groesse: Optik.klein
                }
                Schrift {
                    Layout.preferredWidth: 64
                    horizontalAlignment: Text.AlignRight
                    text: modelData.anteil === null ? Dashboards.zustandName(modelData.zustand) : modelData.anteil.toLocaleString(Sprache.gebiet, "f", modelData.anteil >= 99.995 ? 0 : 2) + " %"
                    leise: true
                    groesse: Optik.klein
                    font.features: ({ tnum: 1 })
                }
            }
        }
    }
}
