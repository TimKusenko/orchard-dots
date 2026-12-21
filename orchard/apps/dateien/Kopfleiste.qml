import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// Zurück, Vor, Hoch, Pfad zum Klicken oder Eintippen, Suche, Ansicht.
Item {
    id: wurzel

    required property var ordner
    property bool tippt: false
    property alias suchfeld: suche
    signal fertig       // Tastatur zurück zu den Dateien
    signal menue(real x, real y)
    signal abgelegt(var daten, string ziel, real x, real y)

    height: 52

    function tippe() {
        tippt = true;
        eingabe.text = ordner.papierkorb ? "" : ordner.pfad;
        eingabe.feld.forceActiveFocus();
        eingabe.feld.selectAll();
    }

    Row {
        id: links
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 4
        Knopf {
            flach: true
            symbol: "arrow_back"
            enabled: wurzel.ordner.kannZurueck
            Accessible.name: Sprache.t("Zurück", "Back")
            onGedrueckt: wurzel.ordner.springe(-1)
        }
        Knopf {
            flach: true
            symbol: "arrow_forward"
            enabled: wurzel.ordner.kannVor
            Accessible.name: Sprache.t("Vor", "Forward")
            onGedrueckt: wurzel.ordner.springe(1)
        }
        Knopf {
            flach: true
            symbol: "arrow_upward"
            enabled: !wurzel.ordner.papierkorb && wurzel.ordner.pfad !== "/"
            Accessible.name: Sprache.t("Eine Ebene höher", "Up one level")
            onGedrueckt: wurzel.ordner.hoch()
        }
    }

    Rectangle {
        id: pfadleiste
        visible: !wurzel.tippt
        anchors {
            left: links.right
            right: suche.left
            leftMargin: 8
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        height: 36
        radius: Math.min(height / 2, Optik.rundung * 0.7)
        color: Optik.erhoben
        clip: true
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onClicked: wurzel.tippe()
        }
        ListView {
            id: teile
            readonly property string heim: Quickshell.env("HOME") || ""
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            orientation: ListView.Horizontal
            interactive: false
            width: parent.width
            model: {
                const p = wurzel.ordner.pfad;
                if (p === "papierkorb:")
                    return [{ name: Sprache.t("Papierkorb", "Trash"), pfad: p }];
                const l = [];
                let start = "/";
                if (heim !== "" && Pfad.in_(p, heim)) {
                    l.push({ name: Sprache.t("Persönlicher Ordner", "Home"), pfad: heim });
                    start = heim;
                } else
                    l.push({ name: "/", pfad: "/" });
                let bis = start;
                for (const t of p.slice(start.length).split("/").filter(t => t !== "")) {
                    bis = Pfad.kind(bis, t);
                    l.push({ name: t, pfad: bis });
                }
                return l;
            }
            onCountChanged: Qt.callLater(positionViewAtEnd)
            onWidthChanged: Qt.callLater(positionViewAtEnd)
            delegate: Row {
                id: teil
                required property var modelData
                required property int index
                height: 36
                Symbol {
                    visible: teil.index > 0
                    height: parent.height
                    name: "chevron_right"
                    groesse: 16
                    color: Optik.leise
                }
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(220, name_.implicitWidth + 16)
                    height: 28
                    radius: 8
                    color: ablage.containsDrag ? Qt.alpha(Optik.akzent, 0.4) : maus.containsMouse ? Optik.beruehrt : "transparent"
                    Schrift {
                        id: name_
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        text: Pfad.zeige(teil.modelData.name)
                        elide: Text.ElideMiddle
                        font.weight: teil.index === teile.count - 1 ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: {
                            if (teil.index === teile.count - 1 && !wurzel.ordner.sucht)
                                wurzel.tippe();
                            else {
                                const naechster = teile.model[teil.index + 1];
                                wurzel.ordner.gehe(teil.modelData.pfad, naechster ? Pfad.name(naechster.pfad) : "");
                                wurzel.fertig();
                            }
                        }
                    }
                    DropArea {
                        id: ablage
                        anchors.fill: parent
                        enabled: !wurzel.ordner.papierkorb
                        keys: ["text/uri-list"]
                        onDropped: d => wurzel.nimm(d, teil.modelData.pfad, ablage)
                    }
                }
            }
        }
    }
    function nimm(d, ziel, von) {
        const uris = d.getDataAsString("text/uri-list").split(/\r?\n/).filter(u => u.startsWith("file:"));
        const p = von.mapToItem(wurzel, d.x, d.y);
        d.accept(Qt.CopyAction);
        if (uris.length > 0)
            wurzel.abgelegt(uris, ziel, p.x, p.y);
    }
    Suchfeld {
        id: eingabe
        visible: wurzel.tippt
        anchors.fill: pfadleiste
        symbol: "folder"
        hinweis: Sprache.t("Pfad, zum Beispiel ~/Dokumente", "Path, for example ~/Documents")
        onAngenommen: {
            const p = text.trim();
            wurzel.tippt = false;
            if (p.startsWith("/") || p.startsWith("~") || p.startsWith("file://"))
                wurzel.ordner.gehe(p);
            wurzel.fertig();
        }
        Keys.onEscapePressed: {
            wurzel.tippt = false;
            wurzel.fertig();
        }
        feld.onActiveFocusChanged: if (!feld.activeFocus)
            wurzel.tippt = false
    }

    Suchfeld {
        id: suche
        anchors {
            right: rechts.left
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        width: Math.max(120, Math.min(220, wurzel.width * 0.24))
        height: 32
        visible: !wurzel.ordner.papierkorb
        hinweis: Sprache.t("Suchen", "Search")
        onTextChanged: if (wurzel.ordner.filter !== text)
            wurzel.ordner.filter = text
        onAngenommen: wurzel.ordner.suche()
        Keys.onEscapePressed: {
            text = "";
            wurzel.fertig();
        }
        Keys.onDownPressed: wurzel.fertig()
        Connections {
            target: wurzel.ordner
            function onFilterChanged() {
                if (suche.text !== wurzel.ordner.filter)
                    suche.text = wurzel.ordner.filter;
            }
        }
    }
    Row {
        id: rechts
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 4
        Knopf {
            readonly property bool liste: Einstellungen.wert("dateien.ansicht", "symbole") === "liste"
            flach: true
            symbol: liste ? "grid_view" : "view_list"
            Accessible.name: liste ? Sprache.t("Als Symbole", "As icons") : Sprache.t("Als Liste", "As list")
            onGedrueckt: Einstellungen.setze("dateien.ansicht", liste ? "symbole" : "liste")
        }
        Knopf {
            id: mehr
            flach: true
            symbol: "more_vert"
            Accessible.name: Sprache.t("Mehr", "More")
            onGedrueckt: wurzel.menue(mehr.mapToItem(wurzel, 0, 0).x, 48)
        }
    }
}
