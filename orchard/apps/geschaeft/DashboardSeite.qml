import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam as Gemeinsam

// Bestehende Dashboards an einem Ort: Web-Adressen als eigenes Fenster, Grafana, Statusseiten, Finanzen.
// dienst: Geschaeft oder Infra (für Meldungen und Rückfragen); arten: welche Arten diese Seite zeigt.
Item {
    id: wurzel

    property var dienst: Geschaeft
    property var arten: ["web", "grafana", "uptime", "finanz"]
    property string modus: "liste" // liste, form
    property var bearbeitet: null
    readonly property var gezeigt: Dashboards.liste.filter(d => wurzel.arten.indexOf(d.art) >= 0)
    readonly property bool sichtbar: visible && modus === "liste"

    function zeige(nr) {
        modus = "liste";
    }
    function neu() {
        bearbeitet = { art: arten[0] };
        modus = "form";
    }
    function oeffne(d, link) {
        Dashboards.tue("oeffnen", { id: d.id, link: link }, () => {}, t => wurzel.dienst.melde(t, false));
    }
    onVisibleChanged: if (visible)
        Dashboards.lade()
    Component.onCompleted: Dashboards.lade()

    Blatt {
        visible: wurzel.modus === "liste"
        titel: Sprache.t("Dashboards", "Dashboards")
        aktionen: Knopf {
            symbol: "add"
            text: Sprache.t("Dashboard anbinden", "Connect dashboard")
            aktiv: true
            onGedrueckt: wurzel.neu()
        }

        // Zwei Spalten, die unabhängig wachsen: Eine hohe Karte lässt keine Lücke neben sich.
        RowLayout {
            id: spalten
            readonly property int anzahl: width > 780 ? 2 : 1
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: spalten.anzahl
                ColumnLayout {
                    id: spalte
                    required property int index
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredWidth: 1
                    spacing: 12
                    Repeater {
                        model: wurzel.gezeigt.filter((d, i) => i % spalten.anzahl === spalte.index)
                        DashboardKarte {
                            required property var modelData
                            d: modelData
                            dienst: wurzel.dienst
                            sichtbar: wurzel.sichtbar
                            onBearbeiten: {
                                wurzel.bearbeitet = modelData;
                                wurzel.modus = "form";
                            }
                            onOeffnen: link => wurzel.oeffne(modelData, link)
                        }
                    }
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.gezeigt.length > 0 && Dashboards.browser === "" && wurzel.gezeigt.some(d => d.art === "web")
            text: Sprache.t("Für eigene Fenster fehlt ein Browser. Installieren: sudo pacman -S chromium", "A browser is missing for own windows. Install one: sudo pacman -S chromium")
            color: Optik.warnung
            wrapMode: Text.Wrap
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.gezeigt.length > 0
            text: Sprache.t("Abgefragt wird nur, solange diese Seite offen ist. Alles bleibt lesend: Orchard ändert nichts an deinen Diensten.", "Figures are only fetched while this page is open. Everything is read-only: Orchard changes nothing on your services.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
    }
    Gemeinsam.Leer {
        anchors.centerIn: parent
        visible: wurzel.modus === "liste" && Dashboards.geladen && wurzel.gezeigt.length === 0
        symbol: "dashboard"
        titel: Sprache.t("Noch keine Dashboards", "No dashboards yet")
        text: Sprache.t("Binde Grafana, eine Uptime-Kuma-Statusseite, dein Rechnungsprogramm oder jede Web-Adresse an. Web-Adressen öffnen als eigenes Fenster mit Symbol im Dock.", "Connect Grafana, an Uptime Kuma status page, your invoicing app or any web address. Web addresses open as their own window with an icon in the dock.")
        knopf: Sprache.t("Dashboard anbinden", "Connect dashboard")
        knopfSymbol: "add"
        onGedrueckt: wurzel.neu()
    }

    Loader {
        anchors.fill: parent
        active: wurzel.modus === "form"
        sourceComponent: DashboardForm {
            d: wurzel.bearbeitet ?? ({})
            arten: wurzel.arten
            dienst: wurzel.dienst
            onFertig: {
                wurzel.modus = "liste";
                Dashboards.lade();
            }
        }
    }
}
