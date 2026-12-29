import QtQuick
import qs.dienste
import qs.bausteine

// Treffer aus Kunden, Belegen, Ausgaben und Systemen.
Liste {
    id: wurzel

    property string text: ""
    property var treffer: []
    readonly property var ziele: ({
            kunde: ["kunden", "person"],
            rechnung: ["rechnungen", "receipt_long"],
            storno: ["rechnungen", "receipt_long"],
            angebot: ["angebote", "request_quote"],
            ausgabe: ["ausgaben", "shopping_bag"],
            system: ["systeme", "dns"],
            aufgabe: ["arbeit", "task_alt"]
        })

    onTextChanged: warte.restart()
    Timer {
        id: warte
        interval: 200
        onTriggered: Geschaeft.hole("suche", { text: wurzel.text }, o => {
            wurzel.treffer = o.treffer;
            wurzel.geladen = true;
        })
    }
    geladen: false
    titel: Sprache.t("Suche", "Search")
    leerSymbol: "search"
    leer: Sprache.t("Nichts gefunden.", "Nothing found.")
    model: treffer
    delegate: Zeile {
        required property var modelData
        width: ListView.view.width
        symbol: wurzel.ziele[modelData.art][1]
        titel: modelData.titel
        text: modelData.text
        wert: modelData.cent !== undefined ? Geschaeft.geld(modelData.cent) : ""
        onGewaehlt: Geschaeft.oeffne(wurzel.ziele[modelData.art][0], modelData.id)
    }
}
