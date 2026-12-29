import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender
import "weltkarte.js" as Karte
import "staedte.js" as S
import "zeit.js" as Z

// Weltzeit: Punktkarte mit Tag und Nacht (Dämmerung, Sonnenstand, eigener Ort) oben, darunter die Orte
// mit kleinem Zifferblatt. Der Zeitschieber verschiebt alle Uhren gemeinsam – zum Planen über Zonen hinweg.
Item {
    id: wurzel

    property bool sichtbar: true
    readonly property var eintraege: Einstellungen.wert("uhr.zonen", [])
    readonly property bool sekunden: Einstellungen.wert("uhr.sekunden", true) === true
    readonly property bool analog: Einstellungen.wert("uhr.analog", true) === true
    readonly property bool mitSchieber: Einstellungen.wert("uhr.zeitschieber", true) === true
    property real jetzt: Date.now()
    // Zeitschieber in Minuten (±12 Std.); die angezeigte Zeit ist jetzt + schieber.
    property int schieber: 0
    readonly property real zeit: jetzt + schieber * 60000
    property var versatz: ({})
    property int hier: -new Date().getTimezoneOffset()
    property string ortName: ""
    // Der eigene Ort auf der Karte, wenn die Zeitzone eine bekannte Stadt ist.
    readonly property var hierStadt: {
        for (const s of S.liste)
            if (s[2] === ortName)
                return s;
        return null;
    }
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
    function bewege(i, d) {
        const l = eintraege.slice(), j = i + d;
        if (j < 0 || j >= l.length)
            return;
        const x = l[i];
        l[i] = l[j];
        l[j] = x;
        Einstellungen.setze("uhr.zonen", l);
    }
    function hinzufuegen() {
        auswahl.auf();
    }
    // Tag (> 0.05), Dämmerung oder Nacht an einem Ort; ohne Koordinaten nach der Uhrzeit.
    function licht(eintrag, t) {
        const st = S.stadt(eintrag);
        if (st)
            return Z.hell(st[3], st[4], Z.sonne(wurzel.zeit));
        return t && t.h >= 7 && t.h < 19 ? 1 : -1;
    }
    function versatzText(min) {
        const a = Math.abs(min);
        return (min >= 0 ? "+" : "−") + Math.floor(a / 60) + ":" + Z.zz(a % 60);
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
    // Takt nur, solange Seite und Fenster zu sehen sind; ohne Sekunden viermal je Minute.
    Timer {
        interval: wurzel.sekunden ? 1000 : 15000
        repeat: true
        running: wurzel.visible && wurzel.sichtbar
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
        height: Math.min(width * 0.42, parent.height * (wurzel.mitSchieber ? 0.42 : 0.48))
        Canvas {
            id: karte
            readonly property real breiteGrad: 360
            readonly property real hoeheGrad: Karte.zeilen.length * Karte.schritt
            // Seitenverhältnis der Karte halten
            readonly property real f: Math.min(parent.width / breiteGrad, parent.height / hoeheGrad)
            readonly property var sonne: Z.sonne(wurzel.zeit)
            width: breiteGrad * f
            height: hoeheGrad * f
            anchors.centerIn: parent
            renderStrategy: Canvas.Cooperative
            // Einmal je Minute (bzw. je Schieber-Schritt) neu malen, nie je Sekunde.
            property int minute: Math.floor(wurzel.zeit / 60000)
            onMinuteChanged: requestPaint()
            onWidthChanged: requestPaint()
            property color tag: Optik.text
            property color daemmerung: Optik.akzent
            onTagChanged: requestPaint()
            onDaemmerungChanged: requestPaint()
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const s = Z.sonne(wurzel.zeit);
                const d = Karte.schritt * f, r = Math.max(1, d * 0.34);
                for (let i = 0; i < Karte.zeilen.length; i++) {
                    const z = Karte.zeilen[i], br = Karte.nord - (i + 0.5) * Karte.schritt;
                    for (let j = 0; j < z.length; j++) {
                        if (z.charCodeAt(j) !== 49)
                            continue;
                        const h = Z.hell(br, -180 + (j + 0.5) * Karte.schritt, s);
                        // Tag hell, Nacht dunkel, dazwischen ein weicher Saum in der Akzentfarbe (Dämmerung).
                        const saum = h > -0.12 && h < 0.08;
                        c.fillStyle = saum ? daemmerung : tag;
                        c.globalAlpha = saum ? 0.32 + 2.2 * (h + 0.12) : h > 0 ? 0.42 + 0.3 * Math.min(1, h * 2) : 0.13;
                        c.beginPath();
                        c.arc((j + 0.5) * d, (i + 0.5) * d, r, 0, 2 * Math.PI);
                        c.fill();
                    }
                }
                c.globalAlpha = 1;
            }
            // Sonne: der Punkt, über dem sie gerade im Zenit steht
            Rectangle {
                readonly property real gx: ((karte.sonne.laenge + 540) % 360) * karte.f
                x: gx - width / 2
                y: (Karte.nord - karte.sonne.dekl) * karte.f - height / 2
                width: 18
                height: 18
                radius: 9
                color: Qt.rgba(Optik.vorsicht.r, Optik.vorsicht.g, Optik.vorsicht.b, 0.25)
                Rectangle {
                    anchors.centerIn: parent
                    width: 9
                    height: 9
                    radius: 4.5
                    color: Optik.vorsicht
                }
            }
            // Orte der Liste und der eigene Ort als Punkte mit Namen
            Repeater {
                model: wurzel.eintraege.concat(wurzel.hierStadt ? ["#hier"] : [])
                Item {
                    id: ort
                    required property string modelData
                    readonly property bool eigen: modelData === "#hier"
                    readonly property var stadt: eigen ? wurzel.hierStadt : S.stadt(modelData)
                    visible: stadt !== null
                    x: stadt ? (stadt[4] + 180) * karte.f : 0
                    y: stadt ? (Karte.nord - stadt[3]) * karte.f : 0
                    z: eigen ? 2 : 1
                    Rectangle {
                        x: -width / 2
                        y: -height / 2
                        width: ort.eigen ? 12 : 10
                        height: width
                        radius: width / 2
                        color: ort.eigen ? Optik.text : Optik.akzent
                        border.width: 2
                        border.color: Optik.dunkel ? "#1c1d21" : "#ffffff"
                    }
                    Rectangle {
                        // Beschriftung links vom Punkt, wenn sie rechts aus der Karte ragen würde
                        x: ort.x + 8 + width > karte.width ? -8 - width : 8
                        y: -11
                        width: marke.implicitWidth + 14
                        height: 22
                        radius: 11
                        color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.6) : Qt.rgba(1, 1, 1, 0.85)
                        visible: karte.width > 520
                        Schrift {
                            id: marke
                            anchors.centerIn: parent
                            groesse: Optik.klein - 1
                            font.weight: ort.eigen ? Font.DemiBold : Font.Normal
                            text: {
                                if (ort.eigen)
                                    return Sprache.t("Hier", "Here");
                                const v = wurzel.versatz[S.zone(ort.modelData)];
                                if (!v)
                                    return S.name(ort.modelData, Sprache.deutsch);
                                const t = Z.inZone(wurzel.zeit, v.versatz, wurzel.hier);
                                return S.name(ort.modelData, Sprache.deutsch) + "  " + Z.zz(t.h) + ":" + Z.zz(t.m);
                            }
                        }
                    }
                }
            }
        }
    }

    // ── Hier und Zeitschieber ──
    Item {
        id: kopf
        anchors.top: kartenFlaeche.bottom
        anchors.topMargin: 6
        width: parent.width
        height: wurzel.mitSchieber ? 76 : 44
        Column {
            x: Rahmen.rand
            y: 2
            Schrift {
                stufe: "abschnitt"
                text: wurzel.schieber === 0 ? Sprache.t("Hier", "Here") + (wurzel.ortName !== "" ? "  ·  " + wurzel.ortName.replace(/_/g, " ") : "") : Sprache.t("Geplant", "Planned") + "  ·  " + wurzel.versatzText(wurzel.schieber) + Sprache.t(" Std.", " h")
            }
            Schrift {
                stufe: "ueberschrift"
                color: wurzel.schieber === 0 ? Optik.text : Optik.akzent
                text: new Date(wurzel.zeit).toLocaleString(Sprache.gebiet, wurzel.schieber !== 0 ? "ddd, HH:mm" : wurzel.sekunden ? "HH:mm:ss" : "HH:mm")
                font.features: { "tnum": 1 }
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: Rahmen.rand - 6
            y: 6
            spacing: 6
            Knopf {
                visible: wurzel.schieber !== 0
                flach: true
                symbol: "history"
                text: Sprache.t("Jetzt", "Now")
                onGedrueckt: wurzel.schieber = 0
            }
            Knopf {
                visible: wurzel.eintraege.length > 0
                flach: true
                text: wurzel.bearbeiten ? Sprache.t("Fertig", "Done") : Sprache.t("Bearbeiten", "Edit")
                onGedrueckt: wurzel.bearbeiten = !wurzel.bearbeiten
            }
        }
        Zeitschieber {
            visible: wurzel.mitSchieber
            x: Rahmen.rand - 8
            anchors.bottom: parent.bottom
            width: parent.width - 2 * Rahmen.rand + 16
            minuten: wurzel.schieber
            onBewegt: m => wurzel.schieber = m
        }
    }
    ListView {
        id: liste
        anchors {
            top: kopf.bottom
            topMargin: 4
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
            readonly property var t: v ? Z.inZone(wurzel.zeit, v.versatz, wurzel.hier) : null
            readonly property real h: wurzel.licht(modelData, t)
            width: liste.width
            height: 72
            Rectangle {
                x: Rahmen.rand
                anchors.bottom: parent.bottom
                width: parent.width - 2 * Rahmen.rand
                height: 1
                color: Optik.linie
                opacity: 0.6
                visible: z.index < wurzel.eintraege.length - 1
            }
            Row {
                x: Rahmen.rand
                anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                Row {
                    visible: wurzel.bearbeiten
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Knopf {
                        flach: true
                        symbol: "remove_circle"
                        Accessible.name: Sprache.t("Entfernen", "Remove")
                        onGedrueckt: wurzel.weg(z.modelData)
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_upward"
                        enabled: z.index > 0
                        Accessible.name: Sprache.t("Nach oben", "Move up")
                        onGedrueckt: wurzel.bewege(z.index, -1)
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_downward"
                        enabled: z.index < wurzel.eintraege.length - 1
                        Accessible.name: Sprache.t("Nach unten", "Move down")
                        onGedrueckt: wurzel.bewege(z.index, 1)
                    }
                }
                Zifferblatt {
                    visible: wurzel.analog && z.t !== null && !wurzel.bearbeiten
                    anchors.verticalCenter: parent.verticalCenter
                    stunde: z.t ? z.t.h : 0
                    minute: z.t ? z.t.m : 0
                    tag: z.h > 0
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Schrift {
                        stufe: "klein"
                        text: !z.t ? "" : (z.t.tag === 0 ? Sprache.t("Heute", "Today") : z.t.tag > 0 ? Sprache.t("Morgen", "Tomorrow") : Sprache.t("Gestern", "Yesterday")) + ", " + Z.unterschied(z.v.versatz - wurzel.hier, Sprache.deutsch)
                    }
                    Schrift {
                        text: S.name(z.modelData, Sprache.deutsch)
                        stufe: "titel"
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
                    name: z.h > 0.08 ? "light_mode" : z.h > -0.12 ? "wb_twilight" : "dark_mode"
                    color: z.h > -0.12 && z.h <= 0.08 ? Optik.akzent : Optik.leise
                    groesse: 20
                }
                Schrift {
                    text: z.t ? Z.zz(z.t.h) + ":" + Z.zz(z.t.m) : "–"
                    groesse: 38
                    font.weight: Font.Light
                    color: wurzel.schieber === 0 ? Optik.text : Optik.akzent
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
