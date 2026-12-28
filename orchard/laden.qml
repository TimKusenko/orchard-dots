//@ pragma UseQApplication
//@ pragma AppId orchard-laden
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.laden

// Programme holen. Argument: installiert, updates, dienste oder eine Katalogseite (b:treiber, k:spiele, liste:passt …).
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Programme holen", "Get programs")
        // Mit Katalog: seine Kategorien und die Bereiche (Treiber, Schriften, Themes, Erweiterungen, Dienste);
        // ohne Katalog die Themen der Vorschlagsliste wie bisher.
        // Installiert und Updates gleich oben, damit sie auch auf 768 Pixeln Höhe ohne Scrollen zu sehen sind.
        seiten: [{ id: "entdecken", symbol: "storefront", de: "Entdecken", en: "Discover" }, { id: "installiert", symbol: "inventory_2", de: "Installiert", en: "Installed" }, { id: "updates", symbol: "system_update_alt", de: "Updates", en: "Updates", zusatz: laden.updateZahl > 0 ? String(laden.updateZahl) : "" }].concat(laden.katalogDa ? laden.kat.kategorien.filter(k => k.anzahl > 0).map(k => ({ id: "k:" + k.id, symbol: k.symbol, de: k.de, en: k.en })) : laden.kategorieSeiten).concat(laden.katalogDa ? laden.bereichSeiten.map(b => ({ id: b.id, symbol: b.symbol, de: b.de, en: b.en })) : [{ id: "dienste", symbol: "hub", de: "Dienste & Extras", en: "Services & add-ons" }])
        Component.onCompleted: {
            if (argument === "installiert" || argument === "updates" || argument === "dienste" || /^(b|k|liste):[a-z]+$/.test(argument))
                seite = argument;
            suchfeld.feld.forceActiveFocus();
        }
        onSeiteChanged: suchfeld.text = ""
        onGerufen: arg => {
            if (arg === "installiert" || arg === "entdecken" || arg === "updates" || arg === "dienste" || /^(b|k|liste):[a-z]+$/.test(arg))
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
            onSeiteWunsch: id => fenster.seite = id
        }
    }
}
