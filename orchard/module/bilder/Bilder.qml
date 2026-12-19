import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Bildauswahl: großes Bild in der Mitte, die anderen gekippt daneben.
Klappe {
    id: fenster

    name: "bilder"
    lage: "mitte"
    schleier: true
    breite: width - 40
    hoehe: Math.min(470, height - 120)

    property var alle: []
    property string filter: "alle"
    property bool laedt: false
    readonly property string ordner: Bild.pfad(Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers"))
    readonly property var favoriten: Einstellungen.wert("bild.favoriten", [])
    readonly property var gezeigt: {
        const t = feld.text.trim().toLowerCase();
        return alle.filter(p => (filter === "alle" || favoriten.indexOf(p) >= 0) && (t === "" || p.split("/").pop().toLowerCase().includes(t)));
    }

    onGeoeffnet: {
        feld.text = "";
        laedt = true;
        suche.running = true;
        rad.forceActiveFocus();
    }
    function springe() {
        const i = gezeigt.indexOf(Bild.gewaehlt);
        rad.positionViewAtIndex(Math.max(0, i), PathView.Center);
        rad.currentIndex = Math.max(0, i);
    }
    function nimm(p) {
        if (!p)
            return;
        Bild.kaputt = "";
        Einstellungen.setze("bild.datei", p);
    }
    function favorit(p) {
        const l = favoriten.filter(f => f !== p);
        if (l.length === favoriten.length)
            l.push(p);
        Einstellungen.setze("bild.favoriten", l);
    }

    Process {
        id: suche
        command: ["find", "-L", fenster.ordner, "-maxdepth", "4", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-not", "-path", "*/.*"]
        stdout: StdioCollector {
            onStreamFinished: {
                fenster.alle = text.split("\n").filter(p => p !== "").sort();
                fenster.laedt = false;
                Qt.callLater(fenster.springe);
            }
        }
    }

    Row {
        id: kopf
        anchors.horizontalCenter: parent.horizontalCenter
        y: 16
        spacing: 8
        Knopf {
            text: Sprache.t("Alle", "All") + " " + fenster.alle.length
            aktiv: fenster.filter === "alle"
            onGedrueckt: fenster.filter = "alle"
        }
        Knopf {
            symbol: "favorite"
            text: Sprache.t("Favoriten", "Favourites")
            aktiv: fenster.filter === "favoriten"
            onGedrueckt: fenster.filter = "favoriten"
        }
        Knopf {
            symbol: "shuffle"
            text: Sprache.t("Zufall", "Random")
            enabled: fenster.gezeigt.length > 1
            onGedrueckt: {
                rad.currentIndex = Math.floor(Math.random() * fenster.gezeigt.length);
                fenster.nimm(fenster.gezeigt[rad.currentIndex]);
            }
        }
        Suchfeld {
            id: feld
            width: 220
            height: 34
            hinweis: Sprache.t("Name", "Name")
            onAngenommen: rad.forceActiveFocus()
        }
    }
    Column {
        anchors.centerIn: parent
        visible: fenster.gezeigt.length === 0 && !fenster.laedt
        spacing: 10
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: fenster.alle.length > 0 ? Sprache.t("Nichts gefunden.", "Nothing found.") : Sprache.t("Noch keine Bilder da.", "No images yet.")
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: fenster.alle.length === 0
            enabled: !laden.running
            symbol: "download"
            text: laden.running ? Sprache.t("Lädt, das dauert etwas …", "Downloading, this takes a while …") : laden.fehler ? Sprache.t("Fehlgeschlagen, noch einmal?", "Failed, try again?") : Sprache.t("Bildersammlung laden (190 MB)", "Download the collection (190 MB)")
            onGedrueckt: laden.running = true
        }
    }
    Process {
        id: laden
        property bool fehler: false
        command: ["orchard-bilder"]
        onExited: rc => {
            fehler = rc !== 0;
            suche.running = true;
        }
    }

    PathView {
        id: rad
        anchors {
            left: parent.left
            right: parent.right
            top: kopf.bottom
            bottom: parent.bottom
            margins: 16
        }
        clip: true
        focus: true
        model: ScriptModel {
            values: fenster.gezeigt
        }
        readonly property real kartenB: Math.min(width * 0.4, (height - 40) * 16 / 9)
        readonly property real kartenH: kartenB * 9 / 16
        pathItemCount: Math.min(count, 9)
        cacheItemCount: 2
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        highlightRangeMode: PathView.StrictlyEnforceRange
        highlightMoveDuration: Bewegung.effekt * 1.5
        snapMode: PathView.SnapToItem
        path: Path {
            startX: rad.width / 2 - rad.kartenB * 1.5
            startY: rad.height / 2
            PathAttribute {
                name: "gross"
                value: 0.5
            }
            PathAttribute {
                name: "kipp"
                value: 48
            }
            PathLine {
                x: rad.width / 2
                y: rad.height / 2
            }
            PathAttribute {
                name: "gross"
                value: 1
            }
            PathAttribute {
                name: "kipp"
                value: 0
            }
            PathLine {
                x: rad.width / 2 + rad.kartenB * 1.5
                y: rad.height / 2
            }
            PathAttribute {
                name: "gross"
                value: 0.5
            }
            PathAttribute {
                name: "kipp"
                value: -48
            }
        }
        Keys.onLeftPressed: decrementCurrentIndex()
        Keys.onRightPressed: incrementCurrentIndex()
        Keys.onReturnPressed: {
            fenster.nimm(fenster.gezeigt[currentIndex]);
            Flaechen.schliesse();
        }
        Keys.onSpacePressed: fenster.nimm(fenster.gezeigt[currentIndex])
        Keys.onPressed: e => {
            if (e.key === Qt.Key_F && fenster.gezeigt[currentIndex])
                fenster.favorit(fenster.gezeigt[currentIndex]);
        }
        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            property real rest: 0
            onWheel: e => {
                rest += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x;
                if (Math.abs(rest) >= 120) {
                    if (rest > 0)
                        rad.decrementCurrentIndex();
                    else
                        rad.incrementCurrentIndex();
                    rest = 0;
                }
            }
        }
        delegate: Item {
            id: karte
            required property var modelData
            required property int index
            readonly property bool vorn: PathView.isCurrentItem
            width: rad.kartenB
            height: rad.kartenH
            scale: PathView.gross ?? 0.5
            z: scale
            opacity: PathView.onPath ? 0.35 + 0.65 * scale : 0
            transform: Rotation {
                origin.x: karte.width / 2
                origin.y: karte.height / 2
                axis: Qt.vector3d(0, 1, 0)
                angle: karte.PathView.kipp ?? 0
            }
            Accessible.role: Accessible.Button
            Accessible.name: modelData.split("/").pop()
            Rectangle {
                anchors.fill: parent
                anchors.margins: -3
                radius: 6
                color: Bild.gewaehlt === karte.modelData ? Optik.akzent : Optik.linie
            }
            Rectangle {
                anchors.fill: parent
                color: Optik.grund
            }
            Image {
                anchors.fill: parent
                source: Bild.url(karte.modelData)
                // Klein geladen: 185 Bilder in voller Größe passen nicht in den Speicher.
                sourceSize: Qt.size(Math.round(rad.kartenB), 0)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            MouseArea {
                anchors.fill: parent
                onClicked: {
                    if (karte.vorn)
                        fenster.nimm(karte.modelData);
                    else
                        rad.currentIndex = karte.index;
                }
                onDoubleClicked: {
                    fenster.nimm(karte.modelData);
                    Flaechen.schliesse();
                }
            }
            Knopf {
                visible: karte.vorn
                anchors {
                    right: parent.right
                    bottom: parent.bottom
                    margins: 10
                }
                symbol: "favorite"
                aktiv: fenster.favoriten.indexOf(karte.modelData) >= 0
                Accessible.name: Sprache.t("Favorit", "Favourite")
                onGedrueckt: fenster.favorit(karte.modelData)
            }
        }
    }
}
