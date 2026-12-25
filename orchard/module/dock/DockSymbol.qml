import QtQuick
import qs.dienste
import qs.bausteine

// Ein Platz im Dock: Programm oder Knopf. Klick öffnet, Rechtsklick zeigt das Menü, Ziehen sortiert um.
Item {
    id: teil

    required property var modelData
    required property int index
    required property var dock
    property real verschoben: 0 // so weit steht der Anfang der Fläche weiter links als in Ruhe
    readonly property var laufend: dock.fensterVon(modelData)
    readonly property bool gezogen: dock.zieht === modelData.schluessel
    readonly property bool gemeint: dock.gemeint === index
    signal menueGewuenscht

    property real ruhe: dock.ruhePlatz(index) ?? 0
    Behavior on ruhe {
        enabled: teil.dock.zieht !== "" && !teil.gezogen
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }
    readonly property real mitte: gezogen ? dock.ziehOrt : ruhe + dock.schiebe(ruhe) - verschoben
    readonly property real wuchs: 1 + (dock.faktor - 1) * dock.wachse(ruhe)
    // Ohne Vergrößern hebt sich das Symbol wenigstens ein Stück.
    property real heben: gezogen ? 7 : gemeint && dock.faktor <= 1 ? 4 : 0
    Behavior on heben {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }

    width: dock.groesse
    height: dock.groesse
    x: dock.hoch ? dock.innen + (dock.lage === "links" ? heben : -heben) : mitte - width / 2
    y: dock.hoch ? mitte - height / 2 : dock.innen - heben
    z: gezogen ? 2 : 0
    Accessible.role: Accessible.Button
    Accessible.name: modelData.name
    Accessible.onPressAction: dock.oeffne(modelData, false)

    // Beim ersten Erscheinen aufploppen.
    property real da: 0
    Component.onCompleted: da = 1
    Behavior on da {
        NumberAnimation {
            duration: Bewegung.oeffnen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.federnd
        }
    }

    Item {
        id: gestalt
        anchors.fill: parent
        transformOrigin: teil.dock.lage === "links" ? Item.Left : teil.dock.lage === "rechts" ? Item.Right : Item.Bottom
        scale: teil.wuchs * (0.6 + 0.4 * teil.da) * (klick.pressed && !teil.gezogen ? 0.92 : 1)
        opacity: teil.da * (teil.gezogen ? 0.92 : 1)
        Image {
            anchors.fill: parent
            visible: !teil.modelData.knopf
            readonly property int mass: Math.ceil(teil.dock.groesse * teil.dock.faktor * Screen.devicePixelRatio)
            sourceSize: Qt.size(mass, mass)
            source: teil.modelData.knopf ? "" : Programme.symbol(teil.modelData.eintrag, teil.modelData.appId)
            asynchronous: true
            smooth: true
            mipmap: true
        }
        Loader {
            anchors.fill: parent
            active: !!teil.modelData.knopf
            sourceComponent: Karte {
                anchors.margins: Math.round(teil.dock.groesse * 0.05)
                radius: Math.round(teil.dock.groesse * 0.26)
                beruehrt: teil.gemeint
                Symbol {
                    anchors.centerIn: parent
                    name: teil.modelData.knopf
                    groesse: Math.round(teil.dock.groesse * 0.56)
                }
            }
        }
    }

    // Minimiertes Fenster: kleines Abzeichen unten rechts, Klick holt es zurück.
    Rectangle {
        visible: !!teil.modelData.minimiert
        width: Math.round(teil.dock.groesse * 0.4)
        height: width
        radius: width / 2
        x: teil.width - width * 0.8
        y: teil.height - height * 0.8 - teil.heben
        color: Optik.glasGrund
        border.width: 1
        border.color: Optik.linie
        Symbol {
            anchors.centerIn: parent
            name: "minimize"
            groesse: Math.round(parent.width * 0.62)
            color: Optik.text
        }
    }

    // Läuft: Punkt oder Strich an der Kante, das aktive Programm in der Akzentfarbe.
    Rectangle {
        readonly property bool vorn: teil.laufend.some(f => f.activated)
        property real lang: teil.dock.strich ? (vorn ? teil.dock.groesse * 0.5 : teil.dock.groesse * 0.26) : (vorn ? 14 : 5)
        readonly property real dick: teil.dock.strich ? 3 : 4
        readonly property real rand: Math.max(1, (teil.dock.innen - dick) / 2)
        visible: teil.laufend.length > 0
        width: teil.dock.hoch ? dick : lang
        height: teil.dock.hoch ? lang : dick
        radius: 2
        color: vorn ? Optik.akzent : Optik.text
        opacity: vorn ? 1 : 0.6
        x: teil.dock.lage === "links" ? -rand - width + (-teil.heben) : teil.dock.lage === "rechts" ? teil.width + rand + teil.heben : (teil.width - width) / 2
        y: teil.dock.hoch ? (teil.height - height) / 2 : teil.height + rand + teil.heben
        Behavior on lang {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }

    MouseArea {
        id: klick
        anchors.fill: parent
        anchors.margins: -teil.dock.luecke / 2
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        preventStealing: true
        property point start
        property bool war: false
        function laengs(e) {
            const p = mapToItem(teil.parent, e.x, e.y);
            return (teil.dock.hoch ? p.y : p.x) + teil.verschoben;
        }
        onPressed: e => {
            start = Qt.point(e.x, e.y);
            war = false;
        }
        onPositionChanged: e => {
            if (!(e.buttons & Qt.LeftButton) || !teil.modelData.eintrag || teil.modelData.minimiert)
                return;
            if (!teil.gezogen && Math.hypot(e.x - start.x, e.y - start.y) < 8)
                return;
            war = true;
            teil.dock.ziehOrt = laengs(e);
            teil.dock.zieht = teil.modelData.schluessel;
        }
        onReleased: if (teil.gezogen)
            teil.dock.legeAb()
        onCanceled: if (teil.gezogen)
            teil.dock.zieht = ""
        onClicked: e => {
            if (war)
                return;
            if (e.button === Qt.RightButton)
                teil.menueGewuenscht();
            else {
                Klang.spiele("klick");
                teil.dock.oeffne(teil.modelData, e.button === Qt.MiddleButton);
            }
        }
    }
}
