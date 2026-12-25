import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "Rechnen.js" as Rechnen
import "../../module/suche/Einheiten.js" as Masse

// Einheiten: eine Zahl eingeben, alle passenden Einheiten auf einen Blick. Dieselbe Liste wie in der Suche.
Item {
    id: wurzel

    property bool aktiv: false
    property int kopiert: -1
    Timer {
        id: kopiertWeg
        interval: 1400
        onTriggered: wurzel.kopiert = -1
    }
    readonly property var namen: [["Länge", "Length", "straighten"], ["Gewicht", "Weight", "scale"], ["Volumen", "Volume", "water_drop"], ["Fläche", "Area", "crop_square"], ["Tempo", "Speed", "speed"], ["Daten", "Data", "database"], ["Zeit", "Time", "schedule"], ["Energie", "Energy", "bolt"], ["Leistung", "Power", "electric_meter"], ["Druck", "Pressure", "compress"], ["Winkel", "Angle", "architecture"], ["Temperatur", "Temperature", "thermostat"], ["Währung", "Currency", "euro"]]
    // Je Art die Einheiten als [Anzeige, Faktor]; Temperatur rechnet anders.
    readonly property int temperatur: Masse.ARTEN.length
    readonly property int waehrung: Masse.ARTEN.length + 1
    readonly property var arten: Masse.ARTEN.map(a => a.map(e => [e[0], e[1]])).concat([[["°C", 0], ["°F", 0], ["K", 0]], waehrungen])
    // Ohne Kurse gibt es nur den Euro: dann keine Ergebnisse, nur der Hinweis.
    // Währungen: Referenzkurse der Europäischen Zentralbank (frankfurter.dev, ohne Schlüssel), einmal am Tag geholt
    // und nur, wenn jemand die Währungen öffnet. Faktor = Wert eines Stücks in Euro.
    readonly property var wichtig: ["EUR", "USD", "GBP", "CHF", "PLN", "CZK", "SEK", "NOK", "DKK", "HUF", "TRY", "JPY", "CNY", "CAD", "AUD"]
    property var kurse: ({}) // { datum, zeit, raten: { USD: 1.08, … } }
    readonly property var waehrungen: [["EUR", 1]].concat(Object.keys(kurse.raten ?? {}).filter(k => k !== "EUR" && kurse.raten[k] > 0 && wichtig.indexOf(k) >= 0).sort((a, b) => {
            const x = wichtig.indexOf(a), y = wichtig.indexOf(b);
            return (x < 0 ? 99 : x) - (y < 0 ? 99 : y) || a.localeCompare(b);
        }).map(k => [k, 1 / kurse.raten[k]]))
    property bool kurseLaden: false
    property bool kurseFehler: false
    Component.onCompleted: if (art === waehrung)
        holeKurse()
    function holeKurse() {
        if (kurseLaden || (kurse.zeit && Date.now() - kurse.zeit < 12 * 3600000))
            return;
        kurseLaden = true;
        kurseFehler = false;
        const x = new XMLHttpRequest();
        x.timeout = 10000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE)
                return;
            kurseLaden = false;
            try {
                const o = JSON.parse(x.responseText);
                if (x.status !== 200 || typeof o.rates !== "object")
                    throw 0;
                const raten = {};
                for (const k of Object.keys(o.rates))
                    if (/^[A-Z]{3}$/.test(k) && typeof o.rates[k] === "number" && o.rates[k] > 0)
                        raten[k] = o.rates[k];
                kurse = { datum: String(o.date ?? "").slice(0, 10), zeit: Date.now(), raten: raten };
                kursDatei.setText(JSON.stringify(kurse) + "\n");
            } catch (e) {
                kurseFehler = true;
            }
        };
        x.open("GET", "https://api.frankfurter.dev/v1/latest");
        x.send();
    }
    FileView {
        id: kursDatei
        path: Einstellungen.zustandOrdner + "/rechner-kurse.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            try {
                const o = JSON.parse(text() || "{}");
                if (o && typeof o.raten === "object")
                    wurzel.kurse = o;
            } catch (e) {}
        }
    }
    property int art: Math.max(0, Math.min(arten.length - 1, Einstellungen.wert("rechner.einheitArt", 0)))
    property int von: vorgabe(art)
    readonly property var einheiten: arten[art]
    readonly property var zahl: Rechnen.rechne(eingabe.text === "" ? "1" : eingabe.text, true, 0)

    onAktivChanged: if (aktiv)
        eingabe.feld.forceActiveFocus()
    onArtChanged: {
        von = vorgabe(art);
        if (art === waehrung)
            holeKurse();
    }
    function vorgabe(a) {
        return [2, 2, 3, 1, 0, 2, 1, 0, 1, 1, 0, 0, 0][a] ?? 0; // m, kg, l, m², km/h, GB, s … €
    }
    function fokus() {
        eingabe.feld.forceActiveFocus();
    }

    function umrechnen(n, a, b) {
        if (art === temperatur) {
            const c = a === 0 ? n : a === 1 ? (n - 32) / 1.8 : n - 273.15;
            return b === 0 ? c : b === 1 ? c * 1.8 + 32 : c + 273.15;
        }
        return n * einheiten[a][1] / einheiten[b][1];
    }

    // Arten: eine Zeile, waagrecht verschiebbar (Rad oder Ziehen) – keine verwaiste zweite Reihe.
    ListView {
        id: leiste
        width: parent.width
        height: 36
        orientation: ListView.Horizontal
        spacing: 6
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.namen
        currentIndex: wurzel.art
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        // Auch beim Öffnen: die gemerkte Art soll zu sehen sein, nicht hinter dem Rand liegen.
        onContentWidthChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        onWidthChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Knopf {
            required property var modelData
            required property int index
            height: 36
            symbol: modelData[2]
            text: Sprache.t(modelData[0], modelData[1])
            aktiv: wurzel.art === index
            flach: wurzel.art !== index
            onGedrueckt: {
                Einstellungen.setze("rechner.einheitArt", index);
                eingabe.feld.forceActiveFocus();
            }
        }
        // Weicher Rand rechts, solange es weitergeht
        Rectangle {
            visible: leiste.contentX + leiste.width < leiste.contentWidth - 2
            x: leiste.contentX + leiste.width - width
            z: 2
            width: 48
            height: leiste.height
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: Qt.alpha(Rahmen.inhalt, 0)
                }
                GradientStop {
                    position: 1
                    color: Rahmen.inhalt
                }
            }
        }
        WheelHandler {
            orientation: Qt.Vertical
            onWheel: w => leiste.contentX = Math.max(0, Math.min(leiste.contentWidth - leiste.width, leiste.contentX - w.angleDelta.y))
        }
    }

    Karte {
        id: oben
        y: leiste.height + 10
        width: parent.width
        height: Math.max(104, wahl.height + 32)
        radius: Optik.kartenRundung + 4
        Suchfeld {
            id: eingabe
            x: 18
            y: 18
            width: Math.min(300, parent.width * 0.4)
            height: 48
            symbol: "edit"
            groesse: Optik.gross + 8
            hinweis: "1"
        }
        Schrift {
            x: 18
            anchors.top: eingabe.bottom
            anchors.topMargin: 8
            width: eingabe.width
            leise: true
            groesse: Optik.klein
            text: wurzel.zahl === null ? Sprache.t("Keine Zahl", "Not a number") : wurzel.art !== wurzel.waehrung ? Sprache.t("Rechnen geht auch, z. B. 3*12", "You can calculate too, e.g. 3*12") : wurzel.kurseLaden ? Sprache.t("Kurse werden geholt …", "Getting rates …") : wurzel.kurseFehler && !wurzel.kurse.datum ? Sprache.t("Keine Verbindung für die Kurse", "Can’t get the rates") : wurzel.kurse.datum ? Sprache.t("EZB-Kurs vom ", "ECB rate of ") + new Date(wurzel.kurse.datum + "T12:00").toLocaleDateString(Sprache.gebiet, "dd.MM.yyyy") : ""
            color: wurzel.zahl === null || (wurzel.art === wurzel.waehrung && wurzel.kurseFehler && !wurzel.kurse.datum) ? Optik.warnung : Optik.leise
        }
        Flow {
            id: wahl
            anchors {
                left: eingabe.right
                right: parent.right
                top: parent.top
                margins: 16
            }
            spacing: 6
            Repeater {
                model: wurzel.einheiten
                Knopf {
                    required property var modelData
                    required property int index
                    height: 30
                    text: Masse.name(modelData[0], Sprache.deutsch)
                    aktiv: wurzel.von === index
                    onGedrueckt: {
                        wurzel.von = index;
                        eingabe.feld.forceActiveFocus();
                    }
                }
            }
        }
    }

    // Ergebnisse
    Karte {
        y: oben.y + oben.height + 12
        width: parent.width
        height: parent.height - y
        radius: Optik.kartenRundung + 4
        GridView {
            id: gitter
            anchors.fill: parent
            anchors.margins: 10
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            cellWidth: width / Math.max(1, Math.floor(width / 260))
            cellHeight: 76
            model: wurzel.zahl === null ? [] : wurzel.einheiten.map((e, i) => i).filter(i => i !== wurzel.von)
            delegate: Item {
                id: feld
                required property int modelData
                readonly property real wert: wurzel.umrechnen(wurzel.zahl, wurzel.von, modelData)
                // Geld mit zwei Stellen (sehr kleine Kurse mit vier), alles andere wie immer
                readonly property string text: wurzel.art === wurzel.waehrung && isFinite(wert) ? Number(wert).toLocaleString(Sprache.gebiet, "f", Math.abs(wert) < 1 ? 4 : 2) : Rechnen.kurz(wert, Sprache.gebiet)
                readonly property string genau: Rechnen.zeige(wert, Sprache.gebiet)
                width: gitter.cellWidth
                height: gitter.cellHeight
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 3
                    radius: Optik.kartenRundung
                    color: maus.containsMouse ? Optik.beruehrt : "transparent"
                }
                Schrift {
                    x: 14
                    y: 12
                    width: parent.width - 28
                    text: feld.text
                    groesse: Optik.gross + 9
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                }
                Schrift {
                    x: 14
                    y: 44
                    width: parent.width - 28
                    // Beim Überfahren der genaue Wert, ein Klick kopiert ihn.
                    text: wurzel.kopiert === feld.modelData ? Sprache.t("Kopiert", "Copied") : maus.containsMouse && feld.genau !== feld.text ? "= " + feld.genau : Masse.name(wurzel.einheiten[feld.modelData][0], Sprache.deutsch)
                    color: wurzel.kopiert === feld.modelData ? Optik.gut : Optik.leise
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.clipboardText = Rechnen.roh(feld.wert, Sprache.deutsch);
                        wurzel.kopiert = feld.modelData;
                        kopiertWeg.restart();
                    }
                }
            }
        }
    }
}
