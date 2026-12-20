import QtQuick
import qs.bausteine
import qs.dienste

// Öffnet eine Fläche: Programme, Suche, Einstellungen …
Baustein {
    id: wurzel
    symbol: teil.id === "menue" ? "" : teil.symbol
    Logo {
        visible: teil.id === "menue"
        anchors.centerIn: parent
        groesse: wurzel.symbolGroesse
        farbe: wurzel.symbolFarbe
        blatt: wurzel.leiste.farbig ? wurzel.leiste.akzent : wurzel.symbolFarbe
    }
    da: !teil.braucht || Einstellungen.wert(teil.braucht, teil.id !== "assistent")
    onGedrueckt: leiste.geh(teil.flaeche)
}
