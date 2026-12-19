import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "../suche/Treffer.js" as Treffer

// Alle Programme als großes Gitter. Rechtsklick: ans Dock heften oder ausblenden.
Klappe {
    id: fenster

    readonly property int kachel: Math.max(84, Math.min(160, Einstellungen.wert("programme.groesse", 112)))
    readonly property var gruppen: [
        { id: "", de: "Alle", en: "All", k: [] },
        { id: "netz", de: "Internet", en: "Internet", k: ["Network", "WebBrowser", "Email", "Chat"] },
        { id: "buero", de: "Büro", en: "Office", k: ["Office"] },
        { id: "medien", de: "Medien", en: "Media", k: ["AudioVideo", "Audio", "Video"] },
        { id: "grafik", de: "Grafik", en: "Graphics", k: ["Graphics"] },
        { id: "code", de: "Entwicklung", en: "Development", k: ["Development"] },
        { id: "spiele", de: "Spiele", en: "Games", k: ["Game"] },
        { id: "system", de: "System", en: "System", k: ["System", "Settings", "Utility"] }
    ]
    readonly property var versteckt: Einstellungen.wert("programme.versteckt", [])
    readonly property var sichtbareGruppen: gruppen.filter(g => g.id === "" || Programme.alle.some(p => passt(p, g)))
    property string gruppe: ""
    readonly property var liste: {
        const frage = feld.text.trim();
        if (frage !== "")
            return Treffer.programme(Programme.alle, frage, 60, Einstellungen.wert("suche.genutzt", {}));
        const g = gruppen.find(x => x.id === gruppe);
        return Programme.alle.filter(p => p.id !== "orchard-programme" && versteckt.indexOf(p.id) < 0 && (gruppe === "" || passt(p, g)));
    }

    name: "programme"
    lage: "mitte"
    schleier: true
    breite: Math.min(1180, width * 0.8)
    readonly property int proReihe: Math.max(1, Math.floor((breite - 40) / kachel))
    // So hoch wie nötig; beim Tippen bleibt die Höhe stehen, damit nichts springt.
    hoehe: Math.min(760, height * 0.78, 130 + Math.max(2, Math.ceil(Programme.alle.length / proReihe)) * (kachel + 6))

    function passt(p, g) {
        return (p.categories ?? []).some(k => g.k.indexOf(k) >= 0);
    }
    function nimm(p) {
        if (!p)
            return;
        Flaechen.schliesse();
        Programme.starteGezaehlt(p);
    }
    onGeoeffnet: {
        feld.text = "";
        gruppe = "";
        menue.programm = null;
        gitter.currentIndex = 0;
        gitter.positionViewAtBeginning();
        feld.feld.forceActiveFocus();
    }
    onListeChanged: gitter.currentIndex = 0

    Suchfeld {
        id: feld
        anchors.horizontalCenter: parent.horizontalCenter
        y: 18
        width: Math.min(380, parent.width - 40)
        hinweis: Sprache.t("Programme suchen", "Search apps")
        onAngenommen: fenster.nimm(fenster.liste[gitter.currentIndex])
        feld.Keys.onPressed: e => {
            const alt = gitter.currentIndex;
            if (e.key === Qt.Key_Down)
                gitter.moveCurrentIndexDown();
            else if (e.key === Qt.Key_Up)
                gitter.moveCurrentIndexUp();
            else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Right && feld.text === "")
                gitter.moveCurrentIndexRight();
            else if (e.key === Qt.Key_Backtab || e.key === Qt.Key_Left && feld.text === "")
                gitter.moveCurrentIndexLeft();
            else
                return;
            e.accepted = true;
        }
    }
    Row {
        id: reihe
        anchors {
            top: feld.bottom
            topMargin: 12
            horizontalCenter: parent.horizontalCenter
        }
        visible: feld.text === ""
        height: visible ? 32 : 0
        spacing: 6
        Repeater {
            model: fenster.sichtbareGruppen
            Knopf {
                required property var modelData
                height: 32
                flach: true
                text: Sprache.t(modelData.de, modelData.en)
                aktiv: fenster.gruppe === modelData.id
                onGedrueckt: fenster.gruppe = modelData.id
            }
        }
    }
    GridView {
        id: gitter
        readonly property int reihen: Math.max(1, Math.floor((parent.width - 40) / fenster.kachel))
        anchors {
            top: reihe.bottom
            bottom: parent.bottom
            topMargin: 12
            bottomMargin: 14
            horizontalCenter: parent.horizontalCenter
        }
        width: reihen * fenster.kachel
        cellWidth: fenster.kachel
        cellHeight: fenster.kachel + 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: Bewegung.effekt
        highlight: Item {
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Optik.rundung * 0.8
                color: Qt.alpha(Optik.akzent, 0.28)
            }
        }
        model: ScriptModel {
            values: fenster.liste
        }
        delegate: Item {
            id: kachel
            required property var modelData
            required property int index
            width: fenster.kachel
            height: fenster.kachel + 6
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            Accessible.onPressAction: fenster.nimm(modelData)
            Rectangle {
                anchors.fill: parent
                anchors.margins: 4
                radius: Optik.rundung * 0.8
                color: Optik.beruehrt
                visible: maus.containsMouse
            }
            Image {
                id: bild
                anchors.horizontalCenter: parent.horizontalCenter
                y: 13
                width: Math.round(fenster.kachel * 0.5)
                height: width
                source: Programme.symbol(kachel.modelData)
                sourceSize: Qt.size(width * 2, height * 2)
                asynchronous: true
                scale: maus.pressed ? 0.9 : 1
                Behavior on scale {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            Schrift {
                anchors {
                    top: bild.bottom
                    topMargin: 7
                    left: parent.left
                    right: parent.right
                    margins: 8
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignTop
                wrapMode: Text.Wrap
                maximumLineCount: 2
                groesse: Optik.klein + 1
                text: kachel.modelData.name
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                onClicked: e => {
                    if (e.button === Qt.LeftButton) {
                        Klang.spiele("klick");
                        fenster.nimm(kachel.modelData);
                        return;
                    }
                    const p = mapToItem(menue.parent, e.x, e.y);
                    menue.programm = kachel.modelData;
                    menue.x = Math.min(p.x, menue.parent.width - menue.width - 10);
                    menue.y = Math.min(p.y, menue.parent.height - menue.height - 10);
                }
            }
        }
    }
    Schrift {
        anchors.centerIn: gitter
        visible: gitter.count === 0
        leise: true
        text: Sprache.t("Nichts gefunden.", "Nothing found.")
    }
    MouseArea {
        anchors.fill: parent
        visible: menue.visible
        acceptedButtons: Qt.AllButtons
        onPressed: menue.programm = null
    }
    Rectangle {
        id: menue
        property var programm: null
        readonly property bool fest: programm !== null && Einstellungen.wert("dock.angeheftet", []).indexOf(programm.id) >= 0
        readonly property bool weg: programm !== null && fenster.versteckt.indexOf(programm.id) >= 0
        visible: programm !== null
        width: 210
        height: eintraege.implicitHeight + 12
        radius: 12
        color: Optik.dunkel ? "#2a2c33" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        function schalte(pfad) {
            const id = programm.id, l = Einstellungen.wert(pfad, []);
            Einstellungen.setze(pfad, l.indexOf(id) >= 0 ? l.filter(x => x !== id) : l.concat([id]));
            programm = null;
        }
        Column {
            id: eintraege
            x: 6
            y: 6
            width: parent.width - 12
            Knopf {
                width: parent.width
                flach: true
                symbol: "keep"
                text: menue.fest ? Sprache.t("Vom Dock lösen", "Remove from dock") : Sprache.t("Ans Dock heften", "Pin to dock")
                onGedrueckt: menue.schalte("dock.angeheftet")
            }
            Knopf {
                width: parent.width
                flach: true
                symbol: menue.weg ? "visibility" : "visibility_off"
                text: menue.weg ? Sprache.t("Wieder zeigen", "Show again") : Sprache.t("Ausblenden", "Hide")
                onGedrueckt: menue.schalte("programme.versteckt")
            }
        }
    }
}
