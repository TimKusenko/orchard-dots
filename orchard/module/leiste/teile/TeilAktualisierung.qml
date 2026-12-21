import qs.dienste

// Erscheint nur, wenn Updates da sind. Ein Klick führt zur Seite „Updates".
Baustein {
    da: Aktualisierung.anzahl > 0
    symbol: "system_update_alt"
    symbolVoll: true
    symbolFarbe: leiste.farbig ? leiste.akzent : leiste.text
    text: Aktualisierung.anzahl
    mindest: wunsch
    name: Sprache.t(Aktualisierung.anzahl === 1 ? "1 Update" : Aktualisierung.anzahl + " Updates", Aktualisierung.anzahl === 1 ? "1 update" : Aktualisierung.anzahl + " updates")
    offen: Flaechen.offen === "einstellungen" && Flaechen.seite === "aktualisierung"
    onGedrueckt: leiste.geh("einstellungen", "aktualisierung")
}
