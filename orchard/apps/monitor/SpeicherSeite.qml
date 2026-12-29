import QtQuick
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "../gemeinsam" as G
import "Speicher.js" as Speicher

// Wer belegt den Arbeitsspeicher? Oben ein Balken: Orchard (Oberfläche, Apps, Dienste) in Akzent-Tönen, andere
// Programme in der zweiten Farbe, dann System und Zwischenspeicher. Darunter die Ziele (Orchard mit System, Leerlauf),
// was zu Orchard gehört und was sich zu schließen lohnt. Gemessen wird nur, solange die Seite offen ist (Messung).
Item {
    id: wurzel

    required property var messung
    readonly property var d: messung.speicher
    readonly property color zweite: Qt.hsla((Optik.akzent.hslHue + 0.42) % 1, Math.min(0.6, Optik.akzent.hslSaturation), Optik.akzent.hslLightness, 1)
    readonly property real zielSystem: Math.max(0.5, Number(Einstellungen.wert("monitor.zielSystem", 1.8)) || 1.8)
    readonly property real zielLeerlauf: Math.max(0.3, Number(Einstellungen.wert("monitor.zielLeerlauf", 1.2)) || 1.2)
    readonly property var vorschlag: Speicher.vorschlaege(d, 6)
    readonly property real luecke: 12
    readonly property bool schmal: width < 820

    Component.onCompleted: messung.speicherZeigen = true
    Component.onDestruction: messung.speicherZeigen = false

    // In GB wie überall im Monitor (Basis 1024), kleine Werte in MB.
    function gb(b) {
        return b / 1073741824;
    }
    function menge(b) {
        return b >= 1073741824 * 0.95 ? gb(b).toLocaleString(Sprache.gebiet, "f", 1) + " GB" : Math.round(b / 1048576) + " MB";
    }
    function eintrag(t) {
        return t.art === "andere" ? DesktopEntries.heuristicLookup(t.id) : t.art === "app" ? DesktopEntries.heuristicLookup("orchard-" + t.id) : null;
    }
    function name(t) {
        return t.art === "andere" ? (eintrag(t)?.name ?? t.id) : Speicher.name(t, Sprache.deutsch);
    }
    function symbol(t) {
        return t.art === "oberflaeche" ? "dock_to_bottom" : t.art === "dienst" ? "settings_suggest" : t.art === "app" ? "web_asset" : "apps";
    }
    function stufeFarbe(s) {
        return s === 2 ? Optik.warnung : s === 1 ? "#e6a117" : Optik.gut;
    }
    function schliessen(t) {
        const n = name(t);
        frage.frage(Sprache.t("„%1“ schließen?", "Close “%1”?").arg(n), t.art === "app" ? Sprache.t("Das Fenster fragt selbst nach, wenn etwas nicht gesichert ist. Frei wird etwa %1.", "The window asks by itself if something is unsaved. About %1 will be freed.").arg(menge(t.ram)) : Sprache.t("Nicht gespeicherte Arbeit kann verloren gehen. Frei wird etwa %1.", "Unsaved work may be lost. About %1 will be freed.").arg(menge(t.ram)), Sprache.t("Schließen", "Close"), true, () => wurzel.messung.schliesse(t));
    }

    // Die Teile des Balkens, in dieser Reihenfolge (Orchard zuerst).
    readonly property var segmente: d === null ? [] : [
        { de: "Oberfläche", en: "Desktop shell", wert: d.oberflaeche, farbe: Optik.akzent },
        { de: "Orchard-Apps", en: "Orchard apps", wert: d.apps, farbe: Qt.alpha(Optik.akzent, 0.62) },
        { de: "Orchard-Dienste", en: "Orchard services", wert: d.dienste, farbe: Qt.alpha(Optik.akzent, 0.36) },
        { de: "Andere Programme", en: "Other programs", wert: d.andere, farbe: zweite },
        { de: "System und Kernel", en: "System and kernel", wert: d.system, farbe: Qt.alpha(Optik.leise, 0.55) },
        { de: "Zwischenspeicher", en: "Cache", wert: d.zwischenspeicher, farbe: Qt.alpha(Optik.leise, 0.22) }
    ]

    component Kopf: Schrift {
        stufe: "abschnitt"
        font.weight: Font.DemiBold
    }
    // Zielkarte: Wert, Ziel, ein Balken mit Strich an der Grenze.
    component Ziel: Karte {
        id: zk
        property string titel
        property string erklaerung
        property real wert: 0 // Byte
        property real grenze: 1 // GB
        readonly property int stand: Speicher.ziel(wurzel.gb(wert), grenze)
        readonly property real skala: Math.max(grenze * 1.5, wurzel.gb(wert) * 1.1)
        height: 150
        radius: Optik.kartenRundung + 4
        Kopf {
            x: 18
            y: 14
            text: zk.titel
        }
        Row {
            x: 18
            y: 38
            spacing: 10
            Schrift {
                text: wurzel.menge(zk.wert)
                stufe: "titel"
                font.features: ({ tnum: 1 })
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: zielText.implicitWidth + 18
                height: 24
                radius: 12
                color: Qt.alpha(wurzel.stufeFarbe(zk.stand), 0.16)
                Schrift {
                    id: zielText
                    anchors.centerIn: parent
                    stufe: "klein"
                    leise: false
                    font.weight: Font.DemiBold
                    color: wurzel.stufeFarbe(zk.stand)
                    text: zk.stand === 2 ? Sprache.t("%1 über dem Ziel", "%1 over target").arg(wurzel.menge(zk.wert - zk.grenze * 1073741824)) : zk.stand === 1 ? Sprache.t("knapp im Ziel", "just within target") : Sprache.t("im Ziel", "within target")
                }
            }
        }
        Item {
            id: bahn
            x: 18
            y: 84
            width: parent.width - 36
            height: 10
            Rectangle {
                anchors.fill: parent
                radius: 5
                color: Optik.beruehrt
            }
            Rectangle {
                width: Math.max(parent.height, parent.width * Math.min(1, wurzel.gb(zk.wert) / zk.skala))
                height: parent.height
                radius: 5
                color: wurzel.stufeFarbe(zk.stand)
                Behavior on width {
                    enabled: Bewegung.an
                    NumberAnimation {
                        duration: Bewegung.effekt * 2
                        easing.type: Easing.OutCubic
                    }
                }
            }
            // Strich an der Zielgrenze
            Rectangle {
                x: parent.width * zk.grenze / zk.skala - 1
                y: -4
                width: 2
                height: parent.height + 8
                radius: 1
                color: Optik.text
                opacity: 0.7
            }
        }
        Schrift {
            x: 18
            anchors.top: bahn.bottom
            anchors.topMargin: 10
            width: parent.width - 36
            stufe: "klein"
            wrapMode: Text.Wrap
            maximumLineCount: 2
            text: Sprache.t("Ziel höchstens %1 GB  ·  ", "Target at most %1 GB  ·  ").arg(zk.grenze.toLocaleString(Sprache.gebiet, "f", 1)) + zk.erklaerung
        }
    }
    // Eine Zeile mit Symbol, Name, Wert und feinem Anteil-Balken (ein Rechteck, keine Effekte).
    component Zeile: Item {
        id: zeile
        property var teil
        property real groesste: 1
        property color farbe: Optik.akzent
        property bool knopf: false
        width: parent?.width ?? 0
        height: 40
        Rectangle {
            anchors.fill: parent
            radius: Optik.kartenRundung
            color: zeilenMaus.hovered ? Optik.beruehrt : "transparent"
        }
        HoverHandler {
            id: zeilenMaus
        }
        IconImage {
            id: bild
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            implicitSize: 22
            visible: wurzel.eintrag(zeile.teil) !== null
            source: visible ? Programme.symbol(wurzel.eintrag(zeile.teil), "application-x-executable") : ""
        }
        Symbol {
            anchors.centerIn: bild
            visible: !bild.visible
            name: wurzel.symbol(zeile.teil)
            groesse: 20
            color: zeile.farbe
        }
        Schrift {
            x: 40
            y: 4
            width: parent.width - x - wert.width - (zeile.knopf ? schliessKnopf.width + 12 : 0) - 16
            text: wurzel.name(zeile.teil) + (zeile.teil.selbst ? Sprache.t(" (dieses Fenster)", " (this window)") : "")
            font.weight: Font.Medium
        }
        Rectangle {
            x: 40
            y: 27
            width: (parent.width - x - (zeile.knopf ? schliessKnopf.width + 12 : 0) - 10) * Math.min(1, zeile.teil.ram / Math.max(1, zeile.groesste))
            height: 4
            radius: 2
            color: zeile.farbe
            opacity: 0.8
        }
        Schrift {
            id: wert
            anchors.right: parent.right
            anchors.rightMargin: zeile.knopf ? schliessKnopf.width + 18 : 8
            y: 4
            text: wurzel.menge(zeile.teil.ram)
            font.features: ({ tnum: 1 })
            font.weight: Font.DemiBold
        }
        Knopf {
            id: schliessKnopf
            visible: zeile.knopf
            anchors.right: parent.right
            anchors.rightMargin: 4
            anchors.verticalCenter: parent.verticalCenter
            height: 30
            width: wurzel.schmal ? 34 : 108
            flach: !zeilenMaus.hovered
            symbol: "close"
            symbolGroesse: 16
            text: wurzel.schmal ? "" : Sprache.t("Schließen", "Close")
            Accessible.name: Sprache.t("Schließen: ", "Close: ") + wurzel.name(zeile.teil)
            onGedrueckt: wurzel.schliessen(zeile.teil)
        }
    }

    // Leerzustand nur bauen, wenn er gebraucht wird (spart Speicher)
    Loader {
        anchors.centerIn: parent
        active: wurzel.d === null
        sourceComponent: G.Leer {
            width: Math.min(380, wurzel.width - 48)
            symbol: "memory"
            titel: Sprache.t("Misst den Speicher …", "Measuring memory …")
            text: Sprache.t("Einen Moment – gezählt wird jeder Prozess, auch die Teile von Orchard.", "One moment – every process is counted, including the parts of Orchard.")
        }
    }

    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        anchors.topMargin: 0
        visible: wurzel.d !== null
        contentHeight: spalte.height + 24
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: spalte
            width: parent.width
            spacing: wurzel.luecke

            // ── Überblick: ein Balken für alles ──
            Karte {
                width: parent.width
                height: 64 + 30 + 16 + legende.height + 22
                radius: Optik.kartenRundung + 4
                Kopf {
                    x: 18
                    y: 14
                    text: Sprache.t("Arbeitsspeicher", "Memory")
                }
                Schrift {
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    y: 14
                    stufe: "klein"
                    text: wurzel.d ? Sprache.t("Orchard selbst: %1  ·  %2 % des belegten Speichers", "Orchard itself: %1  ·  %2 % of used memory").arg(wurzel.menge(wurzel.d.orchard)).arg(Math.round(wurzel.d.orchard / Math.max(1, wurzel.d.belegt) * 100)) : ""
                }
                Row {
                    x: 18
                    y: 36
                    spacing: 10
                    Schrift {
                        id: belegtZahl
                        text: wurzel.d ? wurzel.menge(wurzel.d.belegt) : ""
                        stufe: "grosstitel"
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        anchors.baseline: belegtZahl.baseline
                        stufe: "klein"
                        text: wurzel.d ? Sprache.t("belegt von %1  ·  %2 verfügbar", "used of %1  ·  %2 available").arg(wurzel.menge(wurzel.d.gesamt)).arg(wurzel.menge(wurzel.d.verfuegbar)) + (wurzel.d.swap > 50e6 ? Sprache.t("  ·  %1 ausgelagert", "  ·  %1 swapped").arg(wurzel.menge(wurzel.d.swap)) : "") : ""
                    }
                }
                // Gestapelter Balken: jedes Teil ein Rechteck, Rest = frei
                Item {
                    id: balken
                    x: 18
                    y: 88
                    width: parent.width - 36
                    height: 22
                    Rectangle {
                        anchors.fill: parent
                        radius: height / 2
                        color: Optik.beruehrt
                    }
                    Item {
                        anchors.fill: parent
                        clip: true
                        // runde Enden ohne Maske: der Balken ist eine Pille, die Teile darin eckig mit 2 px Fuge
                        Row {
                            id: teile
                            height: parent.height
                            spacing: 2
                            Repeater {
                                model: wurzel.segmente
                                Rectangle {
                                    required property var modelData
                                    required property int index
                                    readonly property real anteil: wurzel.d ? modelData.wert / Math.max(1, wurzel.d.gesamt) : 0
                                    visible: anteil > 0.002
                                    width: Math.max(2, balken.width * anteil - 2)
                                    height: teile.height
                                    radius: index === 0 ? height / 2 : 3
                                    color: modelData.farbe
                                    Behavior on width {
                                        enabled: Bewegung.an
                                        NumberAnimation {
                                            duration: Bewegung.effekt * 2
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Flow {
                    id: legende
                    x: 18
                    anchors.top: balken.bottom
                    anchors.topMargin: 14
                    width: parent.width - 36
                    spacing: 18
                    Repeater {
                        model: wurzel.segmente
                        Row {
                            required property var modelData
                            spacing: 7
                            height: 20
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 10
                                height: 10
                                radius: 5
                                color: modelData.farbe
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                stufe: "klein"
                                text: Sprache.t(modelData.de, modelData.en)
                            }
                            Schrift {
                                anchors.verticalCenter: parent.verticalCenter
                                stufe: "klein"
                                leise: false
                                font.weight: Font.DemiBold
                                font.features: ({ tnum: 1 })
                                text: wurzel.menge(modelData.wert)
                            }
                        }
                    }
                }
            }

            // ── Ziele ──
            Grid {
                width: parent.width
                columns: wurzel.schmal ? 1 : 2
                spacing: wurzel.luecke
                readonly property real breite: wurzel.schmal ? width : (width - spacing) / 2
                Ziel {
                    width: parent.breite
                    titel: Sprache.t("Orchard mit System", "Orchard with system")
                    erklaerung: Sprache.t("alles außer fremden Programmen", "everything except other programs")
                    wert: wurzel.d ? wurzel.d.mitSystem : 0
                    grenze: wurzel.zielSystem
                }
                Ziel {
                    width: parent.breite
                    titel: Sprache.t("Leerlauf (geschätzt)", "Idle (estimated)")
                    erklaerung: Sprache.t("so viel bliebe, wenn alle Fenster zu sind", "what would remain with all windows closed")
                    wert: wurzel.d ? wurzel.d.leerlauf : 0
                    grenze: wurzel.zielLeerlauf
                }
            }

            // ── Orchard im Einzelnen und was sich zu schließen lohnt ──
            Grid {
                id: listen
                width: parent.width
                columns: wurzel.schmal ? 1 : 2
                spacing: wurzel.luecke
                readonly property real breite: wurzel.schmal ? width : (width - spacing) / 2
                readonly property var orchardTeile: wurzel.d ? wurzel.d.teile.filter(t => t.art !== "andere").slice(0, 10) : []
                Karte {
                    width: listen.breite
                    height: 52 + Math.max(1, listen.orchardTeile.length) * 40 + 46
                    radius: Optik.kartenRundung + 4
                    Kopf {
                        x: 18
                        y: 14
                        text: Sprache.t("Orchard im Einzelnen", "Orchard in detail")
                    }
                    Column {
                        x: 10
                        y: 44
                        width: parent.width - 20
                        Repeater {
                            model: listen.orchardTeile
                            Zeile {
                                required property var modelData
                                teil: modelData
                                groesste: listen.orchardTeile.length > 0 ? listen.orchardTeile[0].ram : 1
                                farbe: modelData.art === "oberflaeche" ? Optik.akzent : modelData.art === "app" ? Qt.alpha(Optik.akzent, 0.75) : Qt.alpha(Optik.akzent, 0.5)
                            }
                        }
                    }
                    Schrift {
                        x: 18
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        width: parent.width - 36
                        stufe: "klein"
                        text: wurzel.d ? Sprache.t("Der Monitor selbst braucht %1 – geschlossen ist er weg.", "The monitor itself uses %1 – gone once closed.").arg(wurzel.menge(wurzel.d.selbst)) : ""
                    }
                }
                Karte {
                    width: listen.breite
                    height: Math.max(52 + Math.max(1, wurzel.vorschlag.liste.length) * 40 + 46, wurzel.schmal ? 0 : 52 + Math.max(1, listen.orchardTeile.length) * 40 + 46)
                    radius: Optik.kartenRundung + 4
                    Kopf {
                        x: 18
                        y: 14
                        text: Sprache.t("Was kann ich schließen?", "What can I close?")
                    }
                    Column {
                        x: 10
                        y: 44
                        width: parent.width - 20
                        Repeater {
                            model: wurzel.vorschlag.liste
                            Zeile {
                                required property var modelData
                                teil: modelData
                                knopf: true
                                groesste: wurzel.vorschlag.liste.length > 0 ? wurzel.vorschlag.liste[0].ram : 1
                                farbe: modelData.art === "app" ? Qt.alpha(Optik.akzent, 0.75) : wurzel.zweite
                            }
                        }
                        Schrift {
                            visible: wurzel.vorschlag.liste.length === 0
                            x: 8
                            width: parent.width - 16
                            height: 40
                            leise: true
                            wrapMode: Text.Wrap
                            text: Sprache.t("Nichts Großes offen – gut so.", "Nothing big is open – well done.")
                        }
                    }
                    Schrift {
                        x: 18
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 14
                        width: parent.width - 36
                        stufe: "klein"
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        text: wurzel.vorschlag.liste.length > 0 ? Sprache.t("Zusammen bis zu %1. Zwischenspeicher gibt das System bei Bedarf selbst frei.", "Up to %1 together. The system frees cache by itself when needed.").arg(wurzel.menge(wurzel.vorschlag.summe)) : Sprache.t("Zwischenspeicher gibt das System bei Bedarf selbst frei.", "The system frees cache by itself when needed.")
                    }
                }
            }

            // Tipp, wenn Orchard mit System über dem Ziel liegt
            Karte {
                visible: wurzel.d !== null && Speicher.ziel(wurzel.gb(wurzel.d.mitSystem), wurzel.zielSystem) === 2
                width: parent.width
                height: visible ? tipp.height + 28 : 0
                radius: Optik.kartenRundung + 4
                Row {
                    id: tipp
                    x: 18
                    y: 14
                    width: parent.width - 36
                    spacing: 12
                    Symbol {
                        name: "lightbulb"
                        groesse: 22
                        color: "#e6a117"
                    }
                    Schrift {
                        width: parent.width - 34
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: Sprache.t("Über dem Ziel: Schließe Orchard-Apps, die du gerade nicht brauchst. In Einstellungen → System → Leistung geben geschlossene Flächen ihren Speicher mit einer kürzeren Zeit schneller frei.", "Over target: close Orchard apps you do not need right now. In Settings → System → Performance, closed panels release their memory sooner with a shorter time.")
                    }
                }
            }
        }
    }
    Rueckfrage {
        id: frage
    }
}
