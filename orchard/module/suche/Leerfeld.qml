import QtQuick
import qs.dienste
import qs.bausteine

// Noch nichts getippt: oft benutzte Programme, offene Fenster, Schnellbefehle.
// Alles liegt in Reihen, damit die Pfeiltasten hindurchführen.
Column {
    id: wurzel

    property int symbolGroesse: 44
    property int reihe: -1 // -1 = noch nichts gewählt
    property int spalte: 0
    property bool nummern: false
    readonly property var apps: Programme.beliebteste(Math.max(4, Math.min(9, Math.floor(width / (symbolGroesse + 44)))))
    readonly property var vorschlaege: Programme.fenster.slice(0, 2).map(f => ({ text: (f.title || "").length > 2 ? f.title : Programme.eintrag(f.appId)?.name ?? f.appId, bild: Programme.symbol(Programme.eintrag(f.appId), f.appId), tue: () => f.activate() })).concat(Ki.an ? Ki.schnell.slice(0, 4 - Math.min(2, Programme.fenster.length)).map(q => ({ text: Sprache.t(q.frageDe, q.frageEn), symbol: q.symbol, tue: () => Ki.auskunft(q.id, true) })) : []).slice(0, width < 640 ? 2 : 4)
    readonly property int proReihe: width < 640 ? 3 : 4
    readonly property var kacheln: Aktionen.kacheln.slice(0, proReihe * 2)
    readonly property var reihen: [apps.length, vorschlaege.length, Math.min(proReihe, kacheln.length), Math.max(0, kacheln.length - proReihe)]
    signal setze(string text)
    signal fertig

    spacing: 8

    function bewege(dx, dy) {
        if (dy !== 0) {
            let r = reihe + dy;
            while (r >= 0 && r < reihen.length && reihen[r] === 0)
                r += dy;
            if (r >= reihen.length)
                return;
            const alt = reihe < 0 ? 0 : spalte / Math.max(1, reihen[reihe] - 1);
            reihe = Math.max(-1, r);
            spalte = reihe < 0 ? 0 : Math.round(alt * (reihen[reihe] - 1));
        } else if (reihe >= 0)
            spalte = (spalte + dx + reihen[reihe]) % reihen[reihe];
    }
    function nimm() {
        if (reihe === 0)
            starte(apps[spalte]);
        else if (reihe === 1)
            los(vorschlaege[spalte]);
        else if (reihe > 1)
            schalte(kacheln[(reihe - 2) * proReihe + spalte]);
    }
    function starte(p) {
        if (!p)
            return;
        fertig();
        Programme.starteGezaehlt(p);
    }
    function los(v) {
        if (!v)
            return;
        fertig();
        v.tue();
    }
    function schalte(a) {
        if (!a)
            return;
        if (a.text !== undefined) {
            setze(a.text);
            return;
        }
        if (!a.bleibt)
            fertig();
        a.tue();
    }

    component Titel: Schrift {
        leftPadding: 4
        height: 20
        groesse: Optik.klein
        font.weight: Font.DemiBold
        leise: true
    }

    Titel {
        text: Sprache.t("Oft benutzt", "Used often")
    }
    Row {
        width: parent.width
        Repeater {
            model: wurzel.apps
            Item {
                id: app
                required property var modelData
                required property int index
                readonly property bool dran: wurzel.reihe === 0 && wurzel.spalte === index
                width: wurzel.width / wurzel.apps.length
                height: wurzel.symbolGroesse + 42
                Accessible.role: Accessible.Button
                Accessible.name: modelData.name
                Accessible.onPressAction: wurzel.starte(modelData)
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: Optik.kartenRundung
                    color: app.dran ? Qt.alpha(Optik.akzent, 0.34) : appMaus.containsMouse ? Optik.beruehrt : "transparent"
                    Behavior on color {
                        ColorAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Image {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 9
                    width: wurzel.symbolGroesse
                    height: width
                    source: Programme.symbol(app.modelData)
                    sourceSize: Qt.size(width * 2, height * 2)
                    asynchronous: true
                    scale: appMaus.pressed ? 0.9 : 1
                }
                Schrift {
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 8
                    x: 6
                    width: parent.width - 12
                    horizontalAlignment: Text.AlignHCenter
                    groesse: Optik.klein
                    text: wurzel.nummern && app.index < 9 ? Sprache.t("Strg ", "Ctrl ") + (app.index + 1) : app.modelData.name
                    color: wurzel.nummern ? Optik.akzent : Optik.text
                }
                MouseArea {
                    id: appMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: wurzel.starte(app.modelData)
                }
            }
        }
    }
    Titel {
        visible: wurzel.vorschlaege.length > 0
        text: Sprache.t("Vorschläge", "Suggestions")
    }
    Row {
        visible: wurzel.vorschlaege.length > 0
        width: parent.width
        spacing: 8
        Repeater {
            model: wurzel.vorschlaege
            Karte {
                id: vorschlag
                required property var modelData
                required property int index
                readonly property bool dran: wurzel.reihe === 1 && wurzel.spalte === index
                width: (wurzel.width - 8 * (wurzel.vorschlaege.length - 1)) / wurzel.vorschlaege.length
                height: 36
                radius: 18
                beruehrt: vMaus.containsMouse
                border.width: dran ? 2 : Optik.glas ? 1 : 0
                border.color: dran ? Optik.akzent : Optik.kartenLinie
                Accessible.role: Accessible.Button
                Accessible.name: modelData.text
                Image {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    visible: !!vorschlag.modelData.bild
                    source: vorschlag.modelData.bild ?? ""
                    sourceSize: Qt.size(40, 40)
                }
                Symbol {
                    x: 11
                    anchors.verticalCenter: parent.verticalCenter
                    visible: !!vorschlag.modelData.symbol
                    name: vorschlag.modelData.symbol ?? ""
                    color: Optik.akzent
                }
                Schrift {
                    x: 38
                    width: parent.width - 50
                    height: parent.height
                    text: vorschlag.modelData.text
                }
                MouseArea {
                    id: vMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: wurzel.los(vorschlag.modelData)
                }
            }
        }
    }
    Titel {
        text: Sprache.t("Schnell erledigt", "Quickly done")
    }
    Grid {
        columns: wurzel.proReihe
        spacing: 8
        Repeater {
            model: wurzel.kacheln.length
            Karte {
                id: kachel
                required property int index
                readonly property var a: wurzel.kacheln[index] ?? ({ symbol: "", de: "", en: "" })
                readonly property bool an: a.an === true
                readonly property bool dran: wurzel.reihe > 1 && (wurzel.reihe - 2) * wurzel.proReihe + wurzel.spalte === index
                width: Math.floor((wurzel.width - 8 * (wurzel.proReihe - 1)) / wurzel.proReihe)
                height: 52
                beruehrt: kMaus.containsMouse
                border.width: dran ? 2 : Optik.glas ? 1 : 0
                border.color: dran ? Optik.akzent : Optik.kartenLinie
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t(a.de, a.en)
                Accessible.onPressAction: wurzel.schalte(a)
                Rectangle {
                    id: scheibe
                    x: 9
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34
                    height: 34
                    radius: 17
                    color: kachel.an ? Optik.akzent : Optik.dunkel ? Optik.beruehrt : Qt.rgba(0, 0, 0, 0.07)
                    Behavior on color {
                        ColorAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                    Symbol {
                        anchors.centerIn: parent
                        name: kachel.a.kachelSymbol ?? kachel.a.symbol
                        voll: kachel.an
                        color: kachel.an ? Optik.aufAkzent : Optik.text
                    }
                }
                Column {
                    anchors {
                        left: scheibe.right
                        leftMargin: 10
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    Schrift {
                        width: parent.width
                        text: kachel.a.kurz ? Sprache.t(kachel.a.kurz[0], kachel.a.kurz[1]) : Sprache.t(kachel.a.de, kachel.a.en)
                    }
                    Schrift {
                        width: parent.width
                        visible: kachel.a.an !== undefined
                        text: kachel.an ? Sprache.t("An", "On") : Sprache.t("Aus", "Off")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: kMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.schalte(kachel.a);
                    }
                }
            }
        }
    }
}
