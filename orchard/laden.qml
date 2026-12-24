//@ pragma UseQApplication
//@ pragma AppId orchard-laden
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.laden

// Programme holen. Argument: installiert (öffnet die Liste der installierten Pakete).
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Programme holen", "Get programs")
        seiten: [
            { id: "entdecken", symbol: "storefront", de: "Entdecken", en: "Discover" },
            { id: "installiert", symbol: "inventory_2", de: "Installiert", en: "Installed" }
        ]
        Component.onCompleted: {
            if (argument === "installiert")
                seite = argument;
            suchfeld.feld.forceActiveFocus();
        }
        onGerufen: arg => {
            if (arg === "installiert" || arg === "entdecken")
                seite = arg;
        }
        suche: seite === "entdecken"
        suchHinweis: Sprache.t("Programme suchen", "Search programs")
        Laden {
            anchors.fill: parent
            seite: fenster.seite
            suchtext: fenster.suchText
        }
    }
}
