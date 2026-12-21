import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.dienste
import qs.bausteine

// Equalizer: Kurve mit zehn Griffen zum Ziehen, Vorlagen, Balance, Mono, Schalter.
// obenLinks: so viel Platz bleibt oben links frei (für einen Umschalter daneben).
Item {
    id: wurzel

    property real obenLinks: 0
    readonly property bool an: Klangregler.an
    readonly property var b: Klangregler.baender
    readonly property bool sichtbar: visible && (QsWindow.window?.visible ?? true)
    property string neuName: ""
    property bool speichert: false

    implicitWidth: 600
    implicitHeight: 226
    // Selbst merken, ob gemeldet: beim Zerstören ist das Fenster oft schon unsichtbar.
    property bool _gemeldet: false
    function _melde() {
        if (sichtbar === _gemeldet)
            return;
        _gemeldet = sichtbar;
        Klangregler.zuschauer += _gemeldet ? 1 : -1;
    }
    onSichtbarChanged: _melde()
    Component.onCompleted: _melde()
    Component.onDestruction: if (_gemeldet)
        Klangregler.zuschauer--

    // Oben rechts: Balance, Mono, Schalter.
    Row {
        id: oben
        anchors.right: parent.right
        height: 34
        spacing: 14
        Row {
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: "L"
                leise: true
                groesse: Optik.klein
            }
            // Balance: Mitte ist gerastet, Doppelklick stellt zurück.
            Item {
                id: balance
                anchors.verticalCenter: parent.verticalCenter
                width: 96
                height: 20
                activeFocusOnTab: true
                Accessible.role: Accessible.Slider
                Accessible.name: Sprache.t("Balance", "Balance")
                Keys.onLeftPressed: Klangregler.setzeBalance(Klangregler.balance - 0.1)
                Keys.onRightPressed: Klangregler.setzeBalance(Klangregler.balance + 0.1)
                property real hand: Klangregler.balance
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 4
                    radius: 2
                    color: Optik.beruehrt
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 2
                    height: 10
                    radius: 1
                    color: Optik.leise
                }
                Rectangle {
                    x: (balance.hand + 1) / 2 * (parent.width - width)
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: 14
                    radius: 7
                    color: Optik.akzent
                    border.width: balance.activeFocus ? 2 : 0
                    border.color: Optik.text
                }
                MouseArea {
                    anchors.fill: parent
                    anchors.margins: -6
                    preventStealing: true
                    function wert(x) {
                        const v = (x - 6 - 7) / (balance.width - 14) * 2 - 1;
                        return Math.abs(v) < 0.08 ? 0 : Math.max(-1, Math.min(1, v));
                    }
                    onPressed: e => balance.hand = wert(e.x)
                    onPositionChanged: e => balance.hand = wert(e.x)
                    onReleased: Klangregler.setzeBalance(balance.hand)
                    onDoubleClicked: Klangregler.setzeBalance(0)
                }
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: "R"
                leise: true
                groesse: Optik.klein
            }
        }
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            height: 28
            symbol: "hearing"
            symbolGroesse: 16
            text: "Mono"
            aktiv: Klangregler.mono
            onGedrueckt: Klangregler.setzeMono(!Klangregler.mono)
            Accessible.name: Sprache.t("Mono: beide Ohren hören dasselbe", "Mono: both ears hear the same")
        }
    }

    // Vorlagen, dann die eigenen, am Ende „Speichern".
    Row {
        id: schalter
        anchors.right: parent.right
        y: 46
        height: 30
        spacing: 8
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.an ? Sprache.t("An", "On") : Sprache.t("Aus", "Off")
            leise: !wurzel.an
            font.weight: Font.DemiBold
        }
        Schalter {
            anchors.verticalCenter: parent.verticalCenter
            an: wurzel.an
            name: Sprache.t("Equalizer", "Equalizer")
            onUmgeschaltet: neu => Klangregler.schalte(neu)
        }
    }
    Flickable {
        id: vorlagen
        y: 46
        width: schalter.x - 12
        height: 30
        contentWidth: pillen.width
        flickableDirection: Flickable.HorizontalFlick
        interactive: contentWidth > width
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        Row {
            id: pillen
            spacing: 6
            Repeater {
                model: Klangregler.vorlagen.map(v => ({ id: v.id, text: Sprache.t(v.de, v.en), eigen: false })).concat(Klangregler.eigene.map(e => ({ id: "eigen:" + e.name, text: e.name, eigen: true })))
                Knopf {
                    required property var modelData
                    height: 30
                    text: modelData.text
                    aktiv: wurzel.an && Klangregler.vorlage === modelData.id
                    onGedrueckt: Klangregler.nimmVorlage(modelData.id)
                    onRechts: if (modelData.eigen)
                        Klangregler.vergiss(modelData.id.slice(6))
                    Accessible.description: modelData.eigen ? Sprache.t("Rechtsklick löscht", "Right-click deletes") : ""
                }
            }
            Knopf {
                visible: !wurzel.speichert && Klangregler.vorlage === ""
                height: 30
                symbol: "add"
                text: Sprache.t("Speichern", "Save")
                flach: true
                onGedrueckt: {
                    wurzel.speichert = true;
                    feld.feld.forceActiveFocus();
                }
            }
            Suchfeld {
                id: feld
                visible: wurzel.speichert
                width: 170
                height: 30
                symbol: "bookmark_add"
                hinweis: Sprache.t("Name, dann Enter", "Name, then Enter")
                onAngenommen: {
                    Klangregler.speichere(text);
                    text = "";
                    wurzel.speichert = false;
                }
            }
        }
    }

    // Kurve: wie der Filter wirklich klingt, nicht nur Linien zwischen den Griffen.
    Item {
        id: feldK
        y: 88
        width: parent.width
        height: parent.height - y - 20
        opacity: wurzel.an ? 1 : 0.5
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        readonly property real links: 22
        readonly property real breit: width - 2 * links
        readonly property real mitte: height / 2
        readonly property real hubPx: height / 2 - 9
        function xVon(f) {
            return links + Math.log(f / 31) / Math.log(16000 / 31) * breit;
        }
        function yVon(db) {
            return mitte - Math.max(-12, Math.min(12, db)) / 12 * hubPx;
        }
        readonly property var punkte: {
            const l = [];
            for (let i = 0; i <= 72; i++) {
                const f = 31 * Math.pow(16000 / 31, i / 72);
                l.push(Qt.point(xVon(f), yVon(Klangregler.antwort(f, wurzel.b))));
            }
            return l;
        }
        // Hilfslinien bei +12, 0, −12 dB
        Repeater {
            model: [-12, 0, 12]
            Rectangle {
                required property int modelData
                x: feldK.links
                y: feldK.yVon(modelData)
                width: feldK.breit
                height: 1
                color: modelData === 0 ? Optik.linie : Qt.alpha(Optik.linie, Optik.linie.a * 0.5)
            }
        }
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 0
                    y1: 0
                    x2: 0
                    y2: feldK.height
                    GradientStop { position: 0; color: Qt.alpha(Optik.akzent, 0.32) }
                    GradientStop { position: 0.5; color: Qt.alpha(Optik.akzent, 0.08) }
                    GradientStop { position: 1; color: Qt.alpha(Optik.akzent, 0.32) }
                }
                PathPolyline {
                    path: [Qt.point(feldK.links, feldK.mitte)].concat(feldK.punkte).concat([Qt.point(feldK.links + feldK.breit, feldK.mitte)])
                }
            }
            ShapePath {
                strokeColor: Optik.akzent
                strokeWidth: 3
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                PathPolyline {
                    path: feldK.punkte
                }
            }
        }
        Repeater {
            model: 10
            Item {
                id: band
                required property int index
                readonly property real db: wurzel.b[index] ?? 0
                readonly property bool aktiv: zug.pressed || zug.containsMouse
                x: feldK.xVon(Klangregler.frequenzen[index]) - width / 2
                width: feldK.breit / 9
                height: feldK.height
                activeFocusOnTab: true
                Accessible.role: Accessible.Slider
                Accessible.name: Klangregler.frequenzen[index] + " Hz"
                Keys.onUpPressed: {
                    Klangregler.ziehe(index, db + 1);
                    Klangregler.lasseLos();
                }
                Keys.onDownPressed: {
                    Klangregler.ziehe(index, db - 1);
                    Klangregler.lasseLos();
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: feldK.yVon(band.db) - height / 2
                    width: band.aktiv || band.activeFocus ? 18 : 14
                    height: width
                    radius: width / 2
                    color: Optik.akzent
                    border.width: 2
                    border.color: band.activeFocus ? Optik.text : Qt.rgba(1, 1, 1, 0.85)
                    Behavior on width {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Schrift {
                    visible: band.aktiv || band.activeFocus
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: band.db > 4 ? feldK.yVon(band.db) + 13 : feldK.yVon(band.db) - 30
                    text: (band.db > 0 ? "+" : "") + band.db.toLocaleString(Sprache.gebiet, "f", band.db % 1 ? 1 : 0) + " dB"
                    groesse: Optik.klein
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
                MouseArea {
                    id: zug
                    anchors.fill: parent
                    hoverEnabled: true
                    preventStealing: true
                    cursorShape: Qt.SizeVerCursor
                    function db(y) {
                        return (feldK.mitte - y) / feldK.hubPx * 12;
                    }
                    onPressed: e => Klangregler.ziehe(band.index, db(e.y))
                    onPositionChanged: e => {
                        if (pressed)
                            Klangregler.ziehe(band.index, db(e.y));
                    }
                    onReleased: {
                        Klangregler.lasseLos();
                        if (!Klangregler.an)
                            Klangregler.schalte(true);
                    }
                    onDoubleClicked: {
                        Klangregler.ziehe(band.index, 0);
                        Klangregler.lasseLos();
                    }
                    onWheel: e => {
                        Klangregler.ziehe(band.index, band.db + (e.angleDelta.y > 0 ? 0.5 : -0.5));
                        Klangregler.lasseLos();
                    }
                }
            }
        }
    }
    Repeater {
        model: ["31", "62", "125", "250", "500", "1k", "2k", "4k", "8k", "16k"]
        Schrift {
            required property string modelData
            required property int index
            x: feldK.xVon(Klangregler.frequenzen[index]) - width / 2
            y: wurzel.height - 16
            text: modelData
            leise: true
            groesse: Optik.klein - 1
        }
    }
    Schrift {
        visible: Klangregler.meldung !== ""
        anchors.centerIn: feldK
        width: parent.width - 60
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        text: Klangregler.meldung
        color: Optik.warnung
    }
}
