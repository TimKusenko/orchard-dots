import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.leiste.info

// Kleine Info unter einem Baustein, wenn die Maus kurz darauf ruht. Ein Fenster über die ganze Breite:
// so gleitet die Info von Baustein zu Baustein, statt jedes Mal neu aufzugehen.
PopupWindow {
    id: fenster

    required property var leiste
    property var fuer: null // Baustein, zu dem die offene Info gehört
    property var naechster: null
    property string art: ""
    property var menue: null // Menü eines Programmsymbols
    // Menü der Menüleiste (Ablage, Bearbeiten …): Punkte, was ein Klick tut, und wer es offen hält.
    property var liste: []
    property var listeTun: null
    property var halter: null // Baustein, der das Menü offen hält, solange die Maus auf ihm ist
    property real linksX: -1 // Menüs der Menüleiste stehen bündig unter ihrem Titel statt mittig
    property bool offen: false
    readonly property bool an: Teile.wert("aufklapper")
    readonly property bool unten: leiste.unten
    // An der durchgehenden Leiste wächst die Info aus ihr heraus, sonst schwebt sie.
    readonly property bool haengt: leiste.form === "voll" && leiste.grund
    readonly property real spalt: haengt ? 0 : 8
    property real auf: offen ? 1 : 0
    // Menüs der Menüleiste sitzen enger am Rand als die Infos.
    readonly property real innen: art === "Liste" ? 6 : 16
    readonly property real breite: (inhalt.item?.implicitWidth ?? 240) + 2 * innen
    readonly property real hoehe: (inhalt.item?.implicitHeight ?? 60) + 2 * innen - 2

    function rein(b) {
        if (!an || b.info === "" || Flaechen.offen !== "" && !Flaechen.perMaus) {
            raus(b);
            return;
        }
        naechster = b;
        schluss.stop();
        warten.interval = offen ? 70 : 250;
        warten.restart();
    }
    function raus(b) {
        if (naechster === b) {
            naechster = null;
            warten.stop();
        }
        if (offen && naechster === null && !zeiger.hovered)
            schluss.restart();
    }
    function zu() {
        warten.stop();
        schluss.stop();
        naechster = null;
        offen = false;
    }
    function zeige() {
        const b = naechster;
        if (!b || Flaechen.offen !== "")
            return;
        const war = auf > 0.01;
        panel.gleitet = war;
        fuer = b;
        if (art !== b.info) {
            art = b.info;
            if (war)
                wechsel.restart();
        }
        mitteX = b.mapToItem(null, b.width / 2, 0).x;
        linksX = -1;
        offen = true;
        panel.gleitet = Qt.binding(() => fenster.offen && fenster.auf > 0.5);
    }
    // Ein Menü der Menüleiste. Ist schon eines offen, gleitet es zum neuen Titel hinüber.
    function zeigeListe(b, punkte, tun, halt) {
        if (Flaechen.offen !== "")
            Flaechen.schliesse();
        warten.stop();
        schluss.stop();
        naechster = null;
        const war = offen && auf > 0.5 && art === "Liste";
        panel.gleitet = war;
        liste = punkte;
        listeTun = tun;
        halter = halt ?? null;
        fuer = b;
        art = "Liste";
        linksX = b.mapToItem(null, 0, 0).x;
        mitteX = linksX + b.width / 2;
        offen = true;
        panel.gleitet = Qt.binding(() => fenster.offen && fenster.auf > 0.5);
    }
    // Rechtsklick auf ein Programmsymbol: öffnet sofort, auch wenn die kleinen Infos aus sind.
    function zeigeMenue(b, m) {
        if (Flaechen.offen !== "")
            Flaechen.schliesse();
        warten.stop();
        schluss.stop();
        naechster = null;
        art = "";
        menue = m;
        fuer = b;
        art = "Menue";
        mitteX = b.mapToItem(null, b.width / 2, 0).x;
        linksX = -1;
        offen = true;
    }
    property real mitteX: 0

    Timer {
        id: warten
        onTriggered: fenster.zeige()
    }
    Timer {
        id: schluss
        interval: fenster.art === "Menue" || fenster.art === "Liste" ? 900 : 260
        onTriggered: {
            if (fenster.art === "Liste" && fenster.halter?.haelt)
                return;
            fenster.zu();
        }
    }
    Connections {
        target: Flaechen
        function onOffenChanged() {
            if (Flaechen.offen !== "")
                fenster.zu();
        }
    }
    // Hängt am Schalter „Flächen klappen auf“ (Einstellungen → Bewegung).
    Behavior on auf {
        enabled: Bewegung.flaechen !== false
        NumberAnimation {
            duration: fenster.offen ? Bewegung.oeffnen * 0.75 : Bewegung.schliessen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: fenster.offen ? (fenster.haengt ? Bewegung.weich : Bewegung.federnd) : Bewegung.ruhig
        }
    }

    visible: offen || auf > 0.001
    color: "transparent"
    implicitWidth: leiste.width
    implicitHeight: Math.min(440, leiste.modelData.height - leiste.height - 20)
    anchor.window: leiste
    anchor.rect.x: 0
    anchor.rect.y: unten ? -height : leiste.height
    mask: Region {
        x: panel.x
        y: fenster.unten ? panel.y : 0
        width: fenster.offen ? panel.width : 0
        height: fenster.offen ? panel.height + fenster.spalt : 0
    }

    HoverHandler {
        id: zeiger
        onHoveredChanged: {
            if (hovered)
                schluss.stop();
            else if (fenster.offen && fenster.naechster === null)
                schluss.restart();
        }
    }

    component Gleiten: NumberAnimation {
        duration: Bewegung.oeffnen * 0.7
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Bewegung.weich
    }
    Item {
        id: panel
        property bool gleitet: false
        readonly property real seite: fenster.haengt ? Optik.rundung + 4 : 8
        width: fenster.breite
        height: fenster.hoehe
        x: Math.round(Math.max(seite, Math.min(fenster.width - width - seite, fenster.linksX >= 0 ? fenster.linksX - 6 : fenster.mitteX - width / 2)))
        y: fenster.unten ? fenster.height - height - fenster.spalt : fenster.spalt
        opacity: fenster.haengt ? 1 : Math.min(1, fenster.auf * 1.4)
        scale: fenster.haengt ? 1 : 0.92 + 0.08 * fenster.auf
        transformOrigin: fenster.unten ? Item.Bottom : Item.Top
        Behavior on x {
            enabled: panel.gleitet
            Gleiten {}
        }
        Behavior on width {
            enabled: panel.gleitet
            Gleiten {}
        }
        Behavior on height {
            enabled: panel.gleitet
            Gleiten {}
        }

        Item {
            id: sichtbar
            width: parent.width
            height: fenster.haengt ? parent.height * fenster.auf : parent.height
            y: fenster.unten ? parent.height - height : 0
            Flaeche {
                anchors.fill: parent
                haftet: !fenster.haengt ? "" : fenster.unten ? "unten" : "oben"
                // Hyprland zeichnet hinter kleinen Fenstern nichts weich, darum deckt die Info bei Glas Plus mehr.
                deckung: Optik.stufe === "glasplus" ? Math.max(0.72, Optik.deckung) : Optik.deckung
                ortX: panel.x
                ortY: (fenster.unten ? fenster.leiste.modelData.height - fenster.leiste.height - fenster.height : fenster.leiste.height) + panel.y + sichtbar.y
                schirmB: fenster.width
                schirmH: fenster.leiste.modelData.height
            }
            Item {
                anchors.fill: parent
                clip: fenster.haengt && fenster.auf < 0.999 || fenster.breite !== panel.width || fenster.hoehe !== panel.height
                Loader {
                    id: inhalt
                    active: fenster.visible && fenster.art !== ""
                    source: fenster.art === "" ? "" : Qt.resolvedUrl("info/Info" + fenster.art + ".qml")
                    x: fenster.innen
                    y: fenster.unten ? fenster.innen - 1 : fenster.innen - 1 - (panel.height - sichtbar.height)
                    onLoaded: if (fenster.art === "Menue") {
                        item.menue = fenster.menue;
                        item.fertig.connect(fenster.zu);
                    } else if (fenster.art === "Liste") {
                        item.punkte = Qt.binding(() => fenster.liste);
                        item.gewaehlt.connect(id => {
                            const tun = fenster.listeTun;
                            fenster.zu();
                            if (tun)
                                tun(id);
                        });
                    }
                    width: item?.implicitWidth ?? 0
                    height: item?.implicitHeight ?? 0
                    opacity: fenster.haengt ? Math.max(0, fenster.auf * 1.6 - 0.6) : 1
                    NumberAnimation on opacity {
                        id: wechsel
                        running: false
                        from: 0
                        to: 1
                        duration: Bewegung.effekt * 1.4
                    }
                }
            }
        }
    }
}
