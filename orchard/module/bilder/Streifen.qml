import QtQuick
import qs.dienste

// Schräg geschnittene Bilder nebeneinander, das gewählte groß in der Mitte. Es gibt nur so viele Karten,
// wie auf den Bildschirm passen; beim Gleiten bekommen sie der Reihe nach neue Bilder.
Item {
    id: wurzel

    property var liste: []
    property string gesetzt: ""
    property int ziel: 0 // darf über die Enden hinauslaufen: Der Streifen ist ein Kreis
    property real ort: 0
    property real auf: 1
    property int ueber: -1 // Karte unter dem Zeiger
    readonly property bool kreis: liste.length >= zahl
    readonly property string mitte: liste[_mod(ziel)] ?? ""
    readonly property string unterZeiger: ueber < 0 ? "" : liste[ueber] ?? ""
    signal genommen(string datei)
    signal fertig

    readonly property real hoch: height
    readonly property real grossB: Math.min(width * 0.37, hoch * 1.55)
    readonly property real kleinB: hoch * 0.42
    readonly property real luecke: 9
    readonly property real neigung: 0.32
    readonly property int zahl: 2 * Math.ceil((width - grossB) / 2 / (kleinB + luecke) + 1) + 1
    readonly property int basis: Math.round(ort) - (zahl - 1) / 2
    readonly property size ladeMass: Qt.size(0, Math.ceil(hoch * Screen.devicePixelRatio))

    function _mod(i) {
        const n = liste.length;
        return n === 0 ? -1 : ((i % n) + n) % n;
    }
    function gehe(n) {
        if (liste.length === 0)
            return;
        ueber = -1; // ab jetzt führt die Tastatur oder das Rad
        ziel = kreis ? ziel + n : Math.max(0, Math.min(liste.length - 1, ziel + n));
    }
    // Weite Sprünge gleiten nur das letzte Stück, sonst müssten alle Bilder dazwischen geladen werden.
    function springe(i, sofort) {
        ueber = -1;
        const jetzt = _mod(ziel);
        let weg = i - jetzt;
        if (kreis && Math.abs(weg) > liste.length / 2)
            weg -= Math.sign(weg) * liste.length;
        gleiten.enabled = false;
        ziel = i;
        ort = sofort ? i : i - Math.max(-4, Math.min(4, weg));
        gleiten.enabled = true;
        ort = Qt.binding(() => wurzel.ziel);
    }
    function _breite(d) {
        return kleinB + (grossB - kleinB) * (1 - Math.min(1, Math.abs(d)));
    }
    function _x(d) {
        const a = Math.abs(d), eins = (grossB + kleinB) / 2 + luecke;
        return Math.sign(d) * (Math.min(1, a) * eins + Math.max(0, a - 1) * (kleinB + luecke));
    }
    function _hoehe(d) {
        const a = Math.abs(d);
        return hoch * Math.max(0.5, 1 - 0.07 * Math.min(1, a) - 0.075 * Math.max(0, a - 1));
    }
    // Welche Karte liegt unter diesem Punkt? (Nummer im Kreis oder null)
    function _treffer(x, y) {
        const u = x - width / 2 - neigung * (height / 2 - y);
        for (let i = basis; i < basis + zahl; i++) {
            const d = i - ort;
            if (Math.abs(u - _x(d)) <= _breite(d) / 2 && Math.abs(y - height / 2) <= _hoehe(d) / 2)
                return kreis || i >= 0 && i < liste.length ? i : null;
        }
        return null;
    }

    Component.onCompleted: ort = Qt.binding(() => wurzel.ziel)
    Behavior on ort {
        id: gleiten
        NumberAnimation {
            duration: Bewegung.oeffnen * 1.15
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    Repeater {
        model: wurzel.zahl
        Bildkarte {
            id: karte
            required property int index
            readonly property int nummer: {
                const n = wurzel.zahl, a = index - wurzel.basis;
                return wurzel.basis + ((a % n) + n) % n;
            }
            readonly property int platz: wurzel.kreis ? wurzel._mod(nummer) : nummer >= 0 && nummer < wurzel.liste.length ? nummer : -1
            readonly property real d: nummer - wurzel.ort
            readonly property bool gemeint: wurzel.ueber >= 0 && wurzel.ueber === platz
            property real heben: gemeint && Math.abs(d) > 0.5 ? 1 : 0
            Behavior on heben {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            visible: platz >= 0 && x < wurzel.width && x + width > 0
            datei: wurzel.liste[platz] ?? ""
            ladeMass: wurzel.ladeMass
            height: wurzel._hoehe(d) + 14 * heben
            width: wurzel._breite(d) + schraege
            schraege: wurzel.neigung * height
            // Beim Aufgehen fächern sich die Karten aus der Mitte auf.
            x: wurzel.width / 2 + wurzel._x(d) * (0.72 + 0.28 * wurzel.auf) - width / 2
            y: (wurzel.height - height) / 2 - 5 * heben
            z: 20 - Math.abs(d) + heben
            radius: Math.min(Optik.kartenRundung, 18)
            dunkel: Math.min(0.62, 0.07 * Math.abs(d) + 0.10 * Math.min(1, Math.abs(d))) * (1 - heben)
            nah: 1.04 + 0.05 * Math.min(1, Math.abs(d))
            rand: datei !== "" && datei === wurzel.gesetzt ? Optik.akzent : heben > 0 ? Qt.rgba(1, 1, 1, 0.75 * heben) : "transparent"
            Accessible.role: Accessible.Button
            Accessible.name: datei.split("/").pop()
            Accessible.onPressAction: wurzel.genommen(datei)
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        property real rest: 0
        function zeige(x, y) {
            const i = wurzel._treffer(x, y);
            wurzel.ueber = i === null ? -1 : wurzel._mod(i);
            cursorShape = i === null ? Qt.ArrowCursor : Qt.PointingHandCursor;
        }
        onPositionChanged: e => zeige(e.x, e.y)
        onExited: wurzel.ueber = -1
        onClicked: e => {
            const i = wurzel._treffer(e.x, e.y);
            if (i === null)
                wurzel.fertig();
            else if (i === wurzel.ziel)
                wurzel.genommen(wurzel.mitte);
            else
                wurzel.ziel = i;
        }
        onDoubleClicked: e => {
            if (wurzel._treffer(e.x, e.y) === wurzel.ziel) {
                wurzel.genommen(wurzel.mitte);
                wurzel.fertig();
            }
        }
        onWheel: e => {
            rest += Math.abs(e.angleDelta.y) > Math.abs(e.angleDelta.x) ? e.angleDelta.y : e.angleDelta.x;
            const n = Math.trunc(rest / 120);
            rest -= n * 120;
            if (n !== 0)
                wurzel.gehe(-n);
        }
    }
}
