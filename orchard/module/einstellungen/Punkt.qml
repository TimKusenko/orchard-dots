import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.karten
import "finden.js" as Finden

// Eine Zeile in den Einstellungen. p.wenn: ["optik.stufe", "glas", …] zeigt sie nur bei diesen Werten.
Item {
    id: wurzel

    property var p: ({})
    readonly property var wert: p.w ? Einstellungen.wert(p.w) : undefined
    readonly property string titel: Sprache.t(p.de ?? "", p.en ?? "")

    property bool gesucht: false // aus der Suche angesprungen
    property bool markiert: false // mit den Pfeiltasten in den Treffern gewählt
    property string frage: "" // Suchwörter: Treffer im Titel und Erklärtext hervorheben
    property bool pfad: false // Zwischenüberschrift der Seite über dem Titel zeigen (Treffer, Geändert-Liste)
    readonly property bool hervorheben: frage !== "" && Einstellungen.wert("einstellungen.hervorheben", true)
    readonly property var vorgabe: p.w !== undefined && eigen && Einstellungen.wert("einstellungen.geaenderteZeigen", true) ? Finden.vorgabeText(p, Einstellungen._hole(Einstellungen.vorgaben, p.w.split("."))) : null
    function _zeig(t) {
        return hervorheben ? Finden.markiere(t, frage, Optik.akzent) : t;
    }
    readonly property bool eigen: p.w !== undefined && JSON.stringify(wert) !== JSON.stringify(Einstellungen._hole(Einstellungen.vorgaben, p.w.split(".")))

    // wenn: eine Bedingung ["name", wert, …] oder mehrere [["name", …], ["name", …]], die alle gelten müssen.
    visible: !p.wenn || (typeof p.wenn[0] === "string" ? [p.wenn] : p.wenn).every(b => b.slice(1).indexOf(Einstellungen.wert(b[0])) >= 0)
    property bool farbeOffen: false // Farbwähler aufgeklappt
    implicitHeight: spalte.implicitHeight + 26

    // Aus der Suche angesprungen: leuchtet kurz in der Akzentfarbe auf.
    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: Math.max(6, Optik.kartenRundung - 4)
        color: Qt.alpha(Optik.akzent, 0.14)
        border.width: 2
        border.color: Optik.akzent
        opacity: wurzel.gesucht ? 1 : wurzel.markiert ? 0.55 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.an ? 600 : 0
            }
        }
    }
    Rectangle {
        visible: wurzel.y > 0
        x: 16
        width: parent.width - 32
        height: 1
        color: Optik.linie
        opacity: 0.7
    }

    ColumnLayout {
        id: spalte
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            margins: 16
        }
        spacing: 8

        // Woher der Treffer stammt: die Zwischenüberschrift der Seite.
        Schrift {
            visible: wurzel.pfad && (wurzel.p._kopf ?? null) !== null
            Layout.fillWidth: true
            Layout.bottomMargin: -6
            stufe: "abschnitt"
            text: wurzel.p._kopf ? Sprache.t(wurzel.p._kopf[0], wurzel.p._kopf[1]) : ""
        }
        RowLayout {
            Layout.fillWidth: true
            visible: ["tasten", "info", "bau"].indexOf(wurzel.p.art) < 0
            spacing: 12
            Schrift {
                Layout.fillWidth: true
                textFormat: wurzel.hervorheben ? Text.StyledText : Text.PlainText
                text: wurzel._zeig(wurzel.titel)
            }
            // Geändert: die Vorgabe in Worten, daneben der Weg zurück.
            Schrift {
                visible: wurzel.vorgabe !== null
                Layout.maximumWidth: 160
                stufe: "klein"
                text: wurzel.vorgabe ? Sprache.t("Vorgabe: ", "Default: ") + Sprache.t(wurzel.vorgabe[0], wurzel.vorgabe[1]) : ""
            }
            Knopf {
                visible: wurzel.eigen
                Layout.preferredHeight: 26
                flach: true
                symbol: "undo"
                symbolGroesse: 15
                opacity: beruehrt || activeFocus ? 1 : 0.6
                Accessible.name: Sprache.t("Auf die Vorgabe zurück", "Back to the default")
                onGedrueckt: Einstellungen.zuruecksetzen(wurzel.p.w)
            }
            Loader {
                sourceComponent: wurzel.p.art === "schalter" ? schalter : wurzel.p.art === "regler" ? regler : wurzel.p.art === "text" || wurzel.p.art === "farbe" ? feld : wurzel.p.art === "bilder" ? bilder : wurzel.p.art === "befehl" ? befehl : null
            }
        }
        Schrift {
            visible: text !== ""
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            stufe: "klein"
            elide: Text.ElideNone
            textFormat: wurzel.hervorheben ? Text.StyledText : Text.PlainText
            text: wurzel._zeig(Sprache.t(wurzel.p.hde ?? "", wurzel.p.hen ?? ""))
        }
        // Farbwähler unter der Zeile; erst beim Aufklappen geladen.
        Loader {
            Layout.fillWidth: true
            Layout.topMargin: 4
            active: wurzel.p.art === "farbe" && wurzel.farbeOffen
            visible: active
            sourceComponent: Farbwaehler {
                farbe: wurzel.wert ?? "#5b8def"
                Component.onCompleted: if (wurzel.p.vorschlaege)
                    vorschlaege = wurzel.p.vorschlaege
                lesbar: wurzel.p.lesbar ?? ""
                onGewaehlt: f => Einstellungen.setze(wurzel.p.w, f)
            }
        }
        Loader {
            Layout.fillWidth: true
            active: ["wahl", "tasten", "info", "karten", "widgets", "bau", "reihe", "schrift"].indexOf(wurzel.p.art) >= 0
            visible: active
            sourceComponent: wurzel.p.art === "wahl" ? wahl : wurzel.p.art === "schrift" ? schrift : wurzel.p.art === "tasten" ? tasten : wurzel.p.art === "karten" ? karten : wurzel.p.art === "widgets" ? widgets : wurzel.p.art === "bau" ? bau : wurzel.p.art === "reihe" ? reihe : info
        }
    }

    Component {
        id: schalter
        Schalter {
            an: wurzel.wert === true
            name: wurzel.titel
            onUmgeschaltet: neu => Einstellungen.setze(wurzel.p.w, neu)
        }
    }
    Component {
        id: regler
        RowLayout {
            spacing: 12
            // Rundung zeigt sich gleich an einer kleinen Karte.
            Rectangle {
                visible: wurzel.p.w === "optik.rundung"
                Layout.preferredWidth: 26
                Layout.preferredHeight: 26
                radius: Math.min(13, (wurzel.wert ?? 0) / 48 * 13)
                color: "transparent"
                border.width: 2
                border.color: Optik.leise
            }
            Schieber {
                id: r
                readonly property real spanne: wurzel.p.bis - wurzel.p.von
                Layout.preferredWidth: 230
                name: wurzel.titel
                wert: (wurzel.wert - wurzel.p.von) / spanne
                schritt: wurzel.p.schritt / spanne
                onBewegt: v => {
                    const n = wurzel.p.von + Math.round(v * spanne / wurzel.p.schritt) * wurzel.p.schritt;
                    const g = Number(Math.min(wurzel.p.bis, n).toFixed(2));
                    if (g !== wurzel.wert)
                        Einstellungen.setze(wurzel.p.w, g);
                }
            }
            Schrift {
                Layout.preferredWidth: 52
                horizontalAlignment: Text.AlignRight
                leise: true
                font.features: ({ tnum: 1 })
                text: Number(wurzel.wert).toLocaleString(Sprache.gebiet, "f", wurzel.p.schritt < 1 ? 2 : 0).replace(/[,.]00$/, "") + (wurzel.p.einheit ? " " + wurzel.p.einheit : "")
            }
        }
    }
    Component {
        id: feld
        RowLayout {
            spacing: 8
            // Farbtupfer: Klick klappt den Farbwähler auf und zu.
            Rectangle {
                id: tupfer
                visible: wurzel.p.art === "farbe"
                Layout.preferredWidth: 46
                Layout.preferredHeight: 30
                radius: 15
                color: tupferMaus.containsMouse || wurzel.farbeOffen ? Optik.beruehrt : Optik.erhoben
                border.width: wurzel.farbeOffen || tupfer.activeFocus ? 2 : 1
                border.color: wurzel.farbeOffen || tupfer.activeFocus ? Optik.akzent : Optik.linie
                activeFocusOnTab: visible
                Keys.onReturnPressed: wurzel.farbeOffen = !wurzel.farbeOffen
                Keys.onSpacePressed: wurzel.farbeOffen = !wurzel.farbeOffen
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t("Farbe wählen", "Choose colour")
                Rectangle {
                    x: 4
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22
                    height: 22
                    radius: 11
                    color: wurzel.p.art === "farbe" ? wurzel.wert : "transparent"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, 0.18)
                }
                Symbol {
                    x: 27
                    anchors.verticalCenter: parent.verticalCenter
                    name: "expand_more"
                    groesse: 16
                    color: Optik.leise
                    rotation: wurzel.farbeOffen ? 180 : 0
                    Behavior on rotation {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                MouseArea {
                    id: tupferMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.farbeOffen = !wurzel.farbeOffen
                }
            }
            Suchfeld {
                id: eingabe
                Layout.preferredWidth: wurzel.p.art === "farbe" ? 130 : 270
                symbol: wurzel.p.art === "farbe" ? "colorize" : "edit"
                loeschbar: wurzel.p.art !== "farbe"
                hinweis: wurzel.titel
                text: wurzel.wert ?? ""
                function nimm() {
                    const t = text.trim();
                    if (t === wurzel.wert)
                        return;
                    if (t === "" && !wurzel.p.leer || wurzel.p.art === "farbe" && !/^#[0-9a-fA-F]{6}$/.test(t))
                        text = Qt.binding(() => wurzel.wert ?? "");
                    else
                        Einstellungen.setze(wurzel.p.w, wurzel.p.art === "farbe" ? t.toLowerCase() : t);
                }
                onAngenommen: nimm()
                feld.onActiveFocusChanged: if (!feld.activeFocus)
                    nimm()
            }
        }
    }
    Component {
        id: bilder
        Knopf {
            symbol: "wallpaper"
            text: Sprache.t("Galerie öffnen", "Open gallery")
            onGedrueckt: Flaechen.oeffne("bilder")
        }
    }
    Component {
        id: befehl
        Knopf {
            symbol: "terminal"
            text: Sprache.t(wurzel.p.knopf[0], wurzel.p.knopf[1])
            onGedrueckt: Quickshell.execDetached(["kitty", "--hold", "-e"].concat(wurzel.p.befehl))
        }
    }
    // Wenige kurze Möglichkeiten als Segment, viele oder lange als einzelne Knöpfe.
    Component {
        id: wahl
        Loader {
            // zuBreit: das Segment passt nicht in die Karte, dann umbrechende Knöpfe.
            property bool zuBreit: false
            sourceComponent: !zuBreit && wurzel.p.werte.length <= 4 && wurzel.p.werte.every(w => Sprache.t(w[1], w[2]).length <= 16) ? segment : knoepfe
        }
    }
    Component {
        id: segment
        Item {
            implicitHeight: seg.implicitHeight
            readonly property bool zuBreit: parent !== null && parent.width > 0 && seg.implicitWidth > parent.width
            onZuBreitChanged: if (zuBreit)
                parent.zuBreit = true
            Component.onCompleted: if (zuBreit)
                parent.zuBreit = true
            Segment {
                id: seg
                width: implicitWidth
                height: implicitHeight
                werte: wurzel.p.werte
                wert: wurzel.wert
                onGewaehlt: neu => Einstellungen.setze(wurzel.p.w, neu)
            }
        }
    }
    Component {
        id: schrift
        Schriftwahl {
            schluessel: wurzel.p.w
            fest: wurzel.p.fest ?? false
            leer: wurzel.p.leer ?? false
        }
    }
    Component {
        id: knoepfe
        Flow {
            spacing: 6
            Repeater {
                model: wurzel.p.werte
                Knopf {
                    required property var modelData
                    text: Sprache.t(modelData[1], modelData[2])
                    aktiv: wurzel.wert === modelData[0]
                    onGedrueckt: Einstellungen.setze(wurzel.p.w, modelData[0])
                }
            }
        }
    }
    // Eigener Baukasten aus einer Datei (p.datei), z. B. Glas-Vorschau oder Leiste.
    Component {
        id: bau
        Loader {
            source: Qt.resolvedUrl(wurzel.p.datei + ".qml")
        }
    }
    // Auswahl mit Reihenfolge aus festen Werten: gespeichert wird die Liste der Kennungen.
    Component {
        id: reihe
        ColumnLayout {
            id: folge
            readonly property var namen: wurzel.p.werte.map(w => w[0])
            readonly property var gewaehlt: wurzel.wert.filter(k => namen.indexOf(k) >= 0)
            spacing: 2
            function tausche(i, j) {
                const l = gewaehlt.slice();
                [l[i], l[j]] = [l[j], l[i]];
                Einstellungen.setze(wurzel.p.w, l);
            }
            Repeater {
                model: folge.gewaehlt.concat(folge.namen.filter(k => folge.gewaehlt.indexOf(k) < 0))
                RowLayout {
                    id: fz
                    required property string modelData
                    required property int index
                    readonly property bool an: index < folge.gewaehlt.length
                    readonly property var w: wurzel.p.werte.find(x => x[0] === modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 8
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t(fz.w[1], fz.w[2])
                        leise: !fz.an
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_upward"
                        visible: fz.an && fz.index > 0
                        Accessible.name: Sprache.t("Nach oben", "Move up")
                        onGedrueckt: folge.tausche(fz.index, fz.index - 1)
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_downward"
                        visible: fz.index < folge.gewaehlt.length - 1
                        Accessible.name: Sprache.t("Nach unten", "Move down")
                        onGedrueckt: folge.tausche(fz.index, fz.index + 1)
                    }
                    Schalter {
                        an: fz.an
                        name: Sprache.t(fz.w[1], fz.w[2])
                        onUmgeschaltet: neu => Einstellungen.setze(wurzel.p.w, neu ? folge.gewaehlt.concat([fz.modelData]) : folge.gewaehlt.filter(x => x !== fz.modelData))
                    }
                }
            }
        }
    }
    Component {
        id: karten
        ColumnLayout {
            id: kartenListe
            readonly property var gewaehlt: wurzel.wert.filter(k => Karten.karte(k))
            spacing: 2
            function tausche(i, j) {
                const l = gewaehlt.slice();
                [l[i], l[j]] = [l[j], l[i]];
                Einstellungen.setze(wurzel.p.w, l);
            }
            Repeater {
                model: kartenListe.gewaehlt.concat(Karten.alle.map(k => k.id).filter(k => kartenListe.gewaehlt.indexOf(k) < 0))
                RowLayout {
                    id: kz
                    required property string modelData
                    required property int index
                    readonly property bool an: index < kartenListe.gewaehlt.length
                    readonly property var k: Karten.karte(modelData)
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    spacing: 8
                    Symbol {
                        name: kz.k.symbol
                        color: kz.an ? Optik.text : Optik.leise
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t(kz.k.de, kz.k.en)
                        leise: !kz.an
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_upward"
                        visible: kz.an && kz.index > 0
                        Accessible.name: Sprache.t("Nach oben", "Move up")
                        onGedrueckt: kartenListe.tausche(kz.index, kz.index - 1)
                    }
                    Knopf {
                        flach: true
                        symbol: "arrow_downward"
                        visible: kz.index < kartenListe.gewaehlt.length - 1
                        Accessible.name: Sprache.t("Nach unten", "Move down")
                        onGedrueckt: kartenListe.tausche(kz.index, kz.index + 1)
                    }
                    Schalter {
                        an: kz.an
                        name: Sprache.t(kz.k.de, kz.k.en)
                        onUmgeschaltet: neu => Einstellungen.setze(wurzel.p.w, neu ? kartenListe.gewaehlt.concat([kz.modelData]) : kartenListe.gewaehlt.filter(x => x !== kz.modelData))
                    }
                }
            }
        }
    }
    Component {
        id: widgets
        Flow {
            spacing: 6
            Repeater {
                model: Karten.alle
                Knopf {
                    required property var modelData
                    symbol: modelData.symbol
                    text: Sprache.t(modelData.de, modelData.en)
                    aktiv: wurzel.wert.some(w => w.id === modelData.id)
                    // Neue Karten landen nebeneinander, nicht übereinander.
                    onGedrueckt: Einstellungen.setze(wurzel.p.w, aktiv ? wurzel.wert.filter(w => w.id !== modelData.id) : wurzel.wert.concat([Karten.platz(modelData.id, wurzel.wert)]))
                }
            }
        }
    }
    Component {
        id: tasten
        ColumnLayout {
            id: tastenListe
            property string nimmtAuf: ""
            spacing: 4
            Schrift {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                leise: true
                text: Sprache.t("Auf eine Taste klicken und die neue Kombination drücken. Esc bricht ab, Rücktaste schaltet sie aus. Super ist die Windows-Taste. Eigene Befehle gehören in ~/.config/orchard/eigene.lua.", "Click a shortcut and press the new keys. Esc cancels, Backspace turns it off. Super is the Windows key. Your own commands go into ~/.config/orchard/eigene.lua.")
            }
            Repeater {
                model: Tasten.liste
                RowLayout {
                    id: zeile
                    required property var modelData
                    readonly property string id_: modelData.id
                    readonly property var doppelt: Tasten.doppelt(id_)
                    Layout.fillWidth: true
                    spacing: 8
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t(zeile.modelData.de, zeile.modelData.en)
                    }
                    Schrift {
                        visible: zeile.doppelt !== null
                        color: Optik.warnung
                        groesse: Optik.klein
                        text: Sprache.t("doppelt", "used twice")
                    }
                    Knopf {
                        id: taste
                        readonly property bool nimmt: tastenListe.nimmtAuf === zeile.id_
                        Layout.preferredWidth: 210
                        aktiv: nimmt
                        text: nimmt ? Sprache.t("Tasten drücken …", "Press keys …") : Tasten.taste(zeile.id_) || Sprache.t("aus", "off")
                        onGedrueckt: {
                            tastenListe.nimmtAuf = zeile.id_;
                            taste.forceActiveFocus();
                        }
                        onActiveFocusChanged: if (!activeFocus && nimmt)
                            tastenListe.nimmtAuf = ""
                        Keys.priority: Keys.BeforeItem
                        Keys.onPressed: e => {
                            if (!nimmt)
                                return;
                            e.accepted = true;
                            if (e.key === Qt.Key_Escape)
                                tastenListe.nimmtAuf = "";
                            else if (e.key === Qt.Key_Backspace && e.modifiers === Qt.NoModifier) {
                                Tasten.setze(zeile.id_, "");
                                tastenListe.nimmtAuf = "";
                            } else {
                                const t = Kombination.ausTaste(e);
                                if (t !== "") {
                                    Tasten.setze(zeile.id_, t);
                                    tastenListe.nimmtAuf = "";
                                }
                            }
                        }
                    }
                    Knopf {
                        flach: true
                        symbol: "undo"
                        opacity: Tasten.eigene[zeile.id_] !== undefined ? 1 : 0
                        enabled: opacity > 0
                        Accessible.name: Sprache.t("Vorgabe", "Default")
                        onGedrueckt: Tasten.setze(zeile.id_, null)
                    }
                }
            }
        }
    }
    Component {
        id: info
        ColumnLayout {
            spacing: 6
            Row {
                spacing: 12
                Logo {
                    groesse: 40
                    anchors.verticalCenter: parent.verticalCenter
                }
                Schrift {
                    text: "orchard"
                    groesse: 30
                    font.weight: Font.DemiBold
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
            Schrift {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                leise: true
                text: Sprache.t("Eigene Oberfläche für Arch Linux und Hyprland, gebaut mit Quickshell. Freie Software unter der AGPL-3.0. Herkunft und Lizenzen stehen in CREDITS.md.", "A desktop shell for Arch Linux and Hyprland, built with Quickshell. Free software under the AGPL-3.0. Sources and licences are listed in CREDITS.md.")
            }
            Schrift {
                leise: true
                text: "github.com/TimKusenko/orchard-dots"
            }
            Schrift {
                visible: Einstellungen.fehler !== ""
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Optik.warnung
                text: Sprache.t("einstellungen.json ist fehlerhaft: ", "einstellungen.json has an error: ") + Einstellungen.fehler
            }
        }
    }
}
