import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Fokus: Arbeitsblöcke mit kurzen Pausen, nach einigen Runden eine lange. Der Ablauf steckt im Dienst
// (dienste/Wecker): er läuft weiter und meldet sich, auch wenn die Uhr zu ist. Die Seite zeigt nur an.
Item {
    id: wurzel

    // Fenster zu sehen? Sonst ruht der Sekundentakt.
    property bool sichtbar: true
    readonly property var t: Wecker.fokusTimer
    readonly property var f: Wecker.fokus
    readonly property bool heute: (f.tag ?? "") === Wecker._heute()
    readonly property int geschafft: heute ? (f.anzahl ?? 0) : 0
    readonly property int minuten: heute ? (f.minuten ?? 0) : 0
    readonly property string phase: t ? (t.phase ?? "fokus") : (f.phase ?? "fokus")
    readonly property int runde: f.runde ?? 1
    readonly property int runden: Math.max(1, Einstellungen.wert("uhr.fokusRunden", 4))
    readonly property int ziel: Math.max(1, Einstellungen.wert("uhr.fokusZiel", 8))
    readonly property bool laeuft: t !== null && t.ende > 0
    readonly property color farbe: phase === "fokus" ? Optik.akzent : Optik.gut
    // Restzeit in ganzen Sekunden: so ändert sich die Anzeige (und der Ring) höchstens einmal je Sekunde.
    property real jetzt: Date.now()
    readonly property int rest: t ? (t.ende > 0 ? Math.max(0, Math.ceil((t.ende - jetzt) / 1000)) : (t.rest ?? t.dauer)) : Wecker.fokusSekunden(phase)
    readonly property int dauer: t ? t.dauer : Wecker.fokusSekunden(phase)
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.visible && wurzel.sichtbar && wurzel.laeuft
        triggeredOnStart: true
        onTriggered: wurzel.jetzt = Date.now()
    }
    function startPause() {
        if (laeuft)
            Wecker.timerPause(t.id);
        else
            Wecker.fokusStart();
    }
    focus: visible
    Keys.onSpacePressed: startPause()

    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -10
        spacing: 22
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real d: Math.max(200, Math.min(300, wurzel.height - 250, wurzel.width - 80))
            width: d
            height: d
            Ring {
                anchors.fill: parent
                staerke: 10
                farbe: wurzel.farbe
                anteil: wurzel.dauer > 0 ? wurzel.rest / wurzel.dauer : 0
                opacity: wurzel.t !== null && !wurzel.laeuft ? 0.55 : 1
            }
            Column {
                anchors.centerIn: parent
                spacing: 4
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    stufe: "abschnitt"
                    leise: false
                    color: wurzel.farbe
                    text: Wecker.fokusName(wurzel.phase).toUpperCase()
                    font.letterSpacing: 1.2
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Z.dauer(wurzel.rest * 1000, false)
                    groesse: Math.round(parent.parent.d / 4.6)
                    font.weight: Font.Light
                    font.features: { "tnum": 1 }
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    stufe: "klein"
                    text: wurzel.t !== null && !wurzel.laeuft ? Sprache.t("Angehalten", "Paused") : Sprache.t("Block " + Math.min(wurzel.runde, wurzel.runden) + " von " + wurzel.runden, "Block " + Math.min(wurzel.runde, wurzel.runden) + " of " + wurzel.runden)
                }
            }
        }
        // Runden bis zur langen Pause
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Repeater {
                model: wurzel.runden
                Rectangle {
                    required property int index
                    readonly property bool fertig: index + 1 < wurzel.runde || (index + 1 === wurzel.runde && wurzel.phase !== "fokus")
                    readonly property bool jetzt: index + 1 === wurzel.runde && wurzel.phase === "fokus"
                    width: jetzt ? 22 : 8
                    height: 8
                    radius: 4
                    color: fertig || jetzt ? Optik.akzent : Optik.linie
                    opacity: jetzt && !wurzel.laeuft ? 0.6 : 1
                    Behavior on width {
                        NumberAnimation {
                            duration: Bewegung.effekt
                            easing.type: Easing.OutCubic
                        }
                    }
                }
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Knopf {
                anchors.verticalCenter: parent.verticalCenter
                symbol: "stop"
                enabled: wurzel.t !== null || wurzel.runde > 1
                Accessible.name: Sprache.t("Fokus beenden", "End focus")
                onGedrueckt: Wecker.fokusStopp()
            }
            Knopf {
                anchors.verticalCenter: parent.verticalCenter
                aktiv: true
                height: 44
                symbol: wurzel.laeuft ? "pause" : "play_arrow"
                text: wurzel.laeuft ? Sprache.t("Anhalten", "Pause") : wurzel.t !== null ? Sprache.t("Weiter", "Resume") : wurzel.phase === "fokus" ? Sprache.t("Fokus starten", "Start focus") : Sprache.t("Pause starten", "Start break")
                onGedrueckt: wurzel.startPause()
            }
            Knopf {
                anchors.verticalCenter: parent.verticalCenter
                symbol: "skip_next"
                Accessible.name: wurzel.phase === "fokus" ? Sprache.t("Zur Pause springen", "Skip to break") : Sprache.t("Pause überspringen", "Skip break")
                onGedrueckt: Wecker.fokusUeberspringen()
            }
        }
        // Tagesstand
        Column {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                Repeater {
                    model: Math.max(wurzel.ziel, wurzel.geschafft)
                    Rectangle {
                        required property int index
                        width: 14
                        height: 14
                        radius: 4
                        color: index < wurzel.geschafft ? Optik.gut : "transparent"
                        border.width: index < wurzel.geschafft ? 0 : 1.5
                        border.color: Optik.linie
                    }
                }
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                stufe: "klein"
                text: Sprache.t("Heute " + wurzel.geschafft + " von " + wurzel.ziel + " Blöcken", "Today " + wurzel.geschafft + " of " + wurzel.ziel + " blocks") + (wurzel.minuten > 0 ? "  ·  " + (wurzel.minuten >= 60 ? Math.floor(wurzel.minuten / 60) + Sprache.t(" Std. ", " h ") : "") + (wurzel.minuten % 60 > 0 ? wurzel.minuten % 60 + Sprache.t(" Min.", " min") : "") + Sprache.t(" konzentriert", " focused") : "")
            }
        }
    }
}
