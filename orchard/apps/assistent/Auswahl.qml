import QtQuick
import qs.dienste
import qs.bausteine

// Aufklappende Wahl von Anbieter und Modell. Modelle werden erst geladen, wenn sie hier gebraucht werden.
FocusScope {
    id: wurzel

    required property Leitung leitung
    property string gezeigt: ""
    readonly property var anbieter: leitung.anbieter.find(a => a.id === gezeigt) ?? null
    readonly property bool programm: anbieter !== null && (anbieter.art === "claude" || anbieter.art === "codex")
    // Beim Mac legt der Nutzer fest, welche Modelle hier stehen; leer heißt alle.
    readonly property var modelle: (leitung.modelle[gezeigt] ?? []).filter(m => !(anbieter?.angeboten?.length > 0) || anbieter.angeboten.includes(m)).filter(m => m.toLowerCase().includes(filter.text.trim().toLowerCase()))
    signal fertig

    anchors.fill: parent
    visible: false
    z: 50

    function auf() {
        filter.text = "";
        visible = true;
        zeige(leitung.wahl ? leitung.wahl.id : "");
        filter.feld.forceActiveFocus();
    }
    function zu() {
        visible = false;
        fertig();
    }
    function zeige(id) {
        gezeigt = id;
        if (id !== "" && !programm)
            leitung.ladeModelle(id);
    }
    function nimm(modell) {
        leitung.waehle(gezeigt, modell);
        zu();
    }
    Keys.onEscapePressed: zu()

    MouseArea {
        anchors.fill: parent
        onClicked: wurzel.zu()
        onWheel: e => e.accepted = true
    }
    Rectangle {
        x: 20
        y: 52
        width: Math.min(560, parent.width - 40)
        height: Math.min(360, parent.height - 80)
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        MouseArea {
            anchors.fill: parent
        }
        ListView {
            id: liste
            x: 8
            y: 8
            width: 220
            height: parent.height - 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.leitung.anbieter
            delegate: Item {
                id: eintrag
                required property var modelData
                width: ListView.view.width
                height: 40
                Reiter {
                    anchors.fill: parent
                    symbol: eintrag.modelData.art === "mac" ? "laptop" : eintrag.modelData.lokal ? "home" : "cloud"
                    text: eintrag.modelData.name
                    zusatz: eintrag.modelData.lokal ? Sprache.t("Lokal", "Local") : "Cloud"
                    an: wurzel.gezeigt === eintrag.modelData.id
                    onGewaehlt: wurzel.zeige(eintrag.modelData.id)
                }
            }
        }
        Rectangle {
            x: 236
            width: 1
            height: parent.height
            color: Optik.linie
        }
        Item {
            x: 246
            y: 10
            width: parent.width - x - 10
            height: parent.height - 20
            Suchfeld {
                id: filter
                width: parent.width
                hinweis: Sprache.t("Modell suchen oder eintippen", "Search or type a model")
                onAngenommen: {
                    const m = wurzel.modelle.length > 0 ? wurzel.modelle[0] : text.trim();
                    if (m !== "" || wurzel.programm)
                        wurzel.nimm(m);
                }
            }
            ListView {
                anchors {
                    top: filter.bottom
                    topMargin: 8
                    bottom: parent.bottom
                }
                width: parent.width
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.modelle
                delegate: Reiter {
                    required property string modelData
                    width: ListView.view.width
                    symbol: wurzel.leitung.istLokal(wurzel.anbieter ?? {}, modelData) ? "memory" : "cloud"
                    text: modelData
                    an: wurzel.leitung.modell === modelData && wurzel.leitung.wahl?.id === wurzel.gezeigt
                    onGewaehlt: wurzel.nimm(modelData)
                }
            }
            Column {
                y: 56
                width: parent.width
                spacing: 12
                visible: wurzel.modelle.length === 0
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    text: wurzel.programm ? Sprache.t("Ohne Eingabe wird das Modell benutzt, das dort eingestellt ist.", "Leave this empty to use the model set there.") : wurzel.leitung.modellFehler !== "" ? wurzel.leitung.modellFehler : wurzel.leitung.modelle[wurzel.gezeigt] === undefined ? Sprache.t("Lädt …", "Loading …") : filter.text.trim() !== "" ? Sprache.t("Enter nimmt genau diesen Namen.", "Enter uses exactly this name.") : Sprache.t("Hier ist noch kein Modell vorhanden.", "There is no model here yet.")
                }
                Knopf {
                    visible: wurzel.programm
                    aktiv: true
                    text: Sprache.t("Benutzen", "Use")
                    onGedrueckt: wurzel.nimm(filter.text.trim())
                }
            }
        }
    }
}
