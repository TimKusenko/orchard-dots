import QtQuick
import qs.dienste
import qs.bausteine
import "Treffer.js" as Treffer

// Hintergrundbilder zum Durchblättern: das mittlere ist größer, Enter nimmt es.
Item {
    id: wurzel

    property Bilderliste bilder
    property string frage: ""
    property bool gewaehlt: false
    readonly property var gezeigt: frage.trim() === "" ? bilder.alle : bilder.alle.filter(p => Treffer.passt(name(p), frage))
    readonly property string jetzt: gezeigt[rad.currentIndex] ?? ""
    property bool allein: false
    readonly property real kachel: Math.max(60, Math.min(allein ? 250 : 190, (width - 20) / (allein ? 3.4 : 4.2)))
    signal genommen

    implicitHeight: Math.round(kachel * 9 / 16 * 1.16) + 56

    function name(p) {
        return p.split("/").pop().replace(/\.[^.]+$/, "").replace(/[_-]+/g, " ");
    }
    function blaettere(n) {
        if (rad.count > 0)
            rad.currentIndex = (rad.currentIndex + n + rad.count) % rad.count;
    }
    function nimm() {
        if (jetzt === "")
            return false;
        Bild.kaputt = "";
        Einstellungen.setze("bild.datei", jetzt);
        return true;
    }
    function springe() {
        rad.currentIndex = Math.max(0, gezeigt.indexOf(Bild.gewaehlt));
    }
    Connections {
        target: wurzel.bilder
        function onAlleChanged() {
            Qt.callLater(wurzel.springe);
        }
    }
    Component.onCompleted: Qt.callLater(springe)

    ListView {
        id: rad
        anchors.fill: parent
        anchors.topMargin: 10
        anchors.bottomMargin: 10
        clip: true
        orientation: ListView.Horizontal
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.gezeigt
        cacheBuffer: 300
        snapMode: ListView.SnapToItem
        preferredHighlightBegin: (width - wurzel.kachel) / 2
        preferredHighlightEnd: (width + wurzel.kachel) / 2
        highlightRangeMode: ListView.StrictlyEnforceRange
        highlightMoveDuration: Bewegung.effekt * 1.4
        highlightMoveVelocity: -1
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real rest: 0
            onWheel: e => {
                rest += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x;
                if (Math.abs(rest) >= 120) {
                    wurzel.blaettere(rest < 0 ? 1 : -1);
                    rest = 0;
                }
            }
        }
        delegate: Item {
            id: karte
            required property string modelData
            required property int index
            readonly property bool vorn: ListView.isCurrentItem
            // Je näher an der Mitte, desto größer.
            readonly property real mitte: Math.max(0, 1 - Math.abs(x + width / 2 - rad.contentX - rad.width / 2) / wurzel.kachel) || 0
            width: wurzel.kachel
            height: rad.height
            z: mitte
            Accessible.role: Accessible.Button
            Accessible.name: wurzel.name(modelData)
            Rundbild {
                id: rahmen
                anchors.horizontalCenter: parent.horizontalCenter
                y: Math.round((parent.height - 26 - height) / 2)
                width: Math.round(wurzel.kachel * (0.8 + 0.34 * karte.mitte))
                height: Math.round(width * 9 / 16)
                opacity: 0.75 + 0.25 * karte.mitte
                rund: Math.max(6, Optik.kartenRundung - 4)
                source: Bild.url(karte.modelData)
                mass: 300
            }
            Rectangle {
                anchors.fill: rahmen
                anchors.margins: -3
                visible: karte.vorn
                color: "transparent"
                radius: rahmen.rund + 3
                border.width: 2
                border.color: wurzel.gewaehlt ? Optik.akzent : Optik.kartenLinie
            }
            Symbol {
                visible: Bild.gewaehlt === karte.modelData
                anchors {
                    right: rahmen.right
                    top: rahmen.top
                    margins: 7
                }
                name: "check_circle"
                voll: true
                color: Optik.akzent
            }
            Schrift {
                anchors {
                    top: rahmen.bottom
                    topMargin: 7
                    horizontalCenter: parent.horizontalCenter
                }
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: wurzel.name(karte.modelData)
                leise: !karte.vorn
                groesse: karte.vorn ? Optik.gross : Optik.klein
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (karte.vorn)
                        wurzel.genommen();
                    else
                        rad.currentIndex = karte.index;
                }
            }
        }
    }
    Column {
        anchors.centerIn: parent
        visible: wurzel.bilder.geladen && wurzel.gezeigt.length === 0
        spacing: 10
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            leise: true
            text: wurzel.bilder.alle.length > 0 ? Sprache.t("Kein Bild heißt so.", "No picture has that name.") : Sprache.t("Hier sind noch keine Bilder.", "There are no pictures here yet.")
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: wurzel.bilder.alle.length === 0
            symbol: "download"
            text: Sprache.t("Bilder holen", "Get pictures")
            onGedrueckt: Flaechen.oeffne("bilder")
        }
    }
}
