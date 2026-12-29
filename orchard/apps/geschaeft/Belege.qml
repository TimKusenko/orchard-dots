import QtQuick
import qs.dienste
import qs.bausteine

// Angebote oder Rechnungen: Liste, Ansicht und Bearbeiten.
Item {
    id: wurzel

    required property string art // rechnung, angebot
    readonly property bool angebot: art === "angebot"
    property string modus: "liste"
    property int nr: 0
    property int fuerKunde: 0
    property var belege: []
    property bool geladen: false
    property var d: null

    function zeige(id) {
        nr = id;
        d = null;
        modus = id > 0 ? "blatt" : "liste";
        lade();
    }
    function neu(kunde) {
        nr = 0;
        d = null;
        fuerKunde = kunde;
        modus = ""; // ein offenes Formular neu aufbauen, sonst blieben die Positionen des vorigen stehen
        modus = "form";
    }
    function lade() {
        if (modus === "liste")
            Geschaeft.hole("belege", { art: art }, o => {
                wurzel.belege = o.belege;
                wurzel.geladen = true;
            });
        else if (modus === "blatt")
            Geschaeft.hole("beleg", { id: nr }, o => wurzel.d = o);
    }
    function passt(b) {
        switch (liste.wahl) {
        case "offen":
            return ["offen", "teilbezahlt", "ueberfaellig"].indexOf(b.zustand) >= 0 || b.erstatten_cent > 0;
        case "ueberfaellig":
            return b.zustand === "ueberfaellig";
        case "entwurf":
            return b.zustand === "entwurf";
        case "fertig":
            return ["bezahlt", "storniert", "storno", "angenommen", "abgelehnt", "abgelaufen"].indexOf(b.zustand) >= 0;
        }
        return true;
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: lade()
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    Liste {
        id: liste
        visible: wurzel.modus === "liste"
        titel: wurzel.angebot ? Sprache.t("Angebote", "Quotes") : Sprache.t("Rechnungen", "Invoices")
        geladen: wurzel.geladen
        leerSymbol: "receipt_long"
        leer: wurzel.belege.length > 0 ? Sprache.t("Nichts in dieser Auswahl.", "Nothing in this selection.") : wurzel.angebot ? Sprache.t("Noch keine Angebote.", "No quotes yet.") : Sprache.t("Noch keine Rechnungen.", "No invoices yet.")
        filter: wurzel.angebot ? [["alle", "Alle", "All"], ["offen", "Offen", "Open"], ["entwurf", "Entwürfe", "Drafts"], ["fertig", "Erledigt", "Done"]] : [["alle", "Alle", "All"], ["offen", "Offen", "Open"], ["ueberfaellig", "Überfällig", "Overdue"], ["entwurf", "Entwürfe", "Drafts"], ["fertig", "Erledigt", "Done"]]
        leerKnopf: wurzel.belege.length > 0 ? "" : wurzel.angebot ? Sprache.t("Erstes Angebot schreiben", "Write the first quote") : Sprache.t("Erste Rechnung schreiben", "Write the first invoice")
        onLeerGewaehlt: wurzel.neu(0)
        aktionen: Knopf {
            symbol: "add"
            text: wurzel.angebot ? Sprache.t("Neues Angebot", "New quote") : Sprache.t("Neue Rechnung", "New invoice")
            aktiv: true
            onGedrueckt: wurzel.neu(0)
        }
        model: wurzel.belege.filter(wurzel.passt)
        // Summe der gezeigten Auswahl: was man gerade sieht, zählt.
        unten: {
            const z = wurzel.belege.filter(wurzel.passt);
            const n = z.length === 1 ? Sprache.t("1 Beleg", "1 document") : Sprache.t("%1 Belege", "%1 documents").arg(z.length);
            return wurzel.angebot ? n : n + " · " + Sprache.t("offen ", "open ") + Geschaeft.geld(z.reduce((s, b) => s + b.offen_cent, 0));
        }
        delegate: Zeile {
            required property var modelData
            width: ListView.view.width
            titel: modelData.kunde
            initialen: Geschaeft.initialen(modelData.kunde)
            text: [modelData.nummer, Geschaeft.tag(modelData.datum), modelData.titel, modelData.tage_ueber ? Geschaeft.ueberfaelligSeit(modelData.tage_ueber) : "", modelData.mahnstufe > 0 ? Geschaeft.mahnName(modelData.mahnstufe) : ""].filter(t => t).join(" · ")
            zustand: modelData.zustand
            wert: Geschaeft.geld(modelData.brutto_cent)
            neben: modelData.zustand === "teilbezahlt" || (modelData.zustand === "ueberfaellig" && modelData.bezahlt_cent > 0) ? Sprache.t("offen ", "open ") + Geschaeft.geld(modelData.offen_cent) : ""
            onGewaehlt: wurzel.zeige(modelData.id)
        }
    }
    Loader {
        anchors.fill: parent
        active: wurzel.modus === "blatt" && wurzel.d !== null
        visible: active
        sourceComponent: BelegBlatt {
            d: wurzel.d
            onZurueckGewaehlt: wurzel.zeige(0)
            onBearbeiten: wurzel.modus = "form"
        }
    }
    Loader {
        anchors.fill: parent
        active: wurzel.modus === "form"
        visible: active
        sourceComponent: BelegForm {
            art: wurzel.art
            d: wurzel.d
            kunde: wurzel.fuerKunde
            onZurueckGewaehlt: wurzel.zeige(wurzel.nr)
            onGespeichert: id => wurzel.zeige(id)
        }
    }
}
