import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs.dienste
import qs.bausteine
import qs.module.leiste

// Arbeitsflächen als Striche, Punkte, Zahlen oder mit den Symbolen ihrer Programme. Mausrad wechselt.
Baustein {
    id: wurzel

    readonly property string stil: Teile.wert("arbeitsflaechenStil")
    readonly property bool breit: stil === "zahlen" || stil === "symbole"
    readonly property int aktiveNr: Hypr.arbeitsflaeche(leiste.modelData.name) || 1
    readonly property int anzahl: {
        const hoechste = Hypr.flaechenMitFenstern.reduce((m, id) => Math.max(m, id), Hyprland.workspaces.values.reduce((m, w) => Math.max(m, w.id), 0));
        return Math.max(1, Math.min(10, Math.max(hoechste, Teile.wert("arbeitsflaechen"))));
    }
    readonly property real feld: hoehe - 6
    function gehe(n) {
        if (n >= 1 && n !== aktiveNr)
            Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ workspace = " + n + " })" : "workspace " + n);
    }
    function klasse(f) {
        return f.wayland?.appId || f.lastIpcObject?.class || "";
    }
    onStilChanged: if (stil === "symbole")
        Hyprland.refreshToplevels()

    wunsch: reihe.width + (breit ? 6 + 2 * luft : 2 * polster - 4)
    mindest: wunsch
    onGedreht: n => gehe(aktiveNr - n)

    // Leuchtet hinter der aktiven Fläche und gleitet zur nächsten.
    Rectangle {
        id: leuchte
        readonly property Item auf: felder.count > 0 ? felder.itemAt(Math.min(wurzel.aktiveNr, felder.count) - 1) : null
        visible: wurzel.breit && auf !== null
        x: reihe.x + (auf?.x ?? 0)
        anchors.verticalCenter: parent.verticalCenter
        width: auf?.width ?? 0
        height: wurzel.feld
        radius: Math.min(height / 2, Optik.rundung * 0.6)
        color: wurzel.leiste.akzent
        Behavior on x {
            enabled: Bewegung.an
            NumberAnimation {
                duration: Bewegung.oeffnen * 0.75
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: wurzel.breit ? 2 : 0
        Repeater {
            id: felder
            model: wurzel.anzahl
            Item {
                id: f
                required property int index
                readonly property int nr: index + 1
                readonly property bool aktiv: wurzel.aktiveNr === nr
                // Hat die Fläche Fenster? (Quickshells Arbeitsflächen-Liste ist unter Hyprland 0.57 leer, siehe Hypr.)
                readonly property bool flaeche: Hypr.flaechenMitFenstern.indexOf(nr) >= 0
                // Jedes Programm einmal, höchstens drei.
                readonly property var programme: wurzel.stil !== "symbole" || !flaeche ? [] : [...new Set(Hypr.fensterAuf(nr).map(t => wurzel.klasse(t)).filter(k => k !== ""))].slice(0, 3)
                width: wurzel.breit ? Math.max(wurzel.feld, symbole.width + 12) : marke.width + (wurzel.stil === "striche" ? 6 : 7)
                height: wurzel.hoehe
                anchors.verticalCenter: parent?.verticalCenter
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t("Arbeitsfläche ", "Workspace ") + nr

                Rectangle {
                    id: marke
                    visible: !wurzel.breit
                    anchors.centerIn: parent
                    readonly property bool striche: wurzel.stil === "striche"
                    height: striche ? 5 : Math.round(wurzel.hoehe * 0.36)
                    width: f.aktiv ? (striche ? 24 : Math.round(height * 2.3)) : striche ? 11 : height
                    radius: height / 2
                    color: f.aktiv ? wurzel.leiste.akzent : wurzel.leiste.text
                    opacity: f.aktiv ? 1 : maus.containsMouse ? 0.75 : f.flaeche ? 0.5 : 0.2
                    Behavior on width {
                        NumberAnimation {
                            duration: Bewegung.oeffnen
                            easing.type: Easing.BezierSpline
                            easing.bezierCurve: Bewegung.federnd
                        }
                    }
                    Behavior on opacity {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Rectangle {
                    visible: wurzel.breit && !f.aktiv
                    anchors.centerIn: parent
                    width: parent.width
                    height: wurzel.feld
                    radius: Math.min(height / 2, Optik.rundung * 0.6)
                    color: maus.containsMouse ? wurzel.leiste.beruehrt : "transparent"
                }
                Schrift {
                    visible: wurzel.breit && f.programme.length === 0
                    anchors.centerIn: parent
                    text: f.nr
                    groesse: Optik.klein + 1
                    font.weight: f.aktiv ? Font.Bold : Font.DemiBold
                    color: f.aktiv ? wurzel.leiste.aufAkzent : wurzel.leiste.text
                    opacity: f.aktiv || f.flaeche ? 1 : 0.45
                }
                Row {
                    id: symbole
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: f.programme
                        Image {
                            required property string modelData
                            width: Math.round(wurzel.feld * 0.76)
                            height: width
                            sourceSize: Qt.size(width * 2, width * 2)
                            source: Programme.symbol(Programme.eintrag(modelData), modelData)
                            asynchronous: true
                            mipmap: true
                        }
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    anchors.topMargin: wurzel.leiste.unten ? 0 : -wurzel.leiste.abstand - wurzel.leiste.rand
                    anchors.bottomMargin: wurzel.leiste.unten ? -wurzel.leiste.abstand - wurzel.leiste.rand : 0
                    hoverEnabled: true
                    onClicked: wurzel.gehe(f.nr)
                }
            }
        }
    }
}
