import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Alle eingetragenen Geräte auf einen Blick.
Item {
    id: wurzel

    property bool spaeter: false // Einrichtung aufgeschoben: Seitenleiste zeigen, Leerzustand statt Karte
    readonly property bool richtetEin: Infra.bereit && Infra.eingerichtet.length === 0 && !spaeter
    readonly property int schlecht: Infra.geraete.filter(g => g.bereit === false || (g.warnungen ?? []).length > 0).length
    function neu(art, vorlage) {
        spaeter = true;
        form.oeffne(null, art, vorlage);
    }
    function zeige(id) {
        if (Infra.geraete.some(g => g.id === id))
            einzelheiten.oeffne(id);
    }

    Kopf {
        id: kopf
        x: 24
        y: 0
        visible: !Infra.bereit || Infra.eingerichtet.length > 0
        width: parent.width - 48
        titel: Sprache.t("Geräte", "Devices")
        zusatz: Infra.prueft ? Sprache.t("Wird geprüft …", "Checking …") : Infra.eingerichtet.length === 0 ? "" : (wurzel.schlecht === 0 ? Sprache.t("Alles in Ordnung", "All good") : wurzel.schlecht + Sprache.t(wurzel.schlecht === 1 ? " Gerät braucht Aufmerksamkeit" : " Geräte brauchen Aufmerksamkeit", wurzel.schlecht === 1 ? " device needs attention" : " devices need attention")) + Sprache.t(" · geprüft ", " · checked ") + Infra.vor(Infra.zeit)
        Knopf {
            visible: Infra.eingerichtet.length > 0
            enabled: !Infra.prueft
            symbol: "refresh"
            text: Sprache.t("Jetzt prüfen", "Check now")
            onGedrueckt: Infra.pruefe()
        }
        Knopf {
            symbol: "add"
            text: Sprache.t("Gerät", "Device")
            aktiv: true
            onGedrueckt: form.oeffne(null)
        }
    }
    GridView {
        id: gitter
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 16
            leftMargin: 24
            rightMargin: 12
        }
        readonly property int spalten: Math.max(1, Math.floor(width / 250))
        cellWidth: Math.floor(width / spalten)
        cellHeight: 182 + Math.max(0, Optik.gross - 13) * 8
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        // Nur die Kennungen als Modell: Neue Werte ändern die Karten, ohne sie neu zu bauen.
        model: Infra.bereit ? Infra.eingerichtet.length : 0
        delegate: GeraetKarte {
            required property int index
            width: gitter.cellWidth
            height: gitter.cellHeight
            g: Infra.geraete[index] ?? ({})
            onGewaehlt: einzelheiten.oeffne(g.id)
        }
    }
    // Zweiter Schritt der Einrichtung: noch kein Gerät, also eine Art wählen. Das Formular ist der dritte.
    Schritt {
        anchors.fill: parent
        visible: wurzel.richtetEin
        breite: 660
        neben: Sprache.t("Später", "Later")
        onNebenGewaehlt: wurzel.spaeter = true
        nummer: 2
        von: 3
        symbol: "add_circle"
        frage: Sprache.t("Was soll ich im Blick behalten?", "What should I keep an eye on?")
        text: Sprache.t("Fang am besten mit deinem Router an: „Ping“ und seine Adresse genügen.", "Best start with your router: “Ping” and its address are enough.")
        Grid {
            id: arten
            width: parent.width
            columns: width > 560 ? 2 : 1
            spacing: 10
            Repeater {
                model: Infra.arten
                WahlKarte {
                    required property var modelData
                    width: (arten.width - (arten.columns - 1) * arten.spacing) / arten.columns
                    symbol: modelData.symbol
                    titel: Sprache.t(modelData.de, modelData.en)
                    text: Sprache.t(modelData.kde ?? "", modelData.ken ?? "")
                    marke: modelData.id === "ping" ? Sprache.t("Zum Anfang", "To start") : ""
                    markenFarbe: Optik.gut
                    onGedrueckt: form.oeffne(null, modelData.id)
                }
            }
        }
    }
    Leer {
        anchors.centerIn: parent
        visible: Infra.bereit && Infra.eingerichtet.length === 0 && wurzel.spaeter
        symbol: "dns"
        titel: Sprache.t("Noch keine Geräte", "No devices yet")
        text: Sprache.t("Trag deinen Router, einen Server oder eine Steckdose ein. Geprüft wird nur, was du selbst einträgst.", "Add your router, a server or a smart plug. Only what you add yourself is checked.")
        knopf: Sprache.t("Gerät hinzufügen", "Add a device")
        knopfSymbol: "add"
        onGedrueckt: wurzel.spaeter = false
    }
    Einzelheiten {
        id: einzelheiten
        onAendern: g => form.oeffne(g)
    }
    GeraetForm {
        id: form
    }
}
