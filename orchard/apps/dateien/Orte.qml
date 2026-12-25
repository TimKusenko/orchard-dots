import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

// Seitenleiste: eigene Ordner, Lesezeichen, Geräte, Netzorte, Papierkorb.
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
        dazu(Sprache.t("Netzwerk", "Network"), (abschnitte.netz ?? []).map(o => ({ art: "netz", symbol: "lan", name: Pfad.zeige(o.name), pfad: o.pfad })));
        dazu(Sprache.t("Markierungen", "Tags"), (abschnitte.tags ?? []).map(o => ({ art: "tag", symbol: "circle", farbe: o.farbe, name: Sprache.t(Farbe.de(o.farbe), Farbe.en(o.farbe)), zusatz: String(o.anzahl), pfad: "markiert:" + o.farbe })));
        dazu(" ", [{ art: "papierkorb", symbol: "delete", name: Sprache.t("Papierkorb", "Trash"), pfad: "papierkorb:" }]);
        return l;
    }
    // Die tiefste passende Zeile leuchtet; der persönliche Ordner nur, wenn er selbst offen ist.
    readonly property string hier: zeilen.reduce((b, z) => z.pfad && (z.pfad === pfad || z.symbol !== "home" && z.pfad !== "/" && Pfad.in_(pfad, z.pfad)) && z.pfad.length > b.length ? z.pfad : b, "")

    property double _gelesen: 0
    function lies() {
        _gelesen = Date.now();
        orte.rufe(["orchard-dateien", "orte", "-"], "{}");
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
        groesse: Optik.gross + 7
        font.weight: Font.Bold
    }
    ListView {
        anchors {
            fill: parent
            topMargin: 58 + wurzel.tiefe
            leftMargin: 10
            rightMargin: 10
            bottomMargin: 10
        }
        spacing: 2
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.zeilen
        delegate: Item {
            id: zeile
            required property var modelData
            readonly property bool istKopf: modelData.kopf !== undefined
            readonly property bool eingehaengt: modelData.art === "geraet" && modelData.pfad !== ""
            width: ListView.view.width
            height: istKopf ? (modelData.kopf.trim() === "" ? 12 : 34) : 36
            Schrift {
                visible: zeile.istKopf
                x: 12
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                text: zeile.modelData.kopf ?? ""
                leise: true
                groesse: Optik.klein
            }
            LeistenZeile {
                visible: !zeile.istKopf
                anchors.fill: parent
                symbol: zeile.modelData.symbol ?? ""
                text: zeile.modelData.name ?? ""
                zusatz: zeile.modelData.zusatz ?? ""
                an: !!zeile.modelData.pfad && wurzel.hier === zeile.modelData.pfad
                opacity: wurzel.beschaeftigt !== "" && wurzel.beschaeftigt === zeile.modelData.geraet ? 0.5 : 1
                onGewaehlt: {
                    if (zeile.modelData.art === "geraet" && !zeile.eingehaengt)
                        wurzel.geraet(zeile.modelData, true);
                    else
                        wurzel.gehe(zeile.modelData.pfad);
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
                Accessible.name: Sprache.t("Aushängen", "Unmount")
                onGedrueckt: wurzel.geraet(zeile.modelData, false)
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
