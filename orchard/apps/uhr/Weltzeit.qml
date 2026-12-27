import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender
import "weltkarte.js" as Karte
import "staedte.js" as S
import "zeit.js" as Z

// Weltzeit: Punktkarte mit Tag und Nacht oben, darunter die Liste der Orte.
Item {
    id: wurzel

    readonly property var eintraege: Einstellungen.wert("uhr.zonen", [])
    readonly property bool sekunden: Einstellungen.wert("uhr.sekunden", true) === true
    property real jetzt: Date.now()
    property var versatz: ({})
    property int hier: -new Date().getTimezoneOffset()
    property string ortName: ""
    property bool bearbeiten: false

    function lade() {
        ruf.rufe(["orchard-kalender", "versatz", "-"], JSON.stringify({ zonen: eintraege.map(e => S.zone(e)) }));
    }
    function dazu(e) {
        if (eintraege.indexOf(e) < 0)
            Einstellungen.setze("uhr.zonen", eintraege.concat([e]));
    }
    function weg(e) {
        Einstellungen.setze("uhr.zonen", eintraege.filter(x => x !== e));
    }
    function hinzufuegen() {
        auswahl.auf();
    }
    onEintraegeChanged: lade()
    Component.onCompleted: lade()

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.zonen) {
                wurzel.versatz = o.zonen;
                wurzel.hier = o.ortVersatz;
                wurzel.ortName = o.ort ?? "";
            }
        }
    }
    Timer {
        interval: wurzel.sekunden ? 1000 : 15000
        repeat: true
        running: wurzel.visible
        triggeredOnStart: true
        onTriggered: {
            wurzel.jetzt = Date.now();
            // Sommerzeit-Wechsel: dann neu fragen
            for (const k in wurzel.versatz)
                if (wurzel.versatz[k].wechsel > 0 && wurzel.versatz[k].wechsel <= wurzel.jetzt) {
                    wurzel.lade();
                    break;
                }
        }
    }

    // ── Karte ──
    Item {
        id: kartenFlaeche
        x: Rahmen.rand
        y: 8
        width: parent.width - 2 * Rahmen.rand
        height: Math.min(width * 0.42, parent.height * 0.5)
        Canvas {
            id: karte
            readonly property real breiteGrad: 360
            readonly property real hoeheGrad: Karte.zeilen.length * Karte.schritt
            // Seitenverhältnis der Karte halten
            readonly property real f: Math.min(parent.width / breiteGrad, parent.height / hoeheGrad)
            width: breiteGrad * f
            height: hoeheGrad * f
            anchors.centerIn: parent
            property int minute: Math.floor(wurzel.jetzt / 60000)
            onMinuteChanged: requestPaint()
            onWidthChanged: requestPaint()
            property color tag: Optik.text
            property color akzent: Optik.akzent
            onTagChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const s = Z.sonne(wurzel.jetzt);
                const d = Karte.schritt * f, r = Math.max(1, d * 0.34);
                for (let i = 0; i < Karte.zeilen.length; i++) {
                    const z = Karte.zeilen[i], br = Karte.nord - (i + 0.5) * Karte.schritt;
                    for (let j = 0; j < z.length; j++) {
                        if (z.charCodeAt(j) !== 49)
                            continue;
                        const la = -180 + (j + 0.5) * Karte.schritt;
                        const h = Z.hell(br, la, s);
                        c.globalAlpha = h > 0.05 ? 0.62 : h > -0.1 ? 0.36 : 0.16;
                        c.fillStyle = tag;
                        c.beginPath();
                        c.arc((j + 0.5) * d, (i + 0.5) * d, r, 0, 2 * Math.PI);
                        c.fill();
                    }
                }
                c.globalAlpha = 1;
            }
            // Orte der Liste als Punkte mit Namen
            Repeater {
                model: wurzel.eintraege.concat(["#hier"])
                Item {
                    id: ort
                    required property string modelData
                    readonly property var stadt: modelData === "#hier" ? null : S.stadt(modelData)
                    visible: stadt !== null
                    x: stadt ? (stadt[4] + 180) * karte.f : 0
                    y: stadt ? (Karte.nord - stadt[3]) * karte.f : 0
                    Rectangle {
                        x: -5
                        y: -5
                        width: 10
                        height: 10
                        radius: 5
                        color: Optik.akzent
                        border.width: 2
                        border.color: Optik.dunkel ? "#1c1d21" : "#ffffff"
                    }
                    Rectangle {
                        x: 8
                        y: -11
                        width: marke.implicitWidth + 12
                        height: 22
                        radius: 11
                        color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.55) : Qt.rgba(1, 1, 1, 0.8)
                        visible: karte.width > 520
                        Schrift {
                            id: marke
                            anchors.centerIn: parent
                            groesse: Optik.klein - 1
                            text: {
                                const v = wurzel.versatz[S.zone(ort.modelData)];
                                if (!v)
                                    return S.name(ort.modelData, Sprache.deutsch);
                                const t = Z.inZone(wurzel.jetzt, v.versatz, wurzel.hier);
                                return S.name(ort.modelData, Sprache.deutsch) + "  " + Z.zz(t.h) + ":" + Z.zz(t.m);
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Liste ──
    Item {
        id: kopf
        anchors.top: kartenFlaeche.bottom
        anchors.topMargin: 6
        width: parent.width
        height: 40
        Schrift {
            x: Rahmen.rand
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Hier: ", "Here: ") + new Date(wurzel.jetzt).toLocaleTimeString(Sprache.gebiet, wurzel.sekunden ? "HH:mm:ss" : "HH:mm") + (wurzel.ortName !== "" ? "  ·  " + wurzel.ortName.replace(/_/g, " ") : "")
            leise: true
            font.features: { "tnum": 1 }
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: Rahmen.rand - 6
            anchors.verticalCenter: parent.verticalCenter
            visible: wurzel.eintraege.length > 0
            flach: true
            text: wurzel.bearbeiten ? Sprache.t("Fertig", "Done") : Sprache.t("Bearbeiten", "Edit")
            onGedrueckt: wurzel.bearbeiten = !wurzel.bearbeiten
        }
    }
    ListView {
        id: liste
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.eintraege
        delegate: Item {
            id: z
            required property string modelData
            required property int index
            readonly property var v: wurzel.versatz[S.zone(modelData)] ?? null
            readonly property var t: v ? Z.inZone(wurzel.jetzt, v.versatz, wurzel.hier) : null
            width: liste.width
            height: 76
            Rectangle {
                x: Rahmen.rand
                anchors.bottom: parent.bottom
                width: parent.width - 2 * Rahmen.rand
                height: 1
                color: Optik.linie
                opacity: 0.6
            }
            Row {
                x: Rahmen.rand
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Knopf {
                    visible: wurzel.bearbeiten
                    anchors.verticalCenter: parent.verticalCenter
                    flach: true
                    symbol: "remove_circle"
                    Accessible.name: Sprache.t("Entfernen", "Remove")
                    onGedrueckt: wurzel.weg(z.modelData)
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Schrift {
                        leise: true
                        groesse: Optik.klein
                        text: !z.t ? "" : (z.t.tag === 0 ? Sprache.t("Heute", "Today") : z.t.tag > 0 ? Sprache.t("Morgen", "Tomorrow") : Sprache.t("Gestern", "Yesterday")) + ", " + Z.unterschied(z.v.versatz - wurzel.hier, Sprache.deutsch)
                    }
                    Schrift {
                        text: S.name(z.modelData, Sprache.deutsch)
                        groesse: 22
                        font.weight: Font.Medium
                    }
                }
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: Rahmen.rand
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: z.t !== null
                    name: z.t && (z.t.h >= 7 && z.t.h < 19) ? "light_mode" : "dark_mode"
                    color: Optik.leise
                    groesse: 20
                }
                Schrift {
                    text: z.t ? Z.zz(z.t.h) + ":" + Z.zz(z.t.m) : "–"
                    groesse: 40
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: wurzel.eintraege.length === 0
            symbol: "public"
            titel: Sprache.t("Keine Orte", "No places")
            text: Sprache.t("Füge Städte hinzu, um ihre Uhrzeit zu sehen.", "Add cities to see their time.")
            knopf: Sprache.t("Stadt hinzufügen", "Add city")
            knopfSymbol: "add"
            onGedrueckt: wurzel.hinzufuegen()
        }
    }

    // ── Stadt wählen ──
    Blatt {
        id: auswahl
        titel: Sprache.t("Stadt hinzufügen", "Add city")
        breite: 420
        property var gefunden: []
        onOffenChanged: if (offen) {
            suche.text = "";
            suche.eingabe.forceActiveFocus();
        }
        Feld {
            id: suche
            width: parent.width
            hinweis: Sprache.t("Stadt oder Zeitzone suchen", "Search city or time zone")
            onGetippt: zonenSuche.restart()
        }
        Timer {
            id: zonenSuche
            interval: 250
            onTriggered: if (suche.text.trim().length >= 3)
                zonenRuf.rufe(["orchard-kalender", "zonen", "-"], JSON.stringify({ suche: suche.text.trim() }))
            else
                auswahl.gefunden = []
        }
        Ruf {
            id: zonenRuf
            onZeile: o => auswahl.gefunden = (o.zonen ?? []).slice(0, 30)
        }
        ListView {
            width: parent.width
            height: 320
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: {
                const q = suche.text.trim().toLowerCase();
                const st = S.liste.filter(s => q === "" || s[0].toLowerCase().indexOf(q) >= 0 || s[1].toLowerCase().indexOf(q) >= 0).map(s => ({ e: s[2] + "#" + (Sprache.deutsch ? s[0] : s[1]), name: Sprache.deutsch ? s[0] : s[1], zone: s[2] }));
                const zonen = auswahl.gefunden.filter(g => !st.some(s => s.zone === g.zone)).map(g => ({ e: g.zone, name: g.stadt, zone: g.zone }));
                return st.concat(zonen);
            }
            delegate: Rectangle {
                id: w
                required property var modelData
                width: ListView.view.width
                height: 40
                radius: 10
                color: wm.containsMouse ? Optik.beruehrt : "transparent"
                Schrift {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: w.modelData.name
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    text: w.modelData.zone.replace(/_/g, " ")
                    leise: true
                    groesse: Optik.klein
                }
                MouseArea {
                    id: wm
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        wurzel.dazu(w.modelData.e);
                        auswahl.zu();
                    }
                }
            }
        }
        knoepfe: [
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: auswahl.zu()
            }
        ]
    }
}
