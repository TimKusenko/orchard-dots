import QtQuick
import QtQuick.Window
import Quickshell
import qs.dienste
import qs.bausteine

// Wächst oben aus dem Rand: Reiter Übersicht, Medien, Wetter, Auslastung.
// Geladen ist immer nur der sichtbare Reiter (beim Wechsel kurz auch der vorige).
// Alle Reiter sind gleich hoch: die Fläche springt beim Wechseln nicht.
Klappe {
    id: fenster

    readonly property real mass: Math.max(80, Math.min(130, Einstellungen.wert("uebersicht.groesse", 100))) / 100
    readonly property bool skaliert: mass !== 1 // Schrift.qml und Symbol.qml zeichnen dann Kurven statt fertiger Pixel
    readonly property int rand: 16
    readonly property int innen: 770
    readonly property var alle: [
        { id: "dashboard", symbol: "dashboard", text: Sprache.t("Übersicht", "Overview"), datei: "SeiteDashboard.qml" },
        { id: "medien", symbol: "queue_music", text: Sprache.t("Medien", "Media"), datei: "SeiteMedien.qml" },
        { id: "wetter", symbol: "partly_cloudy_day", text: Sprache.t("Wetter", "Weather"), datei: "SeiteWetter.qml" },
        { id: "auslastung", symbol: "speed", text: Sprache.t("Auslastung", "Performance"), datei: "SeiteAuslastung.qml" }
    ]
    readonly property var reiter: {
        const ids = Einstellungen.wert("uebersicht.reiter", ["dashboard", "medien", "wetter", "auslastung"]);
        const l = ids.filter((id, i) => ids.indexOf(id) === i).map(id => alle.find(r => r.id === id)).filter(r => r);
        return l.length > 0 ? l : [alle[0]];
    }

    property string gewaehlt: Flaechen.gemerkt.uebersicht ?? "" // zuletzt offener Reiter, nur im Speicher
    onGewaehltChanged: Flaechen.gemerkt.uebersicht = gewaehlt // übersteht das Freigeben der Fläche
    readonly property int stelle: Math.max(0, reiter.findIndex(r => r.id === gewaehlt))
    readonly property string seite: (reiter[stelle] ?? reiter[0])?.id ?? "dashboard"
    property string vorige: ""
    property int richtung: 1
    // Feste Höhe für alle Reiter; was mehr braucht (viele Karten), rollt.
    readonly property int inhaltHoehe: 500

    name: "uebersicht"
    lage: "oben"
    haftet: true
    breite: Math.round((innen + 2 * rand) * mass)
    hoehe: Math.round((leiste.hoehe + inhaltHoehe + rand) * mass)

    function waehle(id) {
        const neu = reiter.findIndex(r => r.id === id);
        if (neu < 0 || id === seite)
            return;
        richtung = neu > stelle ? 1 : -1;
        vorige = Bewegung.an && auf > 0.5 ? seite : "";
        gewaehlt = id;
        gleiten.restart();
    }
    function weiter(schritt) {
        waehle(reiter[(stelle + schritt + reiter.length) % reiter.length].id);
    }
    function springe() {
        const start = Einstellungen.wert("uebersicht.start", "zuletzt");
        if (reiter.some(r => r.id === Flaechen.seite))
            waehle(Flaechen.seite);
        else if (start !== "zuletzt")
            waehle(start);
    }
    onGeoeffnet: springe()
    Component.onCompleted: springe()
    Connections {
        target: Flaechen
        function onSeiteChanged() {
            if (fenster.offen && Flaechen.seite !== "")
                fenster.springe();
        }
    }

    Item {
        id: rahmen
        width: parent.width / fenster.mass
        height: parent.height / fenster.mass
        scale: fenster.mass
        transformOrigin: Item.TopLeft
        focus: true

        // Wer in ein Feld schreibt, will bleiben: ab da schließt nur noch Esc oder ein Klick daneben.
        readonly property var feld: Window.activeFocusItem
        onFeldChanged: if (fenster.perMaus && feld?.cursorPosition !== undefined)
            Flaechen.perMaus = false

        Keys.onPressed: e => {
            const strg = e.modifiers & Qt.ControlModifier;
            if (e.key === Qt.Key_Right || strg && e.key === Qt.Key_Tab)
                fenster.weiter(1);
            else if (e.key === Qt.Key_Left || strg && e.key === Qt.Key_Backtab)
                fenster.weiter(-1);
            else
                return;
            e.accepted = true;
        }

        // Stufe schlicht heißt deckend: sonst schimmern Leiste und Widgets darunter durch.
        Rectangle {
            visible: Optik.stufe === "schlicht"
            anchors.fill: parent
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Optik.rundung
            bottomRightRadius: Optik.rundung
            color: Qt.alpha(Optik.glasGrund, 0.85)
        }
        ReiterLeiste {
            id: leiste
            readonly property real hoehe: visible ? 58 : fenster.rand
            visible: fenster.reiter.length > 1
            x: fenster.rand
            y: 10
            width: parent.width - 2 * x
            height: 36
            reiter: fenster.reiter
            stelle: fenster.stelle
            onGewaehlt: id => fenster.waehle(id)
            onWeiter: schritt => fenster.weiter(schritt)
        }

        Item {
            id: buehne
            property real lauf: 1 // 0…1 beim Wechsel
            y: leiste.hoehe
            width: parent.width
            height: parent.height - y
            clip: lauf < 1 || fenster.auf > 0.999
            NumberAnimation {
                id: gleiten
                target: buehne
                property: "lauf"
                from: 0
                to: 1
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
                onStopped: if (!running)
                    fenster.vorige = ""
            }
            Repeater {
                model: ScriptModel {
                    values: fenster.reiter
                    objectProp: "id"
                }
                Flickable {
                    id: blatt
                    required property var modelData
                    readonly property bool hier: modelData.id === fenster.seite
                    readonly property bool geht: modelData.id === fenster.vorige
                    visible: hier || geht
                    x: fenster.rand + (hier ? fenster.richtung * (1 - buehne.lauf) : -fenster.richtung * buehne.lauf) * 130
                    width: fenster.innen
                    height: parent.height
                    opacity: hier ? Math.max(0, buehne.lauf * 1.5 - 0.5) : Math.max(0, 1 - buehne.lauf * 2.2)
                    enabled: hier
                    contentHeight: inhalt.height + fenster.rand
                    interactive: contentHeight > height + 1
                    boundsBehavior: Flickable.StopAtBounds
                    Loader {
                        id: inhalt
                        width: parent.width
                        height: Math.max(fenster.inhaltHoehe, item?.implicitHeight ?? 0)
                        active: fenster.visible && blatt.visible
                        source: Qt.resolvedUrl(blatt.modelData.datei)
                        onLoaded: if (blatt.modelData.id === "dashboard")
                            item.wechsle.connect(id => fenster.waehle(id))
                    }
                }
            }
        }
    }
}
