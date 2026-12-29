import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Farbe.js" as Farbe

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

    function ansicht(a) {
        const o = ordner;
        if (Einstellungen.wert("dateien.ansichtJeOrdner", true) && !o.papierkorb && !o.sammlung && !o.archiv && !o.sucht) {
            o.anpassung = Object.assign({}, o.anpassung, { ansicht: a });
            merken.rufe(["orchard-dateien", "anpassen", "-"], Pfad.json({ pfad: o.pfad, ansicht: a }));
        }
        Einstellungen.setze("dateien.ansicht", a); // neue Ordner zeigen sich so, wie zuletzt gewählt
        fertig();
    }
    Ruf {
        id: merken
        reihe: true
    }
    function tippe() {
        tippt = true;
        eingabe.text = ordner.papierkorb || ordner.sammlung || ordner.archiv ? "" : ordner.pfad;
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
            enabled: !wurzel.ordner.papierkorb && !wurzel.ordner.sammlung && wurzel.ordner.pfad !== "/"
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
                let p = wurzel.ordner.pfad;
                if (p === "papierkorb:")
                    return [{ name: Sprache.t("Papierkorb", "Trash"), pfad: p }];
                if (p === "zuletzt:")
                    return [{ name: Sprache.t("Zuletzt benutzt", "Recents"), pfad: p }];
                if (p.startsWith("markiert:"))
                    return [{ name: Sprache.t(Farbe.de(p.slice(9)), Farbe.en(p.slice(9))), pfad: p }];
                // Im Archiv: erst der Weg zum Archiv, dann das Archiv, dann der Weg darin.
                let innen = [];
                if (wurzel.ordner.archiv) {
                    const d = wurzel.ordner.archivDatei;
                    innen = p.slice(7 + d.length + 1).split("/").filter(t => t !== "");
                    p = d;
                }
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
                if (wurzel.ordner.archiv) {
                    bis = "archiv:" + p + "!";
                    l[l.length - 1].pfad = bis;
                    for (const t of innen) {
                        bis = bis + "/" + t;
                        l.push({ name: t, pfad: bis });
                    }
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
                    width: Math.min(220, name_.implicitWidth + 16 + (anfang.visible ? 22 : 0))
                    height: 28
                    radius: 8
                    color: ablage.containsDrag ? Qt.alpha(Optik.akzent, 0.4) : maus.containsMouse ? Optik.beruehrt : "transparent"
                    Symbol {
                        // vorne ein Zeichen für den Anfang des Wegs: Haus, Rechner, Papierkorb …
                        id: anfang
                        visible: teil.index === 0
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        groesse: 16
                        color: Optik.leise
                        name: {
                            const p = teil.modelData.pfad;
                            return p === "papierkorb:" ? "delete" : p === "zuletzt:" ? "schedule" : p.startsWith("markiert:") ? "label" : p === "/" ? "computer" : "home";
                        }
                    }
                    Schrift {
                        id: name_
                        anchors.fill: parent
                        anchors.leftMargin: anfang.visible ? 30 : 8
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
                        enabled: !wurzel.ordner.papierkorb && !wurzel.ordner.sammlung && !teil.modelData.pfad.startsWith("archiv:")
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
        visible: !wurzel.ordner.papierkorb && !wurzel.ordner.sammlung && !wurzel.ordner.archiv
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
        // Ansicht: Symbole, Liste, Spalten – je Ordner gemerkt (Einstellung), sonst für alle.
        Rectangle {
            id: wahl
            anchors.verticalCenter: parent.verticalCenter
            width: wahlReihe.width + 6
            height: 34
            radius: 10
            color: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055) // im Hellen sonst weiß auf weiß
            Row {
                id: wahlReihe
                x: 3
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Repeater {
                    model: [["symbole", "grid_view", "Symbole", "Icons"], ["liste", "view_list", "Liste", "List"], ["spalten", "view_column", "Spalten", "Columns"]]
                    Rectangle {
                        id: knopf
                        required property var modelData
                        readonly property bool an: wurzel.ordner.ansicht === modelData[0]
                        readonly property bool geht: modelData[0] !== "spalten" || !(wurzel.ordner.sucht || wurzel.ordner.papierkorb || wurzel.ordner.sammlung || wurzel.ordner.archiv)
                        width: 34
                        height: 28
                        radius: 8
                        opacity: geht ? 1 : 0.35
                        color: an ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.95)) : wahlMaus.containsMouse ? Optik.beruehrt : "transparent"
                        Accessible.role: Accessible.RadioButton
                        Accessible.name: Sprache.t(modelData[2], modelData[3])
                        Accessible.checked: an
                        Symbol {
                            anchors.centerIn: parent
                            name: knopf.modelData[1]
                            groesse: 18
                            color: knopf.an ? Optik.text : Optik.leise
                        }
                        MouseArea {
                            id: wahlMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: knopf.geht
                            onClicked: wurzel.ansicht(knopf.modelData[0])
                        }
                    }
                }
            }
        }
        // Infobereich rechts ein/aus (Strg+I) – im selben Stil wie die Ansichtswahl daneben
        Rectangle {
            id: infoKnopf
            readonly property bool an: Einstellungen.wert("dateien.infobereich", false)
            anchors.verticalCenter: parent.verticalCenter
            width: 40
            height: 34
            radius: 10
            color: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055) // im Hellen sonst weiß auf weiß
            Accessible.role: Accessible.CheckBox
            Accessible.name: Sprache.t("Infobereich (Strg+I)", "Info pane (Ctrl+I)")
            Accessible.checked: an
            Rectangle {
                anchors.centerIn: parent
                width: 34
                height: 28
                radius: 8
                color: infoKnopf.an ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.95)) : infoMaus.containsMouse ? Optik.beruehrt : "transparent"
                Symbol {
                    anchors.centerIn: parent
                    name: "info"
                    voll: infoKnopf.an
                    groesse: 18
                    color: infoKnopf.an ? Optik.akzent : Optik.leise
                }
            }
            MouseArea {
                id: infoMaus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: {
                    Einstellungen.setze("dateien.infobereich", !infoKnopf.an);
                    wurzel.fertig();
                }
            }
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
