import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

// Seitenleiste: eigene Ordner, Lesezeichen, Geräte, Netzwerk (Server, Funde im Netz), Cloud, Papierkorb.
// Sieht aus wie die Seitenleiste aller Programme (LeistenGrund, LeistenZeile).
Item {
    id: wurzel

    property real schirmB: 1040 // Fenstergröße, für den Bildausschnitt des Glases
    property real schirmH: 680
    property string pfad: ""
    property int tiefe: 0 // Platz oben für die Fensterknöpfe
    property var abschnitte: ({})
    property string beschaeftigt: "" // Gerät, das gerade ein- oder ausgehängt wird
    signal gehe(string pfad)
    signal menue(var ort, real x, real y)
    signal abgelegt(var daten, string ziel, real x, real y)
    signal meldung(string text, bool schlimm)
    signal verbinde(var server) // null: leeres Blatt „Mit Server verbinden“
    signal wolke // Blatt „Cloud verbinden“

    LeistenGrund {
        anchors.fill: parent
        ortX: wurzel.x
        ortY: wurzel.y
        schirmB: wurzel.schirmB
        schirmH: wurzel.schirmH
    }

    readonly property var zeilen: {
        const l = [];
        const dazu = (kopf, orte) => {
            if (orte.length === 0)
                return;
            if (kopf !== "")
                l.push({ kopf: kopf });
            for (const o of orte)
                l.push(o);
        };
        // Wie gewohnt: Favoriten (eigene Ordner und selbst gemerkte), Laufwerke, Netzwerk, zuletzt der Papierkorb.
        dazu(Sprache.t("Favoriten", "Favourites"), [{ symbol: "schedule", de: "Zuletzt benutzt", en: "Recents", pfad: "zuletzt:" }].concat(abschnitte.persoenlich ?? []).map(o => ({ art: "ordner", symbol: o.symbol, name: Sprache.t(o.de, o.en), pfad: o.pfad })).concat((abschnitte.lesezeichen ?? []).map(o => ({ art: "lesezeichen", symbol: "folder_special", name: Pfad.zeige(o.name), pfad: o.pfad }))));
        dazu(Sprache.t("Laufwerke", "Drives"), [{ art: "ordner", symbol: "computer", name: Sprache.t("Dieser Computer", "This computer"), pfad: "/" }].concat((abschnitte.geraete ?? []).map(o => ({ art: "geraet", symbol: o.wechsel ? "usb" : "hard_drive", name: Pfad.zeige(o.name) || Pfad.groesse(o.groesse, Sprache.gebiet), pfad: o.pfad, geraet: o.geraet }))));
        // Netzwerk: Netzordner der Infrastruktur-App, gemerkte und verbundene Server, Funde im Netz, „Mit Server verbinden“.
        const server = abschnitte.server ?? [];
        const bekannt = server.map(o => (o.url ?? "").replace(/^[a-z]+:\/\/([^@\/]*@)?/, "").split("/")[0]);
        const gefunden = (abschnitte.gefunden ?? []).filter(o => bekannt.indexOf(o.url.replace(/^[a-z]+:\/\//, "").split("/")[0]) < 0);
        dazu(Sprache.t("Netzwerk", "Network"), (abschnitte.netz ?? []).map(o => ({ art: "netz", symbol: "lan", name: Pfad.zeige(o.name), pfad: o.pfad }))
            .concat(server.map(o => ({ art: "server", symbol: o.verbunden ? "dns" : "cloud_off", name: o.name, pfad: o.pfad, verbunden: o.verbunden, gemerkt: o.gemerkt, id: o.id ?? "", url: o.url ?? "", benutzer: o.benutzer ?? "" })))
            .concat(gefunden.map(o => ({ art: "gefunden", symbol: o.art === "smb" ? "storage" : "computer", name: o.name, zusatz: o.art.toUpperCase(), pfad: "", url: o.url })))
            .concat(sucheHinweis === "dienst" ? [{ art: "suche-an", symbol: "travel_explore", name: Sprache.t("Im Netz suchen …", "Search the network …"), pfad: "" }] : [])
            .concat([{ art: "verbinden", symbol: "add_link", name: Sprache.t("Mit Server verbinden …", "Connect to server …"), pfad: "" }]));
        dazu(Sprache.t("Cloud", "Cloud"), (abschnitte.wolken ?? []).map(o => ({ art: "wolke", symbol: o.verbunden ? "cloud_done" : "cloud_off", name: o.name, pfad: o.verbunden ? o.pfad : "", ziel: o.pfad, verbunden: o.verbunden, id: o.id }))
            .concat([{ art: "wolke-neu", symbol: "add", name: Sprache.t("Cloud verbinden …", "Connect cloud …"), pfad: "" }]));
        dazu(Sprache.t("Markierungen", "Tags"), (abschnitte.tags ?? []).map(o => ({ art: "tag", symbol: "circle", farbe: o.farbe, name: Sprache.t(Farbe.de(o.farbe), Farbe.en(o.farbe)), zusatz: String(o.anzahl), pfad: "markiert:" + o.farbe })));
        return l;
    }
    // Der Papierkorb steht fest unten (immer sichtbar, auch auf kleinen Bildschirmen) und zeigt, wie viel darin liegt.
    readonly property int imPapierkorb: (abschnitte.papierkorb ?? [{}])[0]?.anzahl ?? 0
    readonly property var papierkorbZeile: ({ art: "papierkorb", symbol: "delete", name: Sprache.t("Papierkorb", "Trash"), zusatz: imPapierkorb > 0 ? String(imPapierkorb) : "", pfad: "papierkorb:" })
    // Die tiefste passende Zeile leuchtet; der persönliche Ordner nur, wenn er selbst offen ist.
    readonly property string hier: pfad === "papierkorb:" ? pfad : zeilen.reduce((b, z) => z.pfad && (z.pfad === pfad || z.symbol !== "home" && z.pfad !== "/" && Pfad.in_(pfad, z.pfad)) && z.pfad.length > b.length ? z.pfad : b, "")

    property double _gelesen: 0
    property double _gesucht: 0
    property string sucheHinweis: ""
    function lies() {
        _gelesen = Date.now();
        orte.rufe(["orchard-dateien", "orte", "-"], "{}");
        netz.rufe(["orchard-verbinden", "liste", "-"], "{}");
        // Im Netz suchen kostet ein paar Sekunden Funkverkehr: höchstens einmal pro Minute.
        if (Date.now() - _gesucht > 60000) {
            _gesucht = Date.now();
            suche.rufe(["orchard-verbinden", "suche", "-"], "{}");
        }
    }
    function trenne(o) {
        if (beschaeftigt !== "")
            return;
        beschaeftigt = o.pfad || o.ziel || o.id;
        if (Pfad.in_(pfad, o.pfad || o.ziel || "/nie"))
            gehe(Quickshell.env("HOME"));
        if (o.art === "wolke")
            trenner.rufe(["orchard-verbinden", "wolke-trenne", "-"], Pfad.json({ anbieter: o.id }));
        else
            trenner.rufe(["orchard-verbinden", "trenne", "-"], Pfad.json({ pfad: o.pfad }));
    }
    function vergiss(o) {
        if (o.art === "wolke")
            trenner.rufe(["orchard-verbinden", "wolke-trenne", "-"], Pfad.json({ anbieter: o.id, vergessen: true }));
        else
            trenner.rufe(["orchard-verbinden", "vergiss", "-"], Pfad.json({ id: o.id }));
    }
    function starteWolke(o) {
        if (beschaeftigt !== "")
            return;
        beschaeftigt = o.id;
        starter.rufe(["orchard-verbinden", "wolke-starte", "-"], Pfad.json({ anbieter: o.id }));
    }
    function liesWennAlt() {
        if (Date.now() - _gelesen > 4000)
            lies();
    }
    function lesezeichen(auftrag) {
        merken.rufe(["orchard-dateien", "lesezeichen", "-"], Pfad.json(auftrag));
    }
    function _nimm(o) {
        if (o.abschnitt)
            abschnitte = Object.assign({}, abschnitte, { [o.abschnitt]: o.orte });
    }
    function geraet(g, ein) {
        if (beschaeftigt !== "")
            return;
        beschaeftigt = g.geraet;
        haenger.ein = ein;
        // Das Fenster darf nicht selbst im Laufwerk stehen.
        if (!ein && Pfad.in_(pfad, g.pfad))
            gehe(Quickshell.env("HOME"));
        haenger.rufe(["orchard-dateien", ein ? "einhaengen" : "aushaengen", "-"], Pfad.json({ geraet: g.geraet }));
    }

    Component.onCompleted: lies()
    Ruf {
        id: orte
        onZeile: o => wurzel._nimm(o)
    }
    Ruf {
        id: netz
        onZeile: o => wurzel._nimm(o)
    }
    Ruf {
        id: suche
        onZeile: o => {
            wurzel.sucheHinweis = o.hinweis ?? "";
            wurzel._nimm(o);
        }
    }
    Ruf {
        id: einschalten
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.meldung(meldung, true);
            wurzel._gesucht = 0;
            wurzel.lies();
        }
    }
    Ruf {
        id: trenner
        reihe: true
        onFertig: (code, meldung) => {
            wurzel.beschaeftigt = "";
            if (code !== 0)
                wurzel.meldung(meldung, true);
            wurzel.lies();
        }
    }
    Ruf {
        id: starter
        onZeile: o => {
            if (o.ergebnis?.pfad)
                wurzel.gehe(o.ergebnis.pfad);
        }
        onFertig: (code, meldung) => {
            wurzel.beschaeftigt = "";
            if (code !== 0)
                wurzel.meldung(meldung, true);
            wurzel.lies();
        }
    }
    Ruf {
        id: merken
        onZeile: o => wurzel._nimm(o)
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.meldung(meldung, true);
        }
    }
    Ruf {
        id: haenger
        property bool ein: false
        onZeile: o => {
            if (ein && o.ergebnis?.ziel)
                wurzel.gehe(o.ergebnis.ziel);
        }
        onFertig: (code, meldung) => {
            wurzel.beschaeftigt = "";
            if (code !== 0)
                wurzel.meldung(meldung, true);
            else if (!ein)
                wurzel.meldung(Sprache.t("Das Laufwerk kann jetzt abgezogen werden.", "The drive can be unplugged now."), false);
            wurzel.lies();
        }
    }

    Schrift {
        id: kopf
        x: 20
        y: 16 + wurzel.tiefe
        height: 28
        text: Sprache.t("Dateien", "Files")
        stufe: "titel"
    }
    ListView {
        anchors {
            fill: parent
            topMargin: 58 + wurzel.tiefe
            leftMargin: 10
            rightMargin: 10
            bottomMargin: 10 + unten.height
        }
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.zeilen
        delegate: ortZeile
    }
    Column {
        id: unten
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 10
            rightMargin: 10
            bottomMargin: 10
        }
        topPadding: 6
        Rectangle {
            x: 10
            width: parent.width - 20
            height: 1
            color: Optik.linie
            opacity: 0.7
        }
        Item {
            width: 1
            height: 6
        }
        Repeater {
            model: [wurzel.papierkorbZeile]
            delegate: ortZeile
        }
    }
    Component {
        id: ortZeile
        Item {
            id: zeile
            required property var modelData
            readonly property bool istKopf: modelData.kopf !== undefined
            readonly property bool eingehaengt: (modelData.art === "geraet" && modelData.pfad !== "") || (modelData.art === "server" || modelData.art === "wolke") && modelData.verbunden === true
            width: parent?.width ?? 0
            height: istKopf ? (modelData.kopf.trim() === "" ? 12 : 34) : 36
            Schrift {
                visible: zeile.istKopf
                x: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                text: zeile.modelData.kopf ?? ""
                stufe: "abschnitt"
            }
            LeistenZeile {
                visible: !zeile.istKopf
                anchors.fill: parent
                symbol: zeile.modelData.symbol ?? ""
                text: zeile.modelData.name ?? ""
                zusatz: zeile.modelData.zusatz ?? ""
                an: !!zeile.modelData.pfad && wurzel.hier === zeile.modelData.pfad
                opacity: wurzel.beschaeftigt !== "" && [zeile.modelData.geraet, zeile.modelData.pfad, zeile.modelData.ziel, zeile.modelData.id].indexOf(wurzel.beschaeftigt) >= 0 ? 0.5 : zeile.modelData.art === "verbinden" || zeile.modelData.art === "wolke-neu" || zeile.modelData.art === "suche-an" ? 0.75 : 1
                onGewaehlt: {
                    const o = zeile.modelData;
                    if (o.art === "geraet" && !zeile.eingehaengt)
                        wurzel.geraet(o, true);
                    else if (o.art === "server" && !o.verbunden)
                        wurzel.verbinde(o);
                    else if (o.art === "gefunden")
                        wurzel.verbinde({ url: o.url, name: o.name });
                    else if (o.art === "verbinden")
                        wurzel.verbinde(null);
                    else if (o.art === "suche-an")
                        einschalten.rufe(["orchard-verbinden", "suche-einschalten", "-"], "{}");
                    else if (o.art === "wolke" && !o.verbunden)
                        wurzel.starteWolke(o);
                    else if (o.art === "wolke-neu")
                        wurzel.wolke();
                    else
                        wurzel.gehe(o.pfad);
                }
            }
            Rectangle {
                // Farbpunkt statt Symbol bei Markierungen
                visible: zeile.modelData.art === "tag"
                x: 11
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: Farbe.farbe(zeile.modelData.farbe ?? "", Optik.akzent, Optik.dunkel)
                border.width: 2
                border.color: wurzel.hier === zeile.modelData.pfad ? Optik.akzent : "transparent"
            }
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                enabled: !zeile.istKopf
                onClicked: m => {
                    const p = mapToItem(wurzel, m.x, m.y);
                    wurzel.menue(zeile.modelData, p.x, p.y);
                }
            }
            Knopf {
                visible: zeile.eingehaengt
                anchors {
                    right: parent.right
                    rightMargin: 5
                    verticalCenter: parent.verticalCenter
                }
                width: 28
                height: 28
                flach: true
                symbol: "eject"
                symbolGroesse: 16
                Accessible.name: zeile.modelData.art === "geraet" ? Sprache.t("Aushängen", "Unmount") : Sprache.t("Trennen", "Disconnect")
                onGedrueckt: zeile.modelData.art === "geraet" ? wurzel.geraet(zeile.modelData, false) : wurzel.trenne(zeile.modelData)
            }
            DropArea {
                id: ablage
                anchors.fill: parent
                enabled: !!zeile.modelData.pfad
                keys: ["text/uri-list"]
                onDropped: d => {
                    const uris = d.getDataAsString("text/uri-list").split(/\r?\n/).filter(u => u.startsWith("file:"));
                    const p = mapToItem(wurzel, d.x, d.y);
                    d.accept(Qt.CopyAction);
                    if (uris.length > 0)
                        wurzel.abgelegt(uris, zeile.modelData.pfad, p.x, p.y);
                }
            }
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                visible: ablage.containsDrag
                radius: 8
                color: "transparent"
                border.width: 2
                border.color: Optik.akzent
            }
        }
    }
}
