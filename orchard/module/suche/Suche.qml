import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Suche: zuerst nur eine schlanke Leiste mit dem Feld und rechts dem Knopf „Alle Apps“ (großes Raster, Fläche
// „programme“). Beim Tippen klappen darunter die Vorschläge auf – Apps zuerst, dann Fenster, Dateien, Einstellungen,
// Rechnen … (Reihenfolge: suche.gruppen). suche.leer = "vorschlaege" zeigt wie früher schon leer Nützliches.
// Woher die Treffer kommen, steht in Quellen.qml.
Klappe {
    id: fenster

    readonly property string wo: Einstellungen.wert("suche.lage", "mitte") // oben, mitte, unten
    readonly property bool unten: wo === "unten"
    readonly property int symbolGroesse: Math.max(28, Math.min(72, Einstellungen.wert("suche.symbolGroesse", 44)))
    readonly property int feldHoehe: 62
    readonly property int fussHoehe: 38
    readonly property int hoechstens: Math.min(height - obenFrei - Flaechen.untenBelegt - 24, 560) - feldHoehe - fussHoehe

    readonly property alias text: feld.text
    readonly property string modus: feld.text.trim() === "" ? "leer" : quellen.zeichen === ":" && quellen.emojisAn ? "emoji" : "liste"
    // Schlank: leer ist nur die Leiste zu sehen, nichts darunter.
    readonly property bool schlank: Einstellungen.wert("suche.leer", "schlank") !== "vorschlaege"
    readonly property bool nurLeiste: schlank && modus === "leer"
    readonly property bool alleAppsDa: Einstellungen.wert("programme.an", true) !== false
    function alleApps() {
        Flaechen.oeffne("programme");
    }
    readonly property var treffer: quellen.liste
    property string gewaehlt: "" // Kennung; so bleibt die Wahl stehen, wenn Dateien nachkommen
    readonly property int stelle: Math.max(0, treffer.findIndex(e => e.k === gewaehlt))
    readonly property var jetzt: modus === "liste" ? treffer[stelle] ?? null : null
    readonly property bool streifen: modus === "liste" && quellen.bildFrage !== null
    readonly property bool mitVorschau: modus === "liste" && Einstellungen.wert("suche.vorschau", true) && breite >= 620 && treffer.length > 0 && !streifen
    property real vorschauHoehe: 0 // wächst nur, solange der Text gleich bleibt: so springt beim Blättern nichts
    property bool strg: false
    property point zuletzt: Qt.point(-1, -1)

    name: "suche"
    lage: unten ? "unten" : "oben"
    haftet: wo !== "mitte" && Einstellungen.wert("suche.haftet", false)
    obenFrei: wo === "mitte" ? Math.max(Flaechen.obenBelegt + 12, Math.round((height - 560) * 0.45)) : Flaechen.obenBelegt + 12
    breite: Math.max(480, Math.min(1100, Einstellungen.wert("suche.breite", 780)))
    hoehe: nurLeiste ? feldHoehe : feldHoehe + fussHoehe + (modus === "leer" ? leerfeld.implicitHeight + 14 : modus === "emoji" ? Math.min(hoechstens, 330, Math.max(100, (raster.contentHeight ?? 0) + 14)) : streifen && treffer.length === 1 ? liste.contentHeight + 8 : mitVorschau ? Math.min(hoechstens, Math.max(250, vorschauHoehe, liste.contentHeight + 12)) : treffer.length === 0 ? 90 : Math.min(hoechstens, liste.contentHeight + 12))

    Quellen {
        id: quellen
        text: fenster.visible ? feld.text : ""
        onSetze: t => fenster.schreibe(t)
    }

    // Geleert wird erst, wenn die Suche ganz zu ist; sonst rechnet sie bei jedem Fenstertitel weiter.
    onVisibleChanged: if (!visible)
        feld.text = ""
    onGeoeffnet: {
        feld.text = Flaechen.seite; // „flaeche seite suche ?" öffnet gleich den passenden Teil
        strg = false;
        leerfeld.reihe = -1;
        feld.forceActiveFocus();
    }
    readonly property string von: Flaechen.seite
    onVonChanged: if (offen && von !== "")
        schreibe(von)
    onTextChanged: {
        // Nach jeder Eingabe ist der beste Treffer gewählt.
        gewaehlt = "";
        zuletzt = Qt.point(-1, -1);
        leerfeld.reihe = -1;
        liste.positionViewAtBeginning();
        messen.restart();
    }

    // Die Liste verschiebt ihren eigenen Zeiger, wenn Zeilen dazukommen; deshalb danach nachstellen.
    onStelleChanged: richte()
    onTrefferChanged: _ordne()
    onModusChanged: _ordne()
    // Die Liste baut nur neu, wenn sich wirklich Zeilen ändern, nicht bei jedem neuen Wert darin.
    property var kennungen: []
    function _ordne() {
        const l = modus === "liste" ? treffer.map(e => e.k) : [];
        if (l.join("\n") !== kennungen.join("\n"))
            kennungen = l;
        Qt.callLater(richte);
    }
    function richte() {
        liste.currentIndex = Math.min(stelle, liste.count - 1);
    }
    Timer {
        id: messen
        interval: 60
        onTriggered: fenster.vorschauHoehe = vorschau.noetig + 10
    }
    function schreibe(t) {
        feld.text = t;
        feld.cursorPosition = t.length;
        feld.forceActiveFocus();
    }
    function waehle(i) {
        if (treffer.length === 0)
            return;
        const n = (i + treffer.length) % treffer.length;
        gewaehlt = treffer[n].k;
        liste.positionViewAtIndex(n, ListView.Contain);
    }
    function gruppe(dahin) {
        let i = stelle;
        const g = k => treffer[k]?.gruppe;
        if (dahin > 0) {
            while (i < treffer.length && g(i) === g(stelle))
                i++;
            waehle(i % treffer.length);
        } else {
            // Zum Anfang der eigenen Gruppe, von dort zur vorigen.
            if (i > 0 && g(i - 1) !== g(i))
                i--;
            while (i > 0 && g(i - 1) === g(i))
                i--;
            waehle(i === stelle ? treffer.length - 1 : i);
        }
    }
    function tu(was, bleibt) {
        if (!was)
            return;
        // Erst schließen, dann handeln: eine Aktion darf selbst eine Fläche öffnen.
        if (!bleibt)
            Flaechen.schliesse();
        was();
    }
    function nimm(e, zweite) {
        if (modus === "emoji") {
            if (raster.jetzt)
                tu(() => quellen.kopiere(raster.jetzt.z), false);
            return;
        }
        if (!e)
            return;
        if (zweite) {
            if (e.name2)
                tu(e.zwei, e.bleibt2 === true);
        } else if (e.art === "bilder") {
            if (liste.itemAtIndex(0)?.item?.nimm())
                Flaechen.schliesse();
        } else
            tu(e.tue, e.bleibt === true);
    }

    // Was noch fehlt, steht leise hinter dem Getippten; Pfeil rechts nimmt es an.
    readonly property string ergaenzung: {
        const t = feld.text, b = treffer[0];
        return modus === "liste" && stelle === 0 && quellen.zeichen === "" && b && ["programm", "aktion", "seite"].indexOf(b.art) >= 0 && b.titel.length > t.length && b.titel.toLowerCase().startsWith(t.toLowerCase()) ? b.titel.slice(t.length) : "";
    }

    function taste(e) {
        const strg = e.modifiers & Qt.ControlModifier;
        if (e.key === Qt.Key_Control) {
            fenster.strg = true;
            return false;
        }
        if (strg && e.key >= Qt.Key_1 && e.key <= Qt.Key_9) {
            if (e.isAutoRepeat) // gehalten ist kein zweiter Druck
                return true;
            const i = e.key - Qt.Key_1;
            if (modus === "leer")
                leerfeld.starte(leerfeld.apps[i]);
            else if (modus === "liste")
                nimm(treffer[i], false);
            return true;
        }
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            if (e.isAutoRepeat)
                return true;
            if (modus === "leer")
                leerfeld.nimm();
            else
                nimm(jetzt, !!strg);
            return true;
        }
        if (e.key === Qt.Key_Escape) {
            if (feld.text === "")
                return false;
            feld.text = "";
            return true;
        }
        const ab = e.key === Qt.Key_Down || strg && e.key === Qt.Key_J, auf = e.key === Qt.Key_Up || strg && e.key === Qt.Key_K;
        const tab = e.key === Qt.Key_Tab, zurueck = e.key === Qt.Key_Backtab;
        const links = e.key === Qt.Key_Left, rechts = e.key === Qt.Key_Right;
        // Schlanke Leiste: ⇥ oder ↓ führt zu allen Apps.
        if (nurLeiste) {
            if ((ab || tab) && alleAppsDa) {
                alleApps();
                return true;
            }
            return false;
        }
        if (modus === "leer") {
            if (ab || tab || auf || zurueck)
                leerfeld.bewege(0, ab || tab ? 1 : -1);
            else if ((links || rechts) && leerfeld.reihe >= 0)
                leerfeld.bewege(rechts ? 1 : -1, 0);
            else
                return false;
            return true;
        }
        if (modus === "emoji") {
            if (ab || auf)
                raster.bewege(0, ab ? 1 : -1);
            else if (tab || zurueck || links || rechts)
                raster.bewege(tab || rechts ? 1 : -1, 0);
            else
                return false;
            return true;
        }
        if (jetzt?.art === "bilder" && (links || rechts)) {
            liste.itemAtIndex(0)?.item?.blaettere(rechts ? 1 : -1);
            return true;
        }
        if (rechts && ergaenzung !== "" && feld.cursorPosition === feld.length) {
            schreibe(feld.text + ergaenzung);
            return true;
        }
        if (ab || auf)
            waehle(stelle + (ab ? 1 : -1));
        else if (tab || zurueck)
            gruppe(tab ? 1 : -1);
        else
            return false;
        return true;
    }

    // ── Feld ──
    Item {
        id: kopf
        width: parent.width
        height: fenster.feldHoehe
        y: fenster.unten ? parent.height - height : 0
        Symbol {
            id: lupe
            x: 20
            width: 28
            height: parent.height
            name: ({ ">": "terminal", ":": "mood", "?": "auto_awesome", "/": "folder", "=": "calculate" })[quellen.zeichen] ?? "search"
            groesse: 27
            color: quellen.zeichen === "" ? Optik.text : Optik.akzent
        }
        TextInput {
            id: feld
            anchors {
                left: lupe.right
                leftMargin: 14
                right: weg.visible ? weg.left : alle.visible ? alle.left : parent.right
                rightMargin: 10
            }
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            focus: true
            color: Optik.text
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 10
            selectByMouse: true
            Accessible.name: Sprache.t("Suchen", "Search")
            Keys.onPressed: e => e.accepted = fenster.taste(e)
            Keys.onReleased: e => {
                if (e.key === Qt.Key_Control)
                    fenster.strg = false;
            }
            Schrift {
                visible: feld.text === ""
                width: parent.width
                height: parent.height
                text: Sprache.t("Suchen, rechnen, fragen …", "Search, calculate, ask …")
                leise: true
                groesse: Optik.gross + 10
            }
            Schrift {
                x: feld.contentWidth + 1
                width: Math.max(0, parent.width - x)
                height: parent.height
                visible: fenster.ergaenzung !== "" && feld.contentWidth < feld.width - 20
                text: fenster.ergaenzung
                leise: true
                opacity: 0.7
                groesse: Optik.gross + 10
            }
        }
        Knopf {
            id: weg
            anchors {
                right: alle.visible ? alle.left : parent.right
                rightMargin: alle.visible ? 6 : 14
                verticalCenter: parent.verticalCenter
            }
            width: 34
            visible: feld.text !== ""
            activeFocusOnTab: false
            symbol: "close"
            Accessible.name: Sprache.t("Leeren", "Clear")
            onGedrueckt: fenster.schreibe("")
        }
        // „Alle Apps“: leer mit Beschriftung, beim Tippen nur noch das Symbol (mehr Platz für den Text).
        Knopf {
            id: alle
            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            height: 38
            visible: fenster.alleAppsDa
            activeFocusOnTab: false
            symbol: "apps"
            symbolGroesse: 20
            text: feld.text === "" ? Sprache.t("Alle Apps", "All apps") : ""
            Accessible.name: Sprache.t("Alle Apps", "All apps")
            onGedrueckt: fenster.alleApps()
        }
        Rectangle {
            visible: !fenster.nurLeiste
            y: fenster.unten ? 0 : parent.height - 1
            x: 16
            width: parent.width - 32
            height: 1
            color: Optik.linie
        }
    }

    Item {
        id: mitte
        visible: !fenster.nurLeiste
        y: fenster.unten ? fenster.fussHoehe : fenster.feldHoehe
        width: parent.width
        height: Math.max(0, parent.height - fenster.feldHoehe - fenster.fussHoehe)
        clip: true

        Leerfeld {
            id: leerfeld
            x: 16
            y: fenster.unten ? 2 : 8
            width: parent.width - 32
            visible: fenster.modus === "leer"
            symbolGroesse: fenster.symbolGroesse
            nummern: fenster.strg
            onSetze: t => fenster.schreibe(t)
            onFertig: Flaechen.schliesse()
        }
        Loader {
            id: rasterLader
            active: fenster.modus === "emoji"
            x: 14
            y: 8
            width: parent.width - 28
            height: parent.height - 8
            sourceComponent: EmojiGitter {
                emojis: quellen.emojis
                onGenommen: fenster.nimm(null, false)
            }
        }
        ListView {
            id: liste
            x: 10
            y: fenster.unten ? 0 : 6
            width: parent.width - 20 - (fenster.mitVorschau ? vorschau.width + 10 : 0)
            height: parent.height - (fenster.unten ? 10 : 6)
            visible: fenster.modus === "liste"
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cacheBuffer: 0 // sonst baut die Liste im Voraus und verhaspelt sich beim Leeren
            onCountChanged: fenster.richte()
            highlightFollowsCurrentItem: false
            model: fenster.kennungen
            highlight: Rectangle {
                readonly property var dran: liste.currentItem
                y: (dran?.y ?? 0) + (dran?.kopfHoehe ?? 0)
                width: liste.width
                height: (dran?.height ?? 0) - (dran?.kopfHoehe ?? 0)
                visible: fenster.jetzt !== null && fenster.jetzt.art !== "bilder"
                radius: Optik.kartenRundung
                color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.3 : 0.26)
                Behavior on y {
                    NumberAnimation {
                        duration: Bewegung.effekt * 0.7
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.weich
                    }
                }
            }
            delegate: Loader {
                id: teil
                required property int index
                readonly property var e: fenster.treffer[index] ?? ({})
                readonly property int kopfHoehe: item?.kopfHoehe ?? 0
                width: liste.width
                sourceComponent: e.art === "bilder" ? bilder : zeile
                Component {
                    id: zeile
                    Zeile {
                        e: teil.e
                        frage: quellen.frage
                        kopf: !!e.gruppe && fenster.treffer[teil.index - 1]?.gruppe !== e.gruppe
                        gewaehlt: fenster.stelle === teil.index
                        nummer: fenster.strg && teil.index < 9 ? teil.index + 1 : 0
                        symbolGroesse: Math.round(fenster.symbolGroesse * 0.74)
                        // Nur echte Bewegung wählt aus, nicht eine Liste, die unter der ruhenden Maus aufgeht.
                        onUeberfahren: p => {
                            const z = fenster.zuletzt;
                            if (z.x >= 0 && (z.x !== p.x || z.y !== p.y))
                                fenster.gewaehlt = teil.e.k;
                            fenster.zuletzt = p;
                        }
                        onGeklickt: zweite => {
                            fenster.gewaehlt = teil.e.k;
                            fenster.nimm(teil.e, zweite);
                        }
                    }
                }
                Component {
                    id: bilder
                    Bilderstreifen {
                        bilder: quellen.bilder
                        allein: fenster.treffer.length === 1
                        frage: teil.e.wert ?? ""
                        gewaehlt: fenster.stelle === teil.index
                        onGenommen: fenster.nimm(teil.e, false)
                    }
                }
            }
        }
        Vorschau {
            id: vorschau
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: fenster.unten ? 2 : 10
            width: Math.round(Math.min(300, fenster.breite * 0.36))
            height: parent.height - (fenster.unten ? 12 : 10)
            visible: fenster.mitVorschau
            e: fenster.mitVorschau ? fenster.jetzt : null
            quellen: quellen
            onNoetigChanged: fenster.vorschauHoehe = Math.max(fenster.vorschauHoehe, noetig + 10)
            onTu: (was, bleibt) => fenster.tu(was, bleibt)
        }
        Schrift {
            anchors.centerIn: parent
            visible: fenster.modus === "liste" && fenster.treffer.length === 0
            leise: true
            text: quellen.zeichen === "=" ? Sprache.t("Zum Beispiel  = 12 * 7,5  oder  = 5 km in Meilen", "For example  = 12 * 7.5  or  = 5 km in miles") : quellen.dateisuche.laeuft ? Sprache.t("Sucht …", "Searching …") : Sprache.t("Nichts gefunden.", "Nothing found.")
        }
    }
    readonly property var raster: rasterLader.item ?? ({ jetzt: null, bewege: () => {} })

    // ── Leise Zeile unten: was die Tasten gerade tun ──
    Item {
        visible: !fenster.nurLeiste
        y: fenster.unten ? 0 : parent.height - height
        width: parent.width
        height: fenster.fussHoehe
        Row {
            x: 18
            height: parent.height
            spacing: 6
            visible: fenster.modus === "leer"
            Repeater {
                model: [[">", Sprache.t("Befehl", "Command")], [":", "Emoji"], ["?", Sprache.t("Assistent", "Assistant")], ["/", Sprache.t("Dateien", "Files")], ["=", Sprache.t("Rechnen", "Calculate")]].filter(p => p[0] !== "?" || Ki.an).filter(p => p[0] !== ":" || quellen.emojisAn)
                Taste {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    taste: modelData[0]
                    text: modelData[1]
                    klickbar: true
                    onGeklickt: fenster.schreibe(modelData[0])
                }
            }
        }
        Schrift {
            x: 20
            width: parent.width - hinweise.width - 50
            height: parent.height
            visible: fenster.modus === "emoji"
            leise: true
            text: fenster.raster.jetzt?.n ?? ""
        }
        Row {
            id: hinweise
            anchors.right: parent.right
            anchors.rightMargin: 16
            height: parent.height
            spacing: 12
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: fenster.modus !== "leer" && text !== ""
                taste: "↵"
                text: fenster.modus === "emoji" ? Sprache.t("Kopieren", "Copy") : fenster.jetzt?.name ?? ""
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: !!fenster.jetzt?.name2
                taste: Sprache.t("Strg ↵", "Ctrl ↵")
                text: fenster.jetzt?.name2 ?? ""
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: fenster.modus === "liste" && !fenster.streifen && fenster.treffer.some(e => e.gruppe !== fenster.treffer[0].gruppe)
                taste: "⇥"
                text: Sprache.t("Nächste Gruppe", "Next group")
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: fenster.streifen
                taste: "← →"
                text: Sprache.t("Blättern", "Browse")
            }
            Taste {
                anchors.verticalCenter: parent.verticalCenter
                visible: fenster.modus === "leer" && fenster.breite >= 660
                taste: Sprache.t("Strg 1–9", "Ctrl 1–9")
                text: Sprache.t("Direkt öffnen", "Open directly")
            }
        }
    }
}
