import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Alle eingetragenen Geräte auf einen Blick: oben die Lage mit Filtern, darunter die Karten, nach Gruppen geordnet.
Item {
    id: wurzel

    property bool spaeter: false // Einrichtung aufgeschoben: Seitenleiste zeigen, Leerzustand statt Karte
    property string suchText: "" // aus der Suche der Werkzeugleiste
    property string filter: "alle" // alle, probleme, gut, pause
    readonly property bool richtetEin: Infra.bereit && Infra.eingerichtet.length === 0 && !spaeter
    readonly property var zaehler: {
        const z = { gut: 0, weg: 0, warnung: 0, pause: 0, neu: 0 };
        for (const g of Infra.geraete)
            z[Infra.lage(g)]++;
        return z;
    }
    readonly property int schlecht: zaehler.weg + zaehler.warnung
    readonly property bool gruppieren: Einstellungen.wert("infrastruktur.gruppieren", true) !== false
    readonly property string sortierung: Einstellungen.wert("infrastruktur.sortierung", "zustand")
    // [{ name, ids }] – nur neu gesetzt, wenn sich Reihenfolge oder Auswahl wirklich ändern.
    // So bauen neue Messwerte die Karten nicht neu, sie ändern nur ihren Inhalt.
    property var gruppen: []
    property string _gruppenSchluessel: ""

    function neu(art, vorlage) {
        spaeter = true;
        wurzel.formular(null, art, vorlage);
    }
    function zeige(id) {
        if (Infra.nachId[id] !== undefined)
            wurzel.einzeln(id);
    }
    function einzeln(id) {
        einzelheiten.active = true;
        einzelheiten.item.oeffne(id);
    }
    function formular(g, art, vorlage) {
        form.active = true;
        form.item.oeffne(g, art, vorlage);
    }
    function passt(g) {
        const l = Infra.lage(g);
        if (filter === "probleme" && l !== "weg" && l !== "warnung")
            return false;
        if (filter === "gut" && l !== "gut")
            return false;
        if (filter === "pause" && l !== "pause")
            return false;
        const s = suchText.trim().toLowerCase();
        return s === "" || s.split(/\s+/).every(w => [g.name, Infra.adresse(g), g.gruppe ?? "", Sprache.t(Infra.art(g.art).de, Infra.art(g.art).en)].join(" ").toLowerCase().indexOf(w) >= 0);
    }
    function ordne() {
        const rang = { weg: 0, warnung: 1, neu: 2, gut: 3, pause: 4 };
        const l = Infra.geraete.filter(g => passt(g));
        if (sortierung === "name")
            l.sort((a, b) => a.name.localeCompare(b.name));
        else if (sortierung === "zustand")
            l.sort((a, b) => rang[Infra.lage(a)] - rang[Infra.lage(b)] || a.name.localeCompare(b.name));
        const g = [];
        for (const x of l) {
            const name = gruppieren ? (x.gruppe ?? "").trim() : "";
            let e = g.find(y => y.name === name);
            if (!e)
                g.push(e = { name: name, ids: [] });
            e.ids.push(x.id);
        }
        // Benannte Gruppen alphabetisch, „Ohne Gruppe" ans Ende.
        g.sort((a, b) => (a.name === "") - (b.name === "") || a.name.localeCompare(b.name));
        const schluessel = JSON.stringify(g);
        if (schluessel !== _gruppenSchluessel) {
            _gruppenSchluessel = schluessel;
            gruppen = g;
        }
    }
    onSuchTextChanged: ordne()
    onFilterChanged: ordne()
    onGruppierenChanged: ordne()
    onSortierungChanged: ordne()
    Connections {
        target: Infra
        function onGeraeteChanged() {
            wurzel.ordne();
        }
    }
    Component.onCompleted: ordne()

    // ---- Lage oben ----
    ColumnLayout {
        id: kopf
        x: 24
        y: 4
        width: parent.width - 48
        visible: Infra.bereit && Infra.eingerichtet.length > 0
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 44
                Layout.preferredHeight: 44
                radius: 22
                color: Qt.alpha(wurzel.zaehler.weg > 0 ? Optik.warnung : wurzel.zaehler.warnung > 0 ? Optik.vorsicht : Optik.gut, 0.16)
                Symbol {
                    anchors.centerIn: parent
                    name: Infra.prueft ? "sync" : wurzel.zaehler.weg > 0 ? "error" : wurzel.zaehler.warnung > 0 ? "warning" : "check_circle"
                    // 22 und ohne Füllung: dieselbe Symbol-Schriftlage wie die Karten, kein weiterer Schriftsatz im Speicher.
                    groesse: 22
                    color: wurzel.zaehler.weg > 0 ? Optik.warnung : wurzel.zaehler.warnung > 0 ? Optik.vorsicht : Optik.gut
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Schrift {
                    Layout.fillWidth: true
                    stufe: "titel"
                    text: wurzel.zaehler.weg > 0 ? wurzel.zaehler.weg + Sprache.t(wurzel.zaehler.weg === 1 ? " Gerät ausgefallen" : " Geräte ausgefallen", wurzel.zaehler.weg === 1 ? " device down" : " devices down") : wurzel.zaehler.warnung > 0 ? wurzel.zaehler.warnung + Sprache.t(wurzel.zaehler.warnung === 1 ? " Gerät braucht Aufmerksamkeit" : " Geräte brauchen Aufmerksamkeit", wurzel.zaehler.warnung === 1 ? " device needs attention" : " devices need attention") : wurzel.zaehler.neu === Infra.geraete.length ? Sprache.t("Noch nicht geprüft", "Not checked yet") : Sprache.t("Alles in Ordnung", "All systems up")
                }
                Schrift {
                    Layout.fillWidth: true
                    stufe: "klein"
                    text: Infra.prueft ? Sprache.t("Wird geprüft …", "Checking …") : Infra.eingerichtet.length + Sprache.t(Infra.eingerichtet.length === 1 ? " Gerät" : " Geräte", Infra.eingerichtet.length === 1 ? " device" : " devices") + Sprache.t(" · geprüft ", " · checked ") + Infra.vor(Infra.zeit) + (Einstellungen.wert("infrastruktur.waechter", true) ? Sprache.t(" · im Hintergrund alle ", " · in the background every ") + Einstellungen.wert("infrastruktur.minuten", 5) + " min" : "")
                }
            }
            Knopf {
                enabled: !Infra.prueft
                symbol: "refresh"
                text: Sprache.t("Jetzt prüfen", "Check now")
                onGedrueckt: Infra.pruefe()
            }
            Knopf {
                symbol: "add"
                text: Sprache.t("Gerät", "Device")
                aktiv: true
                onGedrueckt: wurzel.formular(null)
            }
        }
        Segmente {
            werte: [["alle", "Alle " + Infra.geraete.length, "All " + Infra.geraete.length], ["probleme", "Probleme " + wurzel.schlecht, "Problems " + wurzel.schlecht], ["gut", "In Ordnung " + wurzel.zaehler.gut, "Up " + wurzel.zaehler.gut]].concat(wurzel.zaehler.pause > 0 || wurzel.filter === "pause" ? [["pause", "Pausiert " + wurzel.zaehler.pause, "Paused " + wurzel.zaehler.pause]] : [])
            wert: wurzel.filter
            onGewaehlt: id => wurzel.filter = id
        }
    }

    // ---- Karten ----
    Flickable {
        id: flaeche
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 14
            leftMargin: 24
            rightMargin: 12
        }
        visible: kopf.visible
        readonly property int spalten: Math.max(1, Math.floor(width / 250))
        readonly property int zelleBreite: Math.floor(width / spalten)
        readonly property int zelleHoehe: 180 + Math.max(0, Optik.gross - 13) * 9
        readonly property bool mitKoepfen: wurzel.gruppen.length > 1 || (wurzel.gruppen.length === 1 && wurzel.gruppen[0].name !== "")
        clip: true
        contentHeight: spalte.implicitHeight + 12
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        // Kleine Gruppen stehen nebeneinander: Jede ist so breit wie ihre Karten, die Gruppen fließen wie Wörter.
        Flow {
            id: spalte
            width: flaeche.width
            spacing: 0
            Repeater {
                model: wurzel.gruppen
                Column {
                    id: gruppe
                    required property var modelData
                    width: Math.min(modelData.ids.length, flaeche.spalten) * flaeche.zelleBreite
                    spacing: 6
                    Schrift {
                        visible: flaeche.mitKoepfen
                        width: parent.width - 12
                        height: 24
                        stufe: "abschnitt"
                        text: (gruppe.modelData.name !== "" ? gruppe.modelData.name : Sprache.t("Ohne Gruppe", "No group")) + "  ·  " + gruppe.modelData.ids.length
                    }
                    Flow {
                        width: parent.width
                        Repeater {
                            model: gruppe.modelData.ids
                            GeraetKarte {
                                required property var modelData
                                width: flaeche.zelleBreite
                                height: flaeche.zelleHoehe
                                g: Infra.nachId[modelData] ?? ({})
                                onGewaehlt: wurzel.einzeln(modelData)
                            }
                        }
                    }
                }
            }
        }
    }
    Leer {
        anchors.centerIn: flaeche
        visible: kopf.visible && wurzel.gruppen.length === 0
        symbol: wurzel.suchText !== "" ? "search_off" : "check_circle"
        titel: wurzel.suchText !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : wurzel.filter === "probleme" ? Sprache.t("Keine Probleme", "No problems") : Sprache.t("Keine Geräte hier", "No devices here")
        text: wurzel.suchText !== "" ? Sprache.t("Kein Gerät passt zu „", "No device matches “") + wurzel.suchText + Sprache.t("“.", "”.") : wurzel.filter === "probleme" ? Sprache.t("Alle Geräte antworten und haben keine Warnungen.", "All devices answer and have no warnings.") : ""
        knopf: Sprache.t("Alle zeigen", "Show all")
        onGedrueckt: wurzel.filter = "alle"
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
                    onGedrueckt: wurzel.formular(null, modelData.id)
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
    // Einzelheiten und Formular entstehen erst beim ersten Öffnen: Beim Start kosten sie keinen Speicher.
    Loader {
        id: einzelheiten
        anchors.fill: parent
        z: 40
        active: false
        sourceComponent: Einzelheiten {
            onAendern: g => wurzel.formular(g)
        }
    }
    Loader {
        id: form
        anchors.fill: parent
        z: 41
        active: false
        sourceComponent: GeraetForm {}
    }
}
