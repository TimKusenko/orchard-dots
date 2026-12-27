//@ pragma UseQApplication
//@ pragma AppId orchard-laden
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.laden

// Programme holen. Argument: installiert, updates oder dienste (öffnet diese Seite).
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Programme holen", "Get programs")
        seiten: [{ id: "entdecken", symbol: "storefront", de: "Entdecken", en: "Discover" }].concat(laden.kategorieSeiten).concat([
                { id: "dienste", symbol: "extension", de: "Dienste & Extras", en: "Services & add-ons" },
                { id: "installiert", symbol: "inventory_2", de: "Installiert", en: "Installed" },
                { id: "updates", symbol: "system_update_alt", de: "Updates", en: "Updates" }
            ])
        Component.onCompleted: {
            if (argument === "installiert" || argument === "updates" || argument === "dienste")
                seite = argument;
            suchfeld.feld.forceActiveFocus();
        }
        onSeiteChanged: suchfeld.text = ""
        onGerufen: arg => {
            if (arg === "installiert" || arg === "entdecken" || arg === "updates" || arg === "dienste")
                seite = arg;
        }
        suche: seite !== "updates"
        suchHinweis: seite === "installiert" ? Sprache.t("Installierte durchsuchen", "Search installed") : Sprache.t("Programme suchen", "Search programs")
        aktionen: Knopf {
            visible: fenster.seite === "updates"
            flach: true
            symbol: "refresh"
            enabled: !laden.updatesSucht
            onGedrueckt: laden.sucheUpdates()
        }
        Laden {
            id: laden
            anchors.fill: parent
            seite: fenster.seite
            suchtext: fenster.suchText
        }
    }
}
