import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine
import "belegt.js" as Belegt

// Die Leiste. Was darin steht, sagen leiste.links, leiste.mitte und leiste.rechts (Katalog: Teile.qml).
// form: voll (ganze Breite), schwebend, inseln (drei Teile), pillen (jeder Baustein einzeln).
PanelWindow {
    id: fenster

    required property var modelData
    readonly property var monitor: Hyprland.monitorFor(modelData)
    readonly property bool unten: Teile.wert("lage") === "unten"
    readonly property string form: ["voll", "schwebend", "inseln", "pillen"].indexOf(Teile.wert("form")) >= 0 ? Teile.wert("form") : "voll"
    readonly property bool grund: Teile.wert("grund")
    readonly property bool farbig: Teile.wert("farbig")
    readonly property bool beschriftung: Teile.wert("beschriftung")
    readonly property int hoehe: Flaechen.leisteHoehe
    readonly property int abstand: form === "voll" ? 0 : Math.max(0, Math.min(60, Teile.wert("abstand")))
    readonly property int rand: Math.max(3, Math.round(hoehe * 0.13))
    readonly property int knopfHoehe: form === "pillen" ? hoehe : hoehe - 2 * rand
    readonly property int luecke: Math.max(0, Math.min(30, Teile.wert("lueckeBausteine")))
    readonly property real radius: Math.min(hoehe / 2, Optik.rundung)
    readonly property real ortY: unten ? modelData.height - height : 0
    readonly property bool vollbild: monitor?.activeWorkspace?.hasFullscreen ?? false
    readonly property bool sichtbar: !vollbild && !Flaechen.gesperrt && gezeigt // sonst messen die Bausteine nichts

    // Ohne Glas zählt für die Schrift, ob das Bild hell oder dunkel ist, nicht der gewählte Modus.
    readonly property bool dunkel: grund ? Optik.dunkel : Optik.bildHell < 0.5
    readonly property bool wieOptik: dunkel === Optik.dunkel
    readonly property color text: wieOptik ? Optik.text : dunkel ? "#f6f6f8" : "#16171a"
    readonly property color leise: wieOptik ? Optik.leise : Qt.alpha(text, 0.7)
    readonly property color akzent: wieOptik ? Optik.akzent : Qt.hsla(Optik.akzent.hslHue, Optik.akzent.hslSaturation, dunkel ? 0.7 : 0.42, 1)
    readonly property color aufAkzent: wieOptik ? Optik.aufAkzent : dunkel ? "#101114" : "#ffffff"
    readonly property color knopf: dunkel ? Qt.rgba(1, 1, 1, grund ? 0.085 : 0.16) : Qt.rgba(1, 1, 1, 0.5)
    readonly property color beruehrt: dunkel ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.08)

    // Ein laufender Fernzugriff ist immer zu sehen.
    readonly property bool fernFehlt: Geraete.fern !== null && !Teile.seiten.some(s => Teile.wert(s[0]).indexOf("fern") >= 0)

    // leiste.ausblenden: automatisch = nur, solange ein Fenster bis an die Leiste reicht (gekachelt, maximiert oder
    // hineingeschoben); dann gleitet sie weg, und die Maus am Rand holt sie schwebend über das Fenster zurück.
    // Ohne Fenster steht sie ganz normal da.
    readonly property string ausblenden: Belegt.modus(Teile.wert("ausblenden"))
    readonly property bool belegt: ausblenden === "automatisch" && Hypr.belegt(modelData.name, unten ? "unten" : "oben", hoehe + abstand + 6)
    readonly property bool versteckt: Geraete.fern === null && (ausblenden === "immer" || belegt)
    // Platz hält sie nur bei „nie“ (und bei Fernzugriff) frei. Automatisch reserviert sie nichts, solange Hyprland die
    // Fenster meldet: ein neues Fenster bekommt gleich die volle Höhe und springt nicht, wenn die Leiste weggleitet.
    // Ohne Fensterangaben (Test-VM mit sway) gilt automatisch wie „nie“, sonst lägen Fenster unter der Leiste.
    readonly property bool reserviert: Geraete.fern !== null || ausblenden === "nie" || ausblenden === "automatisch" && !Hypr.fensterBekannt
    // Der Fühler oben in der Mitte (Übersicht) überlässt den Rand dann der Leiste: Maus nach oben holt erst sie.
    readonly property bool obenWeg: versteckt && !unten
    onObenWegChanged: Flaechen.setzeLeisteWeg(modelData.name, obenWeg)
    Component.onCompleted: Flaechen.setzeLeisteWeg(modelData.name, obenWeg)
    Component.onDestruction: Flaechen.setzeLeisteWeg(modelData.name, false)
    property bool nachlauf: false
    readonly property bool gezeigt: !versteckt || zeiger.hovered || nachlauf || aufklapper.offen || Flaechen.offen !== "" && Flaechen.offen !== "einstellungen" && Flaechen.bildschirm === modelData.name

    screen: modelData
    anchors {
        top: !unten
        bottom: unten
        left: true
        right: true
    }
    implicitHeight: hoehe + abstand
    exclusiveZone: reserviert ? hoehe + abstand : 0
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "orchard-leiste"
    color: "transparent"

    // Zwischen Inseln und Pillen gehen Klicks an das, was dahinter liegt.
    readonly property bool geteilt: form === "inseln" || form === "pillen"
    component Feld: Region {
        property Item gruppe
        x: gruppe.x
        width: gruppe.width
        height: fenster.gezeigt ? fenster.height : 0
    }
    // Ausgeblendet und hervorgeholt nimmt sie die ganze Breite: sonst verschwände der Streifen unter der Maus,
    // sobald sie aufgeht, und Wayland meldet erst bei der nächsten Bewegung, dass die Maus noch da ist.
    mask: Region {
        y: fenster.gezeigt || !fenster.unten ? 0 : fenster.height - 4
        width: fenster.gezeigt && fenster.geteilt && !fenster.versteckt ? 0 : fenster.width
        height: fenster.gezeigt ? fenster.height : 4
        regions: fenster.geteilt ? [feldL, feldM, feldR] : []
    }
    Feld {
        id: feldL
        gruppe: links
    }
    Feld {
        id: feldM
        gruppe: mitte
    }
    Feld {
        id: feldR
        gruppe: rechts
    }

    HoverHandler {
        id: zeiger
        onHoveredChanged: if (!hovered) {
            fenster.nachlauf = true;
            weg.restart();
        }
    }
    Timer {
        id: weg
        interval: 450
        onTriggered: fenster.nachlauf = false
    }

    // Verteilt den Platz: Titel und Musik kürzen zuerst, dann rückt die Mitte, dann fallen
    // Beschriftungen weg, zuletzt ganze Bausteine. So überlappt nie etwas.
    readonly property real innen: form === "voll" || form === "schwebend" ? rand : 0
    readonly property real frei: width - 2 * abstand - 2 * innen
    onFreiChanged: Qt.callLater(ordne)
    onFormChanged: Qt.callLater(ordne)
    onLueckeChanged: Qt.callLater(ordne)
    property real mitteX: 0
    function ordne() {
        if (frei <= 0)
            return;
        const gruppen = [links, mitte, rechts].map(g => g.zellen().map(z => ({ z: z, b: z.wunsch, min: z.mindest, rang: z.teil.rang })));
        const [l, m, r] = gruppen;
        const alle = [].concat(l, m, r);
        const polster = form === "inseln" ? 2 * rand : 0;
        const breite = g => {
            const da = g.filter(t => t.b > 0);
            return da.length === 0 ? 0 : da.reduce((s, t) => s + t.b, 0) + (da.length - 1) * luecke + polster;
        };
        const zwischen = Math.max(form === "pillen" ? 18 : 8, luecke);
        // So weit ragt eine Seite in die mittige Mitte.
        const ueber = g => breite(m) === 0 ? breite(l) + breite(r) + zwischen - frei : breite(g) + zwischen - (frei - breite(m)) / 2;
        const kuerze = (t, um) => {
            if (um > 0)
                t.b = Math.max(t.min, t.b - Math.ceil(um));
        };
        for (const art of ["titel", "medien"])
            for (const t of alle.filter(t => t.z.teil.id === art && t.b > 0)) {
                kuerze(t, m.indexOf(t) >= 0 ? 2 * Math.max(ueber(l), ueber(r)) : ueber(l.indexOf(t) >= 0 ? l : r));
                if (art === "titel" && t.b < 48)
                    t.b = 0;
            }
        const zuViel = () => gruppen.reduce((s, g) => s + breite(g) + (breite(g) > 0 ? zwischen : 0), -zwischen) - frei;
        const nachRang = alle.slice().sort((a, b) => a.rang - b.rang);
        for (const t of nachRang)
            kuerze(t, zuViel());
        for (const t of nachRang)
            if (zuViel() > 0 && t.rang < 95)
                t.b = 0;
        for (const t of alle) {
            t.z.ziel = t.b;
            t.z.fertig = true;
        }
        mitteX = Math.max(breite(l) > 0 ? breite(l) + zwischen : 0, Math.min((frei - breite(m)) / 2, frei - breite(m) - (breite(r) > 0 ? breite(r) + zwischen : 0)));
        bereit.restart();
    }
    Timer {
        id: bereit
        property bool da: false
        interval: 50
        onTriggered: da = true
    }

    Item {
        id: boden
        width: fenster.width
        height: fenster.hoehe
        y: {
            const da = fenster.unten ? 0 : fenster.abstand;
            return fenster.gezeigt ? da : fenster.unten ? fenster.height + 2 : -height - 2;
        }
        // Auch beim Wechsel von „steht“ zu „versteckt“ (ein Fenster geht auf) gleitet sie, statt zu springen.
        Behavior on y {
            enabled: Bewegung.an
            NumberAnimation {
                duration: fenster.gezeigt ? Bewegung.oeffnen * 0.7 : Bewegung.schliessen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: fenster.gezeigt ? Bewegung.weich : Bewegung.ruhig
            }
        }
        // Ohne Grund liegt der Text direkt auf dem Bild: ein Schatten hält ihn lesbar.
        layer.enabled: !fenster.grund
        layer.effect: Schatten {
            dunkel: fenster.dunkel
        }

        Loader {
            anchors.fill: parent
            active: fenster.grund && (fenster.form === "voll" || fenster.form === "schwebend")
            sourceComponent: Item {
                Flaeche {
                    // Über die ganze Breite steht die Fläche an drei Seiten über: nur die Kante zum Schreibtisch leuchtet.
                    readonly property real ueber: fenster.form === "voll" ? 14 : 0
                    x: fenster.form === "voll" ? -ueber : fenster.abstand
                    y: fenster.unten ? 0 : -ueber
                    width: fenster.width - 2 * x
                    height: fenster.hoehe + ueber
                    radius: fenster.form === "voll" ? 0 : fenster.radius
                    ortX: x
                    ortY: fenster.ortY + boden.y + y
                    schirmB: fenster.width
                    schirmH: fenster.modelData.height
                }
            }
        }
        Gruppe {
            id: links
            leiste: fenster
            x: fenster.abstand + fenster.innen
            liste: Teile.gueltig(Teile.wert("links"))
        }
        Gruppe {
            id: mitte
            leiste: fenster
            x: fenster.abstand + fenster.innen + fenster.mitteX
            liste: Teile.gueltig(Teile.wert("mitte"))
            Behavior on x {
                enabled: bereit.da && Bewegung.an
                NumberAnimation {
                    duration: Bewegung.oeffnen * 0.6
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.weich
                }
            }
        }
        // Ein Klick auf freie Leiste rechts von der Mitte öffnet den Schnellzugriff (das Kontrollzentrum).
        MouseArea {
            z: -1
            x: mitte.x + mitte.width
            width: Math.max(0, fenster.width - x)
            height: fenster.hoehe
            enabled: Einstellungen.wert("schnellzugriff.an", true)
            onClicked: fenster.geh("schnellzugriff")
        }
        Gruppe {
            id: rechts
            leiste: fenster
            x: fenster.width - fenster.abstand - fenster.innen - width
            liste: (fenster.fernFehlt ? ["fern"] : []).concat(Teile.gueltig(Teile.wert("rechts")))
        }
    }

    Aufklapper {
        id: aufklapper
        leiste: fenster
    }
    readonly property alias info: aufklapper

    // Klick auf einen Baustein: Fläche auf, noch ein Klick: wieder zu.
    function geh(name, seite) {
        aufklapper.zu();
        if (name === "uebersicht" && !Einstellungen.wert("uebersicht.an", true))
            name = "schnellzugriff";
        if (Flaechen.offen === name && !Flaechen.perMaus && (Flaechen.seite === (seite || "")))
            Flaechen.schliesse();
        else
            Flaechen.oeffne(name, seite);
    }
}
