import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "finden.js" as Finden

FloatingWindow {
    id: fenster

    property string seite: "aussehen"
    readonly property string frage: suche.text.trim()
    readonly property bool sucht: frage !== ""
    readonly property var aktuell: Seiten.liste.find(s => s.id === seite) ?? Seiten.liste[0]
    readonly property var treffer: sucht ? Seiten.suche(suche.text) : []

    // Geändert: alles, was vom Standard abweicht – als Punkt in der Seitenleiste und als eigene Liste.
    readonly property bool markieren: Einstellungen.wert("einstellungen.geaenderteZeigen", true)
    property bool eigeneAnsicht: false
    function eigen(w) {
        return JSON.stringify(Einstellungen.wert(w)) !== JSON.stringify(Einstellungen._hole(Einstellungen.vorgaben, w.split(".")));
    }
    readonly property var geaendert: markieren ? Finden.geaendert(Seiten.liste, eigen) : []
    readonly property int anzahlEigen: geaendert.reduce((n, g) => n + g.punkte.length, 0)
    readonly property var eigeneJeSeite: {
        const m = {};
        for (const g of geaendert)
            m[g.seite] = g.punkte.length;
        return m;
    }
    readonly property var trefferJeSeite: {
        const m = {};
        for (const t of treffer)
            m[t.seite] = t.punkte.length;
        return m;
    }
    onAnzahlEigenChanged: if (anzahlEigen === 0 && eigeneAnsicht)
        eigeneAnsicht = false

    // Treffer mit den Pfeiltasten durchgehen; Enter springt zur Zeile auf ihrer Seite.
    // Gezeigt werden höchstens trefferMax Zeilen (die besten zuerst): ein einzelner Buchstabe trifft sonst
    // fast alles, und Hunderte Zeilen kosten Zeit und Speicher, ohne zu helfen. Die Seitenleiste zählt alle.
    readonly property int trefferMax: Math.max(5, Einstellungen.wert("einstellungen.trefferMax", 30))
    readonly property int trefferAlle: treffer.reduce((n, t) => n + t.punkte.length, 0)
    readonly property var gezeigt: {
        const l = [];
        let rest = trefferMax;
        for (const t of treffer) {
            if (rest <= 0)
                break;
            const p = t.punkte.slice(0, rest);
            rest -= p.length;
            l.push(Object.assign({}, t, { punkte: p }));
        }
        return l;
    }
    readonly property var flach: gezeigt.reduce((l, t) => l.concat(t.punkte), [])
    property int auswahl: 0
    onFrageChanged: auswahl = 0

    // Verlauf wie im Browser: zurück und vor (Knöpfe, Alt+←/→).
    property var zurueck: []
    property var vor: []
    function geh(id, w) {
        if (id !== seite || eigeneAnsicht) {
            zurueck = zurueck.concat([eigeneAnsicht ? "*" : seite]).slice(-30);
            vor = [];
        }
        _hin(id, w);
    }
    function _hin(id, w) {
        ziel = w ?? "";
        suche.text = "";
        eigeneAnsicht = id === "*";
        if (id !== "*")
            seite = id;
        const s = Seiten.liste.find(x => x.id === id);
        if (ziel !== "" && s && s.punkte.some(p => p.w === ziel && p.mehr))
            mehrOffen = true;
        if (ziel !== "")
            ziehAus.restart();
        rolle.contentY = 0;
    }
    function rueckwaerts() {
        if (zurueck.length === 0)
            return;
        vor = vor.concat([eigeneAnsicht ? "*" : seite]);
        const id = zurueck[zurueck.length - 1];
        zurueck = zurueck.slice(0, -1);
        _hin(id, "");
    }
    function vorwaerts() {
        if (vor.length === 0)
            return;
        zurueck = zurueck.concat([eigeneAnsicht ? "*" : seite]);
        const id = vor[vor.length - 1];
        vor = vor.slice(0, -1);
        _hin(id, "");
    }

    function blaettern(d) {
        const i = Math.max(0, Math.min(Seiten.liste.length - 1, Seiten.liste.findIndex(s => s.id === seite) + d));
        geh(Seiten.liste[i].id, "");
        Qt.callLater(() => seitenListe.currentItem?.forceActiveFocus());
    }

    // Zurücksetzen (Seite, Bereich oder alles) lässt sich ein paar Sekunden lang rückgängig machen.
    property var rueck: null // { text, werte: [[name, alter Wert], …] }
    readonly property int rueckSekunden: Einstellungen.wert("einstellungen.rueckgaengig", 10)
    function setzeZurueck(namen, text) {
        const werte = namen.filter((w, i) => namen.indexOf(w) === i && eigen(w)).map(w => [w, JSON.parse(JSON.stringify(Einstellungen.wert(w)))]);
        if (werte.length === 0)
            return;
        for (const x of werte)
            Einstellungen.zuruecksetzen(x[0]);
        rueck = rueckSekunden > 0 ? { text: text, werte: werte } : null;
        if (rueck)
            rueckZeit.restart();
    }
    function rueckgaengig() {
        if (!rueck)
            return;
        for (const x of rueck.werte)
            Einstellungen.setze(x[0], x[1]);
        rueck = null;
    }
    Timer {
        id: rueckZeit
        interval: Math.max(1, fenster.rueckSekunden) * 1000
        onTriggered: fenster.rueck = null
    }
    function namenVon(punkte) {
        return punkte.filter(p => p.w).map(p => p.w);
    }

    // Gruppen: jede Überschrift beginnt eine neue Karte. Beim Suchen und in „Geändert“ ist jede Seite eine Gruppe;
    // start = Nummer der ersten Zeile in der flachen Trefferliste (für die Pfeiltasten).
    readonly property var gruppen: {
        if (sucht || eigeneAnsicht) {
            let n = 0;
            return (sucht ? gezeigt : geaendert).map(t => {
                const g = { kopf: { de: t.de, en: t.en }, seite: t, punkte: t.punkte, start: n };
                n += t.punkte.length;
                return g;
            });
        }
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
        geh(seiteId, w);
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

    Shortcut {
        sequences: [StandardKey.Find]
        onActivated: {
            suche.feld.forceActiveFocus();
            suche.feld.selectAll();
        }
    }
    Shortcut {
        sequence: "Alt+Left"
        onActivated: fenster.rueckwaerts()
    }
    Shortcut {
        sequence: "Alt+Right"
        onActivated: fenster.vorwaerts()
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
            feld.Keys.onDownPressed: fenster.auswahl = Math.min(fenster.flach.length - 1, fenster.auswahl + 1)
            feld.Keys.onUpPressed: fenster.auswahl = Math.max(0, fenster.auswahl - 1)
            onAngenommen: {
                const t = fenster.flach[fenster.auswahl];
                if (t)
                    fenster.zeige(t.seite, t.w);
            }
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
            // Pfeiltasten in der Seitenleiste blättern durch die Seiten (und zeigen sie gleich).
            keyNavigationEnabled: false
            Keys.onDownPressed: fenster.blaettern(1)
            Keys.onUpPressed: fenster.blaettern(-1)
            // Oben „Geändert“: alles, was vom Standard abweicht, auf einen Blick.
            header: Item {
                width: seitenListe.width
                height: fenster.anzahlEigen > 0 && !fenster.sucht ? 40 : 0
                visible: height > 0
                SeitenReiter {
                    width: parent.width
                    zeichen: "history"
                    farbe: Optik.akzent
                    text: Sprache.t("Geändert", "Changed")
                    zahl: fenster.anzahlEigen
                    an: fenster.eigeneAnsicht
                    onGewaehlt: fenster.geh("*", "")
                }
            }
            delegate: SeitenReiter {
                required property var modelData
                required property int index
                width: ListView.view.width
                kopf: index > 0 && Seiten.liste[index - 1].bereich === modelData.bereich ? "" : Sprache.t(Seiten.bereiche[modelData.bereich][0], Seiten.bereiche[modelData.bereich][1])
                symbol: modelData.symbol
                seite: modelData.id
                farbe: modelData.farbe
                text: Sprache.t(modelData.de, modelData.en)
                an: fenster.seite === modelData.id && !fenster.sucht && !fenster.eigeneAnsicht
                zahl: fenster.sucht ? (fenster.trefferJeSeite[modelData.id] ?? 0) : -1
                gedimmt: fenster.sucht && !(fenster.trefferJeSeite[modelData.id] > 0)
                punkt: (fenster.eigeneJeSeite[modelData.id] ?? 0) > 0
                // Beim Suchen springt ein Klick zum ersten Treffer der Seite.
                onGewaehlt: {
                    const t = fenster.treffer.find(x => x.seite === modelData.id);
                    fenster.geh(modelData.id, fenster.sucht && t ? t.punkte[0].w : "");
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
                id: kopf
                readonly property int eigeneHier: fenster.eigeneJeSeite[fenster.aktuell.id] ?? 0
                width: parent.width
                height: 48
                spacing: 10
                // Zurück und vor; ausgegraut, wenn es nichts gibt.
                Row {
                    spacing: 2
                    Knopf {
                        flach: true
                        symbol: "chevron_left"
                        enabled: fenster.zurueck.length > 0
                        opacity: enabled ? 1 : 0.35
                        Accessible.name: Sprache.t("Zurück", "Back")
                        onGedrueckt: fenster.rueckwaerts()
                    }
                    Knopf {
                        flach: true
                        symbol: "chevron_right"
                        enabled: fenster.vor.length > 0
                        opacity: enabled ? 1 : 0.35
                        Accessible.name: Sprache.t("Vor", "Forward")
                        onGedrueckt: fenster.vorwaerts()
                    }
                }
                SeitenSymbol {
                    visible: !fenster.sucht
                    groesse: 32
                    seite: fenster.eigeneAnsicht ? "" : fenster.aktuell.id
                    zeichen: "history"
                    farbe: fenster.eigeneAnsicht ? Optik.akzent : fenster.aktuell.farbe
                }
                Column {
                    Layout.fillWidth: true
                    spacing: 0
                    Schrift {
                        width: parent.width
                        stufe: "titel"
                        text: fenster.sucht ? Sprache.t("Suche", "Search") : fenster.eigeneAnsicht ? Sprache.t("Geänderte Einstellungen", "Changed settings") : Sprache.t(fenster.aktuell.de, fenster.aktuell.en)
                    }
                    Schrift {
                        width: parent.width
                        visible: text !== ""
                        stufe: "klein"
                        text: {
                            if (fenster.sucht) {
                                const n = fenster.flach.length;
                                if (n > 0 && fenster.trefferAlle > n)
                                    return Sprache.t("Die besten " + n + " von " + fenster.trefferAlle + " Treffern · genauer suchen oder links eine Seite wählen", "Best " + n + " of " + fenster.trefferAlle + " results · search more precisely or pick a page on the left");
                                return n === 0 ? "" : Sprache.t(n + " Treffer auf " + fenster.treffer.length + (fenster.treffer.length === 1 ? " Seite · ↑↓ wählen, Enter öffnet" : " Seiten · ↑↓ wählen, Enter öffnet"), n + (n === 1 ? " result on " : " results on ") + fenster.treffer.length + (fenster.treffer.length === 1 ? " page · ↑↓ choose, Enter opens" : " pages · ↑↓ choose, Enter opens"));
                            }
                            if (fenster.eigeneAnsicht)
                                return Sprache.t(fenster.anzahlEigen + " vom Standard abweichend – hier lässt sich alles einzeln oder gesammelt zurücksetzen.", fenster.anzahlEigen + " differ from the default – reset them one by one or all at once.");
                            return kopf.eigeneHier > 0 ? Sprache.t(kopf.eigeneHier === 1 ? "1 Einstellung geändert" : kopf.eigeneHier + " Einstellungen geändert", kopf.eigeneHier === 1 ? "1 setting changed" : kopf.eigeneHier + " settings changed") : "";
                        }
                    }
                }
                Knopf {
                    visible: !fenster.sucht && (fenster.eigeneAnsicht ? fenster.anzahlEigen > 0 : kopf.eigeneHier > 0)
                    symbol: "undo"
                    text: fenster.eigeneAnsicht ? Sprache.t("Alle zurücksetzen", "Reset all") : Sprache.t("Seite zurücksetzen", "Reset page")
                    onGedrueckt: {
                        if (fenster.eigeneAnsicht)
                            fenster.setzeZurueck(fenster.geaendert.reduce((l, g) => l.concat(fenster.namenVon(g.punkte)), []), Sprache.t("Alle Einstellungen zurückgesetzt", "All settings reset"));
                        else
                            fenster.setzeZurueck(fenster.namenVon(fenster.aktuell.punkte), Sprache.t("„" + fenster.aktuell.de + "“ zurückgesetzt", "“" + fenster.aktuell.en + "” reset"));
                    }
                }
            }
            // Nichts gefunden: freundlich sagen, was hilft.
            Item {
                visible: fenster.sucht && fenster.gruppen.length === 0
                width: parent.width
                height: visible ? leer.implicitHeight + 80 : 0
                Leer {
                    id: leer
                    y: 50
                    anchors.horizontalCenter: parent.horizontalCenter
                    symbol: "search_off"
                    titel: Sprache.t("Keine Treffer für „" + fenster.frage + "“", "No results for “" + fenster.frage + "”")
                    text: Sprache.t("Andere oder kürzere Wörter versuchen. Die Suche kennt Namen, Erklärtexte und Auswahlwerte, deutsch und englisch.", "Try other or shorter words. Search covers names, explanations and choices, in German and English.")
                    knopf: Sprache.t("Suche leeren", "Clear search")
                    knopfSymbol: "close"
                    onGedrueckt: {
                        suche.text = "";
                        suche.feld.forceActiveFocus();
                    }
                }
            }
            Repeater {
                model: fenster.gruppen
                Column {
                    id: gruppe
                    required property var modelData
                    width: spalte.width
                    spacing: 6
                    readonly property bool zu: (gruppe.modelData.mehr ?? false) && !fenster.mehrOffen && !gruppe.modelData.punkte.some(p => p.w === fenster.ziel)
                    readonly property var namen: fenster.namenVon(gruppe.modelData.punkte)
                    readonly property bool hatEigene: fenster.markieren && namen.some(w => fenster.eigen(w))
                    // Bereichskopf; rechts „Zurücksetzen“, sobald hier etwas geändert ist.
                    RowLayout {
                        visible: gruppe.modelData.kopf !== null && !gruppe.modelData.mehr && !gruppe.modelData.seite
                        width: parent.width
                        height: 30
                        Schrift {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignBottom
                            leftPadding: 6
                            bottomPadding: 2
                            stufe: "abschnitt"
                            text: gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : ""
                        }
                        Knopf {
                            visible: gruppe.hatEigene
                            Layout.preferredHeight: 26
                            flach: true
                            symbol: "undo"
                            symbolGroesse: 15
                            text: Sprache.t("Zurücksetzen", "Reset")
                            onGedrueckt: fenster.setzeZurueck(gruppe.namen, Sprache.t("„" + gruppe.modelData.kopf.de + "“ zurückgesetzt", "“" + gruppe.modelData.kopf.en + "” reset"))
                        }
                    }
                    // Suchtreffer: Seite als Zwischenüberschrift, ein Klick springt hin.
                    Item {
                        id: herkunft
                        visible: gruppe.modelData.seite !== undefined
                        width: parent.width
                        height: 34
                        activeFocusOnTab: visible
                        Accessible.role: Accessible.Link
                        Accessible.name: gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : ""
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
                                textFormat: fenster.sucht && Einstellungen.wert("einstellungen.hervorheben", true) ? Text.StyledText : Text.PlainText
                                text: {
                                    const t = gruppe.modelData.kopf ? Sprache.t(gruppe.modelData.kopf.de, gruppe.modelData.kopf.en) : "";
                                    return textFormat === Text.StyledText ? Finden.markiere(t, fenster.frage, Optik.akzent) : t;
                                }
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
                                    required property int index
                                    width: zeilen.width
                                    p: modelData
                                    frage: fenster.frage
                                    pfad: fenster.sucht || fenster.eigeneAnsicht
                                    markiert: fenster.sucht && gruppe.modelData.start + index === fenster.auswahl && fenster.flach.length > 1
                                    onMarkiertChanged: if (markiert)
                                        Qt.callLater(hin)
                                    gesucht: !fenster.sucht && fenster.ziel !== "" && modelData.w === fenster.ziel
                                    // Zur Zeile rollen; beim Wählen mit den Pfeiltasten nur, wenn sie nicht ganz zu sehen ist.
                                    function hin() {
                                        if (!rolle || !zeile.visible)
                                            return;
                                        const y = zeile.mapToItem(spalte, 0, 0).y;
                                        if (markiert && y >= rolle.contentY + 60 && y + zeile.height <= rolle.contentY + rolle.height - 20)
                                            return;
                                        rolle.contentY = Math.max(0, Math.min(rolle.contentHeight - rolle.height, y - 120));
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
    // Nach dem Zurücksetzen: unten eine Leiste mit „Rückgängig“, die nach ein paar Sekunden von selbst geht.
    Karte {
        id: rueckLeiste
        readonly property bool da: fenster.rueck !== null
        x: rolle.x + Math.round((rolle.width - width) / 2)
        y: parent.height - (da ? height + 18 : -10)
        width: rueckZeile.implicitWidth + 28
        height: 48
        radius: height / 2
        // Deckend, damit die Zeilen darunter den Text nicht stören.
        color: Optik.dunkel ? Qt.lighter(Optik.grund, 1.45) : Qt.darker(Optik.grund, 1.02)
        opacity: da ? 1 : 0
        visible: opacity > 0
        Behavior on y {
            NumberAnimation {
                duration: Bewegung.oeffnen * 0.6
                easing.type: Easing.OutCubic
            }
        }
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        RowLayout {
            id: rueckZeile
            anchors.centerIn: parent
            spacing: 10
            Symbol {
                name: "check_circle"
                color: Optik.akzent
            }
            Schrift {
                text: fenster.rueck ? fenster.rueck.text : ""
            }
            Knopf {
                symbol: "undo"
                text: Sprache.t("Rückgängig", "Undo")
                aktiv: true
                onGedrueckt: fenster.rueckgaengig()
            }
            Knopf {
                flach: true
                symbol: "close"
                Accessible.name: Sprache.t("Schließen", "Close")
                onGedrueckt: fenster.rueck = null
            }
        }
    }
}
