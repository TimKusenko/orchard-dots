import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

FloatingWindow {
    id: fenster

    property string seite: "aussehen"
    readonly property bool sucht: suche.text.trim() !== ""
    readonly property var aktuell: Seiten.liste.find(s => s.id === seite) ?? Seiten.liste[0]
    readonly property var treffer: sucht ? Seiten.suche(suche.text) : []
    // Gruppen: jede Überschrift beginnt eine neue Karte. Beim Suchen ist jede Seite eine Gruppe.
    readonly property var gruppen: {
        if (sucht)
            return treffer.map(t => ({ kopf: { de: t.de, en: t.en }, seite: t, punkte: t.punkte }));
        const l = [], selten = [];
        for (const p of aktuell.punkte) {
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
        zeige(t[0] !== "" && Seiten.liste.some(s => s.id === t[0]) ? t[0] : seite, t[1] ?? "");
    }
    // Aus der Suche zur Seite springen; die gesuchte Zeile leuchtet kurz auf.
    function zeige(seiteId, w) {
        ziel = w ?? "";
        suche.text = "";
        seite = seiteId;
        const s = Seiten.liste.find(x => x.id === seiteId);
        if (ziel !== "" && s && s.punkte.some(p => p.w === ziel && p.mehr))
            mehrOffen = true;
        ziehAus.restart();
    }
    Timer {
        id: ziehAus
        interval: 2200
        onTriggered: fenster.ziel = ""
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
    // Wer die Einstellungen öffnet, kann gleich tippen: der erste Buchstabe landet in der Suche.
    onVisibleChanged: if (visible)
        Qt.callLater(() => suche.feld.forceActiveFocus())
    onSeiteChanged: {
        rolle.contentY = 0;
        mehrOffen = false;
    }

    title: Sprache.t("Einstellungen", "Settings")
    implicitWidth: 960
    implicitHeight: 660
    minimumSize: Qt.size(640, 420)
    color: "transparent"
    Connections {
        target: fenster
        function onVisibleChanged() {
            if (!fenster.visible && Flaechen.offen === "einstellungen")
                Flaechen.schliesse();
        }
    }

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
        // Fensterknöpfe wie in jedem Orchard-Programm; Schließen schließt die Einstellungen.
        Fensterknoepfe {
            x: 14
            y: 14
            eigenesSchliessen: true
            onSchliessen: Flaechen.schliesse()
        }
        Suchfeld {
            id: suche
            x: 10
            y: 38
            width: parent.width - 20
            hinweis: Sprache.t("Suchen", "Search")
            feld.Keys.onEscapePressed: text === "" ? Flaechen.schliesse() : text = ""
            onAngenommen: if (fenster.treffer.length > 0)
                fenster.zeige(fenster.treffer[0].seite, fenster.treffer[0].punkte[0].w)
        }
        ListView {
            id: seitenListe
            anchors {
                fill: parent
                topMargin: 82
                leftMargin: 8
                rightMargin: 8
                bottomMargin: 8
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Seiten.liste
            currentIndex: Seiten.liste.findIndex(s => s.id === fenster.seite)
            // Zur gewählten Seite rollen, in fester kurzer Zeit (sonst kriecht die Liste mit 400 px/s hinterher).
            highlightMoveVelocity: -1
            highlightMoveDuration: Bewegung.effekt
            delegate: SeitenReiter {
                required property var modelData
                required property int index
                width: ListView.view.width
                kopf: index > 0 && Seiten.liste[index - 1].bereich === modelData.bereich ? "" : Sprache.t(Seiten.bereiche[modelData.bereich][0], Seiten.bereiche[modelData.bereich][1])
                symbol: modelData.symbol
                seite: modelData.id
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
                SeitenSymbol {
                    visible: !fenster.sucht
                    groesse: 32
                    seite: fenster.aktuell.id
                    farbe: fenster.aktuell.farbe
                }
                Schrift {
                    Layout.fillWidth: true
                    text: fenster.sucht ? Sprache.t("Treffer", "Results") + " (" + fenster.treffer.reduce((n, t) => n + t.punkte.length, 0) + ")" : Sprache.t(fenster.aktuell.de, fenster.aktuell.en)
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
                        visible: gruppe.modelData.kopf !== null && !gruppe.modelData.mehr && !gruppe.modelData.seite
                        topPadding: 8
                        leftPadding: 6
                        font.weight: Font.DemiBold
                        text: gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : ""
                    }
                    // Suchtreffer: Seite als Zwischenüberschrift, ein Klick springt hin.
                    Item {
                        id: herkunft
                        visible: gruppe.modelData.seite !== undefined
                        width: parent.width
                        height: 34
                        activeFocusOnTab: visible
                        Accessible.role: Accessible.Link
                        Accessible.name: kopfText.text
                        Keys.onReturnPressed: fenster.zeige(gruppe.modelData.seite.seite, gruppe.modelData.punkte[0].w)
                        Rectangle {
                            anchors.fill: parent
                            radius: height / 2
                            color: herkunftMaus.containsMouse ? Optik.erhoben : "transparent"
                            border.width: herkunft.activeFocus ? 2 : 0
                            border.color: Optik.akzent
                        }
                        Row {
                            x: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            SeitenSymbol {
                                anchors.verticalCenter: parent.verticalCenter
                                groesse: 20
                                seite: gruppe.modelData.seite?.seite ?? ""
                                farbe: Seiten.liste.find(s => s.id === gruppe.modelData.seite?.seite)?.farbe ?? Optik.akzent
                            }
                            Schrift {
                                id: kopfText
                                anchors.verticalCenter: parent.verticalCenter
                                font.weight: Font.DemiBold
                                text: gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : ""
                            }
                            Symbol {
                                anchors.verticalCenter: parent.verticalCenter
                                name: "chevron_right"
                                groesse: 18
                                color: Optik.leise
                            }
                        }
                        MouseArea {
                            id: herkunftMaus
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: fenster.zeige(gruppe.modelData.seite.seite, gruppe.modelData.punkte[0].w)
                        }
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
                                    gesucht: !fenster.sucht && fenster.ziel !== "" && modelData.w === fenster.ziel
                                    function hin() {
                                        rolle.contentY = Math.max(0, Math.min(rolle.contentHeight - rolle.height, zeile.mapToItem(spalte, 0, 0).y - 120));
                                    }
                                    Component.onCompleted: if (gesucht)
                                        Qt.callLater(hin)
                                    onGesuchtChanged: if (gesucht)
                                        Qt.callLater(hin)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
