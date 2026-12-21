import qs.dienste

// Erscheint, wenn Updates da sind oder gerade installiert werden. Ein Klick führt zur Seite „Updates".
Baustein {
    da: Aktualisierung.anzahl > 0 || Aktualisierung.laeuft
    symbol: Aktualisierung.laeuft ? "downloading" : "system_update_alt"
    symbolVoll: true
    symbolFarbe: leiste.farbig ? leiste.akzent : leiste.text
    text: Aktualisierung.laeuft ? Aktualisierung.prozent + " %" : Aktualisierung.anzahl
    mindest: wunsch
    name: Aktualisierung.laeuft ? Sprache.t("Wird aktualisiert", "Updating") : Sprache.t(Aktualisierung.anzahl === 1 ? "1 Update" : Aktualisierung.anzahl + " Updates", Aktualisierung.anzahl === 1 ? "1 update" : Aktualisierung.anzahl + " updates")
    offen: Flaechen.offen === "einstellungen" && Flaechen.seite === "aktualisierung"
    onGedrueckt: leiste.geh("einstellungen", "aktualisierung")
}
