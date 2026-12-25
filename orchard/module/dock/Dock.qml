import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine
import "dock.js" as DockJs

// Dock am unteren, linken oder rechten Rand. Alle Orte werden aus der Ruhelage gerechnet:
// „laengs" läuft an der Kante entlang, „quer" von der Kante weg.
PanelWindow {
    id: fenster

    required property var modelData
    readonly property string lage: {
        const l = Einstellungen.wert("dock.lage", "unten");
        return l === "links" || l === "rechts" ? l : "unten";
    }
    readonly property bool hoch: lage !== "unten"
    readonly property real groesse: Math.max(28, Math.min(80, Einstellungen.wert("dock.groesse", 46)))
    readonly property real faktor: Einstellungen.wert("dock.vergroessern", true) ? Math.max(1, Math.min(2, Einstellungen.wert("dock.faktor", 1.4))) : 1
    readonly property real abstand: Math.max(0, Math.min(40, Einstellungen.wert("dock.abstand", 8)))
    readonly property real innen: Math.max(6, Math.round(groesse * 0.16))
    readonly property real luecke: Math.max(5, Math.round(groesse * 0.14))
    readonly property real dicke: groesse + 2 * innen
    readonly property real rundung: Einstellungen.wert("dock.eigeneRundung", false) ? Math.max(0, Einstellungen.wert("dock.rundung", 24)) : Optik.rundung
    readonly property bool mitGrund: Einstellungen.wert("dock.hintergrund", true)
    readonly property bool namen: Einstellungen.wert("dock.namen", true)
    readonly property bool strich: Einstellungen.wert("dock.anzeigeArt", "punkt") === "strich"
    readonly property bool versteckt: Einstellungen.wert("dock.automatischAusblenden", false)
    // Auslösezone: ganze Kante (Vorgabe) oder nur unter dem Dock, Tiefe einstellbar.
    readonly property string zoneArt: Einstellungen.wert("dock.zone", "breit") === "dock" ? "dock" : "breit"
    readonly property real zoneTiefe: Math.max(2, Math.min(48, Einstellungen.wert("dock.zoneTiefe", 10)))
    // Nach dem Verlassen bleibt das Dock noch kurz stehen, damit es nicht flackert.
    property bool haelt: false
    Timer {
        id: nachlauf
        interval: Math.max(0, Math.min(2000, Einstellungen.wert("dock.ausblendVerzoegerung", 450)))
        onTriggered: fenster.haelt = false
    }
    Connections {
        target: maus
        function onHoveredChanged() {
            if (maus.hovered) {
                nachlauf.stop();
                fenster.haelt = true;
            } else
                nachlauf.restart();
        }
    }
    readonly property bool gezeigt: !versteckt || maus.hovered || haelt || menue.visible || zieht !== ""
    // Platz für vergrößerte Symbole und die Namen daneben.
    readonly property real ueberstand: Math.ceil(groesse * (faktor - 1)) + (namen ? (hoch ? 200 : 44) : 10)

    screen: modelData
    anchors {
        bottom: true
        left: lage !== "rechts"
        right: lage !== "links"
        top: hoch
    }
    implicitHeight: dicke + abstand + ueberstand
    implicitWidth: dicke + abstand + ueberstand
    exclusiveZone: versteckt || eintraege.length === 0 ? 0 : dicke + abstand
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "orchard-dock"
    color: "transparent"
    // Nur das Dock selbst nimmt die Maus, dazu beim Ausblenden die Auslösezone an der Kante
    // (Vorgabe: ganze Breite). Solange das Dock zu sehen ist, zählt beides, sonst flackert es.
    readonly property var zone: DockJs.zone(lage, zoneArt, zoneTiefe, width, height, { x: boden.x, y: boden.y, width: boden.width, height: boden.height })
    mask: Region {
        x: !fenster.gezeigt ? 0 : fenster.lage === "rechts" ? boden.x : fenster.hoch ? 0 : boden.x
        y: !fenster.gezeigt ? 0 : fenster.hoch ? boden.y : boden.y
        width: !fenster.gezeigt ? 0 : !fenster.hoch ? boden.width : fenster.dicke + fenster.abstand
        height: !fenster.gezeigt ? 0 : fenster.hoch ? boden.height : fenster.height - y
        Region {
            x: fenster.versteckt ? fenster.zone.x : 0
            y: fenster.versteckt ? fenster.zone.y : 0
            width: fenster.versteckt ? fenster.zone.width : 0
            height: fenster.versteckt ? fenster.zone.height : 0
        }
    }

    // Knöpfe, Angeheftetes, dann laufende Programme, die nicht angeheftet sind, dann der Papierkorb.
    readonly property var eintraege: {
        Programme.alle; // neu rechnen, wenn die Programmliste eingelesen ist oder sich ändert
        const liste = [], gesehen = new Set();
        if (Einstellungen.wert("dock.programmeKnopf", true) && Einstellungen.wert("programme.an", true))
            liste.push({ schluessel: "#programme", knopf: "apps", gruppe: 0, name: Sprache.t("Alle Programme", "All apps") });
        for (const id of Einstellungen.wert("dock.angeheftet", [])) {
            const e = DesktopEntries.byId(id);
            if (e && !gesehen.has(e.id)) {
                gesehen.add(e.id);
                liste.push({ schluessel: e.id, eintrag: e, angeheftet: true, gruppe: 1, name: e.name });
            }
        }
        if (!Einstellungen.wert("dock.nurAngeheftete", false))
            for (const f of Programme.fenster) {
                const e = Programme.eintrag(f.appId);
                const k = e ? e.id : "?" + f.appId;
                if (f.appId === "org.quickshell" || gesehen.has(k))
                    continue;
                gesehen.add(k);
                liste.push({ schluessel: k, eintrag: e, angeheftet: false, appId: f.appId, gruppe: 2, name: e?.name ?? f.appId });
            }
        // Minimierte Fenster einzeln ganz rechts, wie abgelegte Blätter.
        if (Einstellungen.wert("dock.minimierteEinzeln", true))
            for (const f of Programme.fenster) {
                const h = hyprVon(f);
                if (!h || !istMinimiert(f))
                    continue;
                const e = Programme.eintrag(f.appId);
                liste.push({ schluessel: "#min:" + h.address, fenster: f, minimiert: true, eintrag: e, appId: f.appId, gruppe: 3, name: f.title || (e?.name ?? f.appId) });
            }
        if (Einstellungen.wert("dock.papierkorb", false))
            liste.push({ schluessel: "#papierkorb", knopf: "delete", gruppe: 4, name: Sprache.t("Papierkorb", "Trash") });
        return liste;
    }
    readonly property int trennBreite: 13
    // Mitte jedes Symbols in Ruhe; zwischen zwei Gruppen steht ein Trenner.
    readonly property var plaetze: {
        const l = [];
        let p = innen;
        for (let i = 0; i < eintraege.length; i++) {
            if (i > 0)
                p += eintraege[i].gruppe !== eintraege[i - 1].gruppe ? trennBreite + luecke : luecke;
            l.push(p + groesse / 2);
            p += groesse;
        }
        return l;
    }
    readonly property real laenge: plaetze.length > 0 ? plaetze[plaetze.length - 1] + groesse / 2 + innen : 0

    // Vergrößern: Die Symbole unter der Maus wachsen, die anderen rücken genau so weit zur Seite.
    readonly property real anfang: Math.round(((hoch ? height : width) - laenge) / 2)
    readonly property real zeiger: (hoch ? maus.point.position.y : maus.point.position.x) - anfang
    property real ort: 0
    onZeigerChanged: if (maus.hovered)
        ort = Math.max(0, Math.min(laenge, zeiger))
    // Nur nahe am Dock vergrößern – die breite Auslösezone allein zählt nicht.
    readonly property real querAbstand: !maus.hovered ? 1e9 : lage === "unten" ? height - maus.point.position.y : lage === "links" ? maus.point.position.x : width - maus.point.position.x
    readonly property bool naheDran: maus.hovered && zeiger >= -groesse && zeiger <= laenge + groesse && querAbstand <= abstand + dicke + groesse * (faktor - 1) + 6
    readonly property bool gross: faktor > 1 && naheDran && gezeigt && zieht === "" && !menue.visible
    property real staerke: gross ? 1 : 0
    Behavior on staerke {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }
    readonly property real reichweite: groesse * 2.1
    function wachse(mitte) {
        const a = Math.abs(mitte - ort) / reichweite;
        return a >= 1 ? 0 : staerke * Math.pow(Math.cos(a * Math.PI / 2), 2);
    }
    function schiebe(mitte) {
        const a = Math.max(-1, Math.min(1, (mitte - ort) / reichweite));
        return staerke * (faktor - 1) * reichweite * (a / 2 + Math.sin(Math.PI * a) / (2 * Math.PI));
    }

    function fensterVon(m) {
        return m.knopf || m.minimiert ? [] : m.eintrag ? Programme.fensterVon(m.eintrag) : Programme.fenster.filter(f => f.appId === m.appId);
    }

    // Minimieren = Hyprland-Sonderfläche „minimiert" (dieselbe wie die gelben Fensterknöpfe).
    readonly property var hyprFenster: Hyprland.toplevels?.values ?? []
    function hyprVon(f) {
        return hyprFenster.find(t => t.wayland === f) ?? null;
    }
    function istMinimiert(f) {
        return (hyprVon(f)?.workspace?.name ?? "") === "special:minimiert";
    }
    function befehl(t) {
        Hyprland.dispatch(t);
        auffrischen.restart();
    }
    Timer {
        id: auffrischen
        interval: 150
        onTriggered: Hyprland.refreshToplevels()
    }
    function blendeAus(liste) {
        for (const f of liste) {
            const h = hyprVon(f);
            if (h && !istMinimiert(f))
                befehl(DockJs.wegLegen(Hyprland.usingLua, h.address));
        }
    }
    function hole(f) {
        const h = hyprVon(f);
        if (h && istMinimiert(f)) {
            befehl(DockJs.zurueckHolen(Hyprland.usingLua, h.address, Hyprland.focusedWorkspace?.id ?? ""));
            befehl(DockJs.fokus(Hyprland.usingLua, h.address));
        } else
            f.activate();
    }
    function zeigeAlle(liste) {
        for (const f of liste)
            if (istMinimiert(f))
                hole(f);
    }
    function beende(liste) {
        for (const f of liste)
            f.close();
    }
    function oeffne(m, neu) {
        menue.visible = false;
        if (m.knopf === "apps") {
            Flaechen.umschalten("programme");
            return;
        }
        if (m.knopf === "delete") {
            Quickshell.execDetached(["orchard-app", "dateien", "papierkorb:"]);
            return;
        }
        if (m.minimiert) {
            hole(m.fenster);
            return;
        }
        const l = fensterVon(m);
        const sichtbar = l.filter(f => !istMinimiert(f));
        if (neu || l.length === 0)
            Programme.starte(m.eintrag);
        else if (sichtbar.length === 0)
            // Alles minimiert: das zuletzt abgelegte Fenster zurückholen.
            hole(l[l.length - 1]);
        else
            // Mehrere Fenster: der Reihe nach.
            sichtbar[(sichtbar.findIndex(f => f.activated) + 1) % sichtbar.length].activate();
    }
    function hefte(m) {
        if (!m.eintrag)
            return;
        const l = Einstellungen.wert("dock.angeheftet", []).filter(i => i !== m.eintrag.id);
        if (!m.angeheftet)
            l.push(m.eintrag.id);
        Einstellungen.setze("dock.angeheftet", l);
    }

    // Umsortieren: zieht = Schlüssel des Symbols unter der Hand, ziehOrt = wo es gerade ist.
    property string zieht: ""
    property real ziehOrt: 0
    readonly property int ziehVon: zieht === "" ? -1 : eintraege.findIndex(m => m.schluessel === zieht)
    onZiehVonChanged: if (ziehVon < 0)
        zieht = "" // das Programm wurde beim Ziehen geschlossen
    readonly property int ziehNach: {
        if (ziehVon < 0)
            return -1;
        // Nur zwischen den Angehefteten; ein laufendes Programm wird dort angeheftet.
        const erste = eintraege.findIndex(m => m.angeheftet), n = eintraege.filter(m => m.angeheftet).length;
        if (erste < 0)
            return ziehVon;
        const letzte = erste + n - (eintraege[ziehVon].angeheftet ? 1 : 0);
        let best = ziehVon, weite = Math.abs(ziehOrt - plaetze[ziehVon]);
        for (let i = erste; i <= letzte; i++)
            if (Math.abs(ziehOrt - plaetze[i]) < weite) {
                best = i;
                weite = Math.abs(ziehOrt - plaetze[i]);
            }
        return best;
    }
    function ruhePlatz(i) {
        if (ziehVon < 0 || i === ziehVon)
            return plaetze[i];
        if (ziehVon < i && i <= ziehNach)
            return plaetze[i - 1];
        if (ziehNach <= i && i < ziehVon)
            return plaetze[i + 1];
        return plaetze[i];
    }
    function legeAb() {
        const von = ziehVon, nach = ziehNach, m = eintraege[von];
        if (von >= 0 && nach !== von && m?.eintrag) {
            const erste = eintraege.findIndex(x => x.angeheftet);
            const l = eintraege.filter(x => x.angeheftet && x !== m).map(x => x.eintrag.id);
            l.splice(Math.max(0, nach - Math.max(0, erste)), 0, m.eintrag.id);
            Einstellungen.setze("dock.angeheftet", l);
        }
        zieht = "";
    }

    readonly property alias beruehrt: maus.hovered
    HoverHandler {
        id: maus
    }

    Item {
        id: boden
        readonly property real vorn: fenster.schiebe(0)
        readonly property real lang: fenster.laenge + fenster.schiebe(fenster.laenge) - vorn
        property real weg: fenster.gezeigt ? 0 : fenster.dicke + fenster.abstand + 6
        Behavior on weg {
            NumberAnimation {
                duration: fenster.gezeigt ? Bewegung.oeffnen : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.gezeigt ? Bewegung.federnd : Bewegung.ruhig
            }
        }
        visible: fenster.eintraege.length > 0
        width: fenster.hoch ? fenster.dicke : lang
        height: fenster.hoch ? lang : fenster.dicke
        x: fenster.lage === "links" ? fenster.abstand - weg : fenster.lage === "rechts" ? fenster.width - width - fenster.abstand + weg : fenster.anfang + vorn
        y: fenster.hoch ? fenster.anfang + vorn : fenster.height - height - fenster.abstand + weg
        Flaeche {
            anchors.fill: parent
            visible: fenster.mitGrund
            radius: Math.min(fenster.dicke / 2, fenster.rundung)
            ortX: boden.x + (fenster.lage === "rechts" ? fenster.modelData.width - fenster.width : 0)
            ortY: boden.y + (fenster.hoch ? Flaechen.obenBelegt : fenster.modelData.height - Flaechen.untenBelegt - fenster.height)
            schirmB: fenster.modelData.width
            schirmH: fenster.modelData.height
        }
        // Trenner zwischen den Gruppen
        Repeater {
            model: fenster.mitGrund ? fenster.eintraege.length : 0
            Rectangle {
                required property int index
                readonly property real mitte: index > 0 ? (fenster.plaetze[index] + fenster.plaetze[index - 1]) / 2 : 0
                readonly property real an: mitte + fenster.schiebe(mitte) - boden.vorn
                visible: index > 0 && fenster.eintraege[index]?.gruppe !== fenster.eintraege[index - 1]?.gruppe
                width: fenster.hoch ? fenster.groesse * 0.5 : 1
                height: fenster.hoch ? 1 : fenster.groesse * 0.5
                x: fenster.hoch ? (boden.width - width) / 2 : an
                y: fenster.hoch ? an : (boden.height - height) / 2
                color: Optik.dunkel ? "#47ffffff" : "#33000000"
            }
        }
        Repeater {
            id: symbole
            model: ScriptModel {
                values: fenster.eintraege
                objectProp: "schluessel"
            }
            DockSymbol {
                dock: fenster
                verschoben: boden.vorn
                onMenueGewuenscht: if (modelData.eintrag || modelData.minimiert || laufend.length > 0)
                    menue.zeige(this)
            }
        }
    }

    // Name des Programms unter der Maus, als kleine Glas-Pille.
    readonly property int gemeint: {
        if (!naheDran || !gezeigt || zieht !== "" || menue.visible)
            return -1;
        let best = -1, weite = (groesse + luecke) / 2 + 2;
        for (let i = 0; i < plaetze.length; i++) {
            const a = Math.abs(plaetze[i] - zeiger);
            if (a < weite) {
                best = i;
                weite = a;
            }
        }
        return best;
    }
    Item {
        id: schild
        property int letzter: 0
        readonly property real mitte: fenster.plaetze[letzter] ?? 0
        readonly property real weit: fenster.abstand + fenster.dicke + fenster.groesse * (fenster.faktor - 1) * fenster.staerke + (fenster.faktor > 1 ? 4 : 8)
        visible: fenster.namen && opacity > 0
        opacity: fenster.namen && fenster.gemeint >= 0 ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        width: Math.min(190, schildText.implicitWidth + 24)
        height: 28
        x: fenster.lage === "links" ? weit : fenster.lage === "rechts" ? fenster.width - weit - width : Math.max(4, Math.min(fenster.width - width - 4, fenster.anfang + mitte + fenster.schiebe(mitte) - width / 2))
        y: fenster.hoch ? fenster.anfang + mitte + fenster.schiebe(mitte) - height / 2 : fenster.height - weit - height
        Connections {
            target: fenster
            function onGemeintChanged() {
                if (fenster.gemeint >= 0)
                    schild.letzter = fenster.gemeint;
            }
        }
        Flaeche {
            anchors.fill: parent
            radius: height / 2
            deckung: Optik.decke("dock")
            ortX: schild.x + (fenster.lage === "rechts" ? fenster.modelData.width - fenster.width : 0)
            ortY: schild.y + (fenster.hoch ? Flaechen.obenBelegt : fenster.modelData.height - Flaechen.untenBelegt - fenster.height)
            schirmB: fenster.modelData.width
            schirmH: fenster.modelData.height
        }
        Schrift {
            id: schildText
            anchors.centerIn: parent
            width: Math.min(implicitWidth, 168)
            text: fenster.eintraege[schild.letzter]?.name ?? ""
            font.weight: Font.Medium
        }
    }

    DockMenue {
        id: menue
        dock: fenster
        boden: boden
    }
}
