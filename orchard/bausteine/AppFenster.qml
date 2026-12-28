import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.apps.gemeinsam
import "../apps/gemeinsam/menues.js" as Menues

// Gemeinsamer Rahmen aller Orchard-Programme:
// links eine schwebende, leicht durchscheinende Seitenleiste (220 px), rechts eine deckende Inhaltsfläche
// mit Werkzeugleiste (52 px: Titel links, Aktionen und Suche rechts). Der Inhalt beginnt direkt unter
// der Werkzeugleiste neben der Leiste; Seiten halten selbst `rand` (24 px) Abstand.
// Schließen beendet das Programm – mit ungesicherten Änderungen erst nach der Frage Sichern / Nicht sichern / Abbrechen
// (ungesichert, sichernGewuenscht, sichernAbgebrochen; unten beim Schließen). Ein zweiter Aufruf (orchard-app) landet über gerufen(argument) im laufenden Fenster.
// Oben links sitzen die drei Fensterknöpfe (apps/gemeinsam/Fensterknoepfe.qml); die Menüs für die Menüleiste oben
// (Ablage, Bearbeiten, Darstellung, Fenster, Hilfe) legt das Fenster als JSON ab, die Leiste ruft Punkte per IPC zurück.
FloatingWindow {
    id: fenster

    property string titel: ""
    property var seiten: []
    property string seite: seiten.length > 0 ? seiten[0].id : ""
    property alias unten: fuss.data // fester Teil unter den Seiten
    default property alias inhalt: halter.data
    // Eigene Seitenleiste (Orte, Gespräche, Notizen …) statt der Seitenliste.
    property bool eigeneLeiste: false
    property alias leiste: eigen.data
    // Während einer Einrichtung: ohne Leiste, ein Schritt nach dem anderen.
    property bool leisteAus: false
    readonly property bool mitLeiste: !leisteAus && (seiten.length > 0 || eigeneLeiste)
    // Schmales Fenster: die Leiste schwebt über dem Inhalt, statt ihn zu schieben.
    property bool leisteUeber: false
    readonly property int leisteBreite: Rahmen.leiste_
    readonly property int rand: Rahmen.rand
    // Werkzeugleiste
    property bool werkzeugleiste: true
    property string seitenTitel: {
        for (const s of seiten)
            if (s.id === seite)
                return Sprache.t(s.de, s.en);
        return seiten.length > 0 ? "" : titel;
    }
    property alias links: linksReihe.data // vor dem Titel, z. B. Zurück
    property alias aktionen: rechtsReihe.data // vor der Suche
    property bool suche: false
    property string suchHinweis: Sprache.t("Suchen", "Search")
    property alias suchfeld: suchFeld
    property alias suchText: suchFeld.text
    readonly property alias inhaltsFlaeche: flaeche
    readonly property string argument: Quickshell.env("ORCHARD_ARGUMENT") || ""
    readonly property var bild: Bild // lädt die Akzentfarbe aus dem Hintergrundbild
    signal gerufen(string arg)

    // Fensterknöpfe. Ohne Seiten- und Werkzeugleiste hält das Programm selbst links oben `knoepfeBreite` frei.
    property bool knoepfe: true
    readonly property real knoepfeBreite: knoepfe ? knopfReihe.width + 34 : 0
    // Seitenleiste: so viel tiefer beginnt ihr Inhalt, damit die Knöpfe darüber Platz haben.
    readonly property int knoepfeTiefe: knoepfe ? 30 : 0
    // Höhe ihrer Mitte; Programme mit eigener Kopfzeile richten sie daran aus.
    property real knoepfeMitte: Rahmen.werkzeug / 2
    // Name des Programms (orchard-app setzt ORCHARD_APP), nötig für die Menüleiste.
    property string app: Quickshell.env("ORCHARD_APP") || ""
    // Eigene Menüpunkte: [{ id: "ablage"|"bearbeiten"|"darstellung"|"fenster"|"hilfe"|<eigenes Menü>, de, en, punkte: […] }]
    // Ein Punkt: { id, de, en, taste?, aus?, haken? }. Gewählt → menuePunkt(id).
    property var menues: []
    // Seite in den Einstellungen für „Einstellungen …“ im Programmmenü; leer = ohne.
    property string einstellungsSeite: ""
    signal menuePunkt(string id)
    // Die Seiten der Seitenleiste stehen von selbst unter Darstellung (mit Haken an der offenen), die Suche unter Bearbeiten.
    readonly property var menueListe: {
        const seitenPunkte = mitLeiste ? seiten.map(s => ({ id: "seite." + s.id, de: s.de, en: s.en, haken: s.id === seite })) : [];
        const dazu = [{ id: "darstellung", punkte: seitenPunkte }];
        if (suche)
            dazu.push({ id: "bearbeiten", punkte: [{ id: "suchen", de: "Suchen", en: "Find", taste: "Strg+F" }] });
        return Menues.sauber(Menues.orchard(titel, menues.concat(dazu), einstellungsSeite !== ""));
    }

    // Ein Menüpunkt aus der Leiste. Bearbeiten wirkt auf das Feld mit dem Fokus, der Rest geht an das Programm.
    function waehle(id) {
        if (id === "app.beenden") {
            fenster.schliessen();
            return;
        }
        if (id.startsWith("seite.")) {
            fenster.seite = id.slice(6);
            return;
        }
        if (id === "suchen" && suche) {
            suchFeld.feld.forceActiveFocus();
            return;
        }
        if (id.startsWith("bearbeiten.")) {
            const feld = flaeche.Window.activeFocusItem;
            const tat = id.slice(11);
            if (feld && typeof feld[tat] === "function")
                feld[tat]();
            else
                fenster.menuePunkt(id);
            return;
        }
        fenster.menuePunkt(id);
    }
    readonly property string menueDatei: app === "" ? "" : (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/orchard-menue-" + app + ".json"
    onMenueListeChanged: menueSchreiben.restart()
    Timer {
        id: menueSchreiben
        interval: 300
        running: fenster.menueDatei !== ""
        // Ohne ORCHARD_APP (direkt mit qs gestartet) gibt es keine Ablage: dann nichts schreiben
        onTriggered: if (fenster.menueDatei !== "")
            menueAblage.setText(JSON.stringify({ einstellungen: fenster.einstellungsSeite, menues: fenster.menueListe }))
    }
    FileView {
        id: menueAblage
        path: fenster.menueDatei
        blockLoading: true
        atomicWrites: true
        printErrors: false
    }

    title: titel
    implicitWidth: 1040
    implicitHeight: 680
    minimumSize: Qt.size(640, 420)
    color: "transparent"
    // ── Schließen mit ungesicherten Änderungen (für alle Apps gleich) ──
    // Eine App setzt `ungesichert` (z. B. ungesichert: dokument.geaendert) und sichert auf sichernGewuenscht();
    // klappt das Sichern nicht oder bricht der Nutzer dabei ab, ruft sie sichernAbgebrochen() – das Fenster bleibt.
    // Roter Knopf und „Beenden“ fragen direkt. Super+Q, Dock und Menü „Fenster schließen“ gehen über den
    // Fenstermanager: den Schließwunsch kann Quickshell nicht ablehnen, das Fenster geht zu und kommt sofort mit der
    // Frage wieder (visible aus und an); ohne ungesicherte Änderungen endet das Programm wie bisher.
    property bool ungesichert: false
    property string ungesichertName: ""
    signal sichernGewuenscht
    property bool _nachSichern: false
    property bool _wiederAuf: false
    function schliessen() {
        if (ungesichert)
            schliessFrage.zeige();
        else
            Qt.quit();
    }
    function sichernAbgebrochen() {
        _nachSichern = false;
    }
    onUngesichertChanged: if (!ungesichert && _nachSichern)
        Qt.quit()
    onClosed: if (ungesichert)
        _wiederAuf = true
    onVisibleChanged: if (!visible) {
        if (_wiederAuf) {
            _wiederAuf = false;
            wiederAuf.start();
        } else
            Qt.quit();
    }
    Timer {
        id: wiederAuf
        interval: 60
        onTriggered: {
            fenster.visible = false;
            fenster.visible = true;
            fenster.schliessFrage.zeige();
        }
    }
    readonly property alias schliessFrage: schliessFrage_

    IpcHandler {
        target: "fenster"
        function zeige(arg: string): void {
            fenster.gerufen(arg);
        }
        function menue(id: string): void {
            fenster.waehle(id);
        }
    }

    // Deckender Grund: ruhiger Text, egal welches Bild dahinter liegt – auch im Dunkelmodus schimmert nichts
    // vom Schreibtisch durch. Kein Rand – den zeichnet, wenn überhaupt, der Fenstermanager.
    Rectangle {
        anchors.fill: parent
        color: Rahmen.inhalt
    }

    // Seitenwechsel: der neue Inhalt blendet kurz ein und rückt ein paar Pixel nach oben – einmalig je Wechsel,
    // ohne Ebenen oder Dauer-Timer, damit es auch auf schwacher Grafik nicht ruckelt.
    property string _letzteSeite: ""
    onSeiteChanged: {
        if (_letzteSeite !== "" && Bewegung.flaechen && !leisteAus)
            seitenWechsel.restart();
        _letzteSeite = seite;
        _zeigeSeite();
    }
    Component.onCompleted: _letzteSeite = seite
    ParallelAnimation {
        id: seitenWechsel
        NumberAnimation {
            target: halter
            property: "opacity"
            from: 0.35
            to: 1
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
        NumberAnimation {
            target: rutsch
            property: "y"
            from: 6
            to: 0
            duration: Bewegung.effekt * 1.3
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }
    // Die gewählte Seite ist in der Seitenleiste immer zu sehen – auch wenn sie per Argument (orchard-app … <seite>)
    // oder über das Menü geöffnet wurde und weit unten steht.
    function _zeigeSeite() {
        if (eigeneLeiste || !seitenListe)
            return;
        const i = seiten.findIndex(s => s.id === seite);
        if (i >= 0)
            Qt.callLater(() => seitenListe.positionViewAtIndex(i, ListView.Contain));
    }
    // Pfeiltasten in der Seitenleiste: vorige/nächste Seite, der Tastaturfokus wandert mit.
    function _nachbar(schritt) {
        const i = seiten.findIndex(s => s.id === seite) + schritt;
        if (i < 0 || i >= seiten.length)
            return;
        seite = seiten[i].id;
        seitenListe.positionViewAtIndex(i, ListView.Contain);
        seitenListe.itemAtIndex(i)?.forceActiveFocus();
    }

    // Seitenleiste
    Item {
        id: rand_
        visible: fenster.mitLeiste
        z: fenster.leisteUeber ? 60 : 0
        x: 8
        y: 8
        width: visible ? fenster.leisteBreite : 0
        height: parent.height - 16
        LeistenGrund {
            anchors.fill: parent
            ortX: rand_.x
            ortY: rand_.y
            schirmB: fenster.width
            schirmH: fenster.height
        }
        Schrift {
            id: kopf
            visible: !fenster.eigeneLeiste
            x: 20
            y: 16 + fenster.knoepfeTiefe
            width: parent.width - 40
            height: 28
            text: fenster.titel
            groesse: Optik.gross + 7
            font.weight: Font.Bold
        }
        ListView {
            id: seitenListe
            visible: !fenster.eigeneLeiste
            anchors {
                top: kopf.bottom
                left: parent.left
                right: parent.right
                bottom: fuss.top
                topMargin: 14
                leftMargin: 10
                rightMargin: 10
                bottomMargin: 8
            }
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: fenster.eigeneLeiste ? [] : fenster.seiten
            onCountChanged: fenster._zeigeSeite()
            onHeightChanged: fenster._zeigeSeite()
            delegate: LeistenZeile {
                required property var modelData
                width: ListView.view.width
                symbol: modelData.symbol
                text: Sprache.t(modelData.de, modelData.en)
                zusatz: modelData.zusatz ?? ""
                an: fenster.seite === modelData.id
                onGewaehlt: fenster.seite = modelData.id
                Keys.onUpPressed: fenster._nachbar(-1)
                Keys.onDownPressed: fenster._nachbar(1)
            }
        }
        Item {
            id: eigen
            anchors.fill: parent
            anchors.topMargin: fenster.knoepfeTiefe
            visible: fenster.eigeneLeiste
        }
        Item {
            id: fuss
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 10
            }
            height: childrenRect.height
        }
    }

    // Inhaltsfläche mit Werkzeugleiste
    Item {
        id: flaeche
        anchors {
            left: fenster.mitLeiste && !fenster.leisteUeber ? rand_.right : parent.left
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        Item {
            id: werkzeug
            visible: fenster.werkzeugleiste
            width: parent.width
            height: visible ? Rahmen.werkzeug : 0
            Row {
                id: linksReihe
                x: (fenster.mitLeiste && !fenster.leisteUeber || !fenster.knoepfe ? fenster.rand : fenster.knoepfeBreite) - (children.length > 0 ? 8 : 0)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
            }
            Schrift {
                anchors {
                    left: linksReihe.right
                    leftMargin: linksReihe.width > 0 ? 6 : 0
                    right: rechtsReihe.left
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                text: fenster.seitenTitel
                groesse: Optik.gross + 4
                font.weight: Font.Bold
            }
            Row {
                id: rechtsReihe
                anchors {
                    right: suchFeld.visible ? suchFeld.left : parent.right
                    rightMargin: suchFeld.visible ? 8 : 16
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6
            }
            Suchfeld {
                id: suchFeld
                visible: fenster.suche
                anchors {
                    right: parent.right
                    rightMargin: 16
                    verticalCenter: parent.verticalCenter
                }
                width: Math.max(140, Math.min(220, werkzeug.width * 0.3))
                height: 32
                hinweis: fenster.suchHinweis
                feld.Keys.onEscapePressed: text = ""
            }
        }
        Item {
            id: halter
            anchors {
                left: parent.left
                right: parent.right
                top: werkzeug.bottom
                bottom: parent.bottom
            }
            transform: Translate {
                id: rutsch
            }
        }
    }

    // Über allem, damit sie auch über eigenen Kopfzeilen der Programme liegen: in der Seitenleiste oben links,
    // sonst mittig in der Höhe der Werkzeugleiste.
    Fensterknoepfe {
        id: knopfReihe
        visible: fenster.knoepfe
        z: 100
        ziel: fenster
        eigenesSchliessen: true
        onSchliessen: fenster.schliessen()
        x: (rand_.visible ? rand_.x : 8) + 18
        y: Math.round(fenster.knoepfeMitte - height / 2)
    }
    Schliessfrage {
        id: schliessFrage_
        name: fenster.ungesichertName
        onVerwerfen: Qt.quit()
        onSichern: {
            fenster._nachSichern = true;
            fenster.sichernGewuenscht();
            if (!fenster.ungesichert)
                Qt.quit();
        }
    }
}
