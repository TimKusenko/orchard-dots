import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine

FloatingWindow {
    id: fenster

    property string seite: "aussehen"
    readonly property bool sucht: suche.text.trim() !== ""
    readonly property var aktuell: Seiten.liste.find(s => s.id === seite) ?? Seiten.liste[0]
    // Gruppen: jede Überschrift beginnt eine neue Karte.
    readonly property var gruppen: {
        const l = [], selten = [];
        for (const p of sucht ? Seiten.suche(suche.text) : aktuell.punkte) {
            if (p.mehr && !sucht) {
                selten.push(p);
                continue;
            }
            if (p.art === "gruppe" || l.length === 0)
                l.push({ kopf: p.art === "gruppe" ? p : null, punkte: [] });
            if (p.art !== "gruppe")
                l[l.length - 1].punkte.push(p);
        }
        // Selten Gebrauchtes sammelt sich zugeklappt am Ende der Seite.
        if (selten.length > 0)
            l.push({ kopf: { de: "Mehr", en: "More" }, punkte: selten, mehr: true });
        return l.filter(g => g.punkte.length > 0 || g.kopf === null);
    }

    // Flaechen.seite darf „leiste" oder „leiste/leiste.hoehe" heißen; das Zweite hebt die Zeile hervor.
    property string ziel: ""
    function springe() {
        const t = Flaechen.seite.split("/");
        if (t[0] !== "" && Seiten.liste.some(s => s.id === t[0]))
            seite = t[0];
        ziel = t[1] ?? "";
    }
    Component.onCompleted: springe()
    Connections {
        target: Flaechen
        function onSeiteChanged() {
            if (Flaechen.offen === "einstellungen" && Flaechen.seite !== "")
                fenster.springe();
        }
    }
    property bool mehrOffen: false
    onSeiteChanged: {
        rolle.contentY = 0;
        mehrOffen = false;
    }

    title: Sprache.t("Einstellungen", "Settings")
    implicitWidth: 960
    implicitHeight: 660
    minimumSize: Qt.size(640, 420)
    color: "transparent"
    onVisibleChanged: if (!visible && Flaechen.offen === "einstellungen")
        Flaechen.schliesse()

    // Während eine neue Taste aufgenommen wird, darf Hyprland die alten Kürzel nicht auslösen.
    ShortcutInhibitor {
        window: fenster
        enabled: fenster.seite === "tasten" || fenster.sucht
    }

    FensterGrund {
        anchors.fill: parent
    }
    Karte {
        id: rand
        x: 12
        y: 12
        width: 226
        height: parent.height - 24
        radius: Optik.kartenRundung + 2
        Suchfeld {
            id: suche
            x: 10
            y: 10
            width: parent.width - 20
            hinweis: Sprache.t("Suchen", "Search")
            feld.Keys.onEscapePressed: text === "" ? Flaechen.schliesse() : text = ""
        }
        ListView {
            id: seitenListe
            anchors {
                fill: parent
                topMargin: 54
                leftMargin: 8
                rightMargin: 8
                bottomMargin: 8
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Seiten.liste
            currentIndex: Seiten.liste.findIndex(s => s.id === fenster.seite)
            delegate: SeitenReiter {
                required property var modelData
                required property int index
                width: ListView.view.width
                kopf: index > 0 && Seiten.liste[index - 1].bereich === modelData.bereich ? "" : Sprache.t(Seiten.bereiche[modelData.bereich][0], Seiten.bereiche[modelData.bereich][1])
                symbol: modelData.symbol
                farbe: modelData.farbe
                text: Sprache.t(modelData.de, modelData.en)
                an: fenster.seite === modelData.id && !fenster.sucht
                onGewaehlt: {
                    suche.text = "";
                    fenster.ziel = "";
                    fenster.seite = modelData.id;
                }
            }
        }
    }
    Flickable {
        id: rolle
        anchors {
            fill: parent
            leftMargin: rand.width + 24
        }
        contentHeight: spalte.height + 32
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            x: Math.max(8, Math.round((rolle.width - width) / 2) - 4)
            width: Math.min(rolle.width - 28, 900)
            topPadding: 18
            spacing: 10

            RowLayout {
                width: parent.width
                height: 44
                spacing: 12
                Rectangle {
                    Layout.preferredWidth: 38
                    Layout.preferredHeight: 38
                    radius: 12
                    visible: !fenster.sucht
                    color: fenster.aktuell.farbe
                    Symbol {
                        anchors.centerIn: parent
                        name: fenster.aktuell.symbol
                        groesse: 22
                        voll: true
                        color: "#ffffff"
                    }
                }
                Schrift {
                    Layout.fillWidth: true
                    text: fenster.sucht ? Sprache.t("Treffer", "Results") : Sprache.t(fenster.aktuell.de, fenster.aktuell.en)
                    groesse: 23
                    font.weight: Font.Bold
                }
                Knopf {
                    visible: !fenster.sucht && fenster.aktuell.punkte.some(p => p.w)
                    symbol: "undo"
                    text: Sprache.t("Seite zurücksetzen", "Reset page")
                    onGedrueckt: {
                        for (const p of fenster.aktuell.punkte)
                            if (p.w)
                                Einstellungen.zuruecksetzen(p.w);
                    }
                }
            }
            Schrift {
                visible: fenster.sucht && fenster.gruppen.length === 0
                leise: true
                text: Sprache.t("Nichts gefunden.", "Nothing found.")
            }
            Repeater {
                model: fenster.gruppen
                Column {
                    id: gruppe
                    required property var modelData
                    width: spalte.width
                    spacing: 6
                    readonly property bool zu: (gruppe.modelData.mehr ?? false) && !fenster.mehrOffen && !gruppe.modelData.punkte.some(p => p.w === fenster.ziel)
                    Schrift {
                        visible: gruppe.modelData.kopf !== null && !gruppe.modelData.mehr
                        topPadding: 8
                        leftPadding: 6
                        font.weight: Font.DemiBold
                        text: gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : ""
                    }
                    Reiter {
                        visible: gruppe.modelData.mehr ?? false
                        width: parent.width
                        symbol: gruppe.zu ? "expand_more" : "expand_less"
                        text: gruppe.zu ? Sprache.t("Mehr Einstellungen", "More settings") + " (" + gruppe.modelData.punkte.length + ")" : Sprache.t("Weniger zeigen", "Show less")
                        onGewaehlt: fenster.mehrOffen = !fenster.mehrOffen
                    }
                    Karte {
                        width: parent.width
                        height: zeilen.height
                        visible: zeilen.height > 0 && !gruppe.zu
                        Column {
                            id: zeilen
                            width: parent.width
                            Repeater {
                                model: gruppe.modelData.punkte
                                Punkt {
                                    id: zeile
                                    required property var modelData
                                    width: zeilen.width
                                    p: modelData
                                    gesucht: fenster.ziel !== "" && modelData.w === fenster.ziel
                                    Component.onCompleted: if (gesucht)
                                        Qt.callLater(() => rolle.contentY = Math.max(0, Math.min(rolle.contentHeight - rolle.height, zeile.mapToItem(spalte, 0, 0).y - 120)))
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
