//@ pragma UseQApplication
//@ pragma AppId orchard-uhr
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.uhr

// Uhr: Weltzeit, Wecker, Stoppuhr, Timer, Fokus. Argument: „weltzeit“, „wecker“, „stoppuhr“, „timer“ oder „fokus“.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Uhr", "Clock")
        implicitWidth: 820
        implicitHeight: 640
        minimumSize: Qt.size(520, 520)
        einstellungsSeite: "uhr"
        // Einmal beim Start festlegen: eine Bindung an uhr.seite liefe mit dem Speichern im Kreis.
        property string reiter: ""
        readonly property var reiterListe: ["weltzeit", "wecker", "stoppuhr", "timer", "fokus"]
        // Fenster zu sehen (nicht minimiert/geschlossen)? Sonst ruhen alle Sekundentakte der Seiten.
        readonly property bool sichtbar: fenster.backingWindowVisible
        Component.onCompleted: reiter = reiterListe.indexOf(argument) >= 0 ? argument : Einstellungen.wert("uhr.seite", "weltzeit")
        onReiterChanged: if (reiter !== "")
            Einstellungen.setze("uhr.seite", reiter)
        seitenTitel: ""
        links: [
            Segmente {
                anchors.verticalCenter: parent.verticalCenter
                knapp: fenster.width < 760
                wert: fenster.reiter
                werte: [["weltzeit", "Weltzeit", "World Clock", "public"], ["wecker", "Wecker", "Alarms", "alarm"], ["stoppuhr", "Stoppuhr", "Stopwatch", "timer"], ["timer", "Timer", "Timers", "hourglass_top"], ["fokus", "Fokus", "Focus", "self_improvement"]]
                onGewaehlt: id => fenster.reiter = id
            }
        ]
        aktionen: [
            Knopf {
                visible: fenster.reiter === "weltzeit" || fenster.reiter === "wecker"
                symbol: "add"
                Accessible.name: fenster.reiter === "wecker" ? Sprache.t("Wecker stellen", "Set alarm") : Sprache.t("Stadt hinzufügen", "Add city")
                onGedrueckt: fenster.reiter === "wecker" ? wecker.neu() : weltzeit.hinzufuegen()
            }
        ]
        menues: [
            { id: "ablage", punkte: [
                    { id: "neuWecker", de: "Neuer Wecker", en: "New Alarm", taste: "Strg+N" },
                    { id: "neuStadt", de: "Stadt hinzufügen", en: "Add City" }] },
            { id: "darstellung", punkte: [
                    { id: "s.weltzeit", de: "Weltzeit", en: "World Clock", taste: "Strg+1", haken: fenster.reiter === "weltzeit" },
                    { id: "s.wecker", de: "Wecker", en: "Alarms", taste: "Strg+2", haken: fenster.reiter === "wecker" },
                    { id: "s.stoppuhr", de: "Stoppuhr", en: "Stopwatch", taste: "Strg+3", haken: fenster.reiter === "stoppuhr" },
                    { id: "s.timer", de: "Timer", en: "Timers", taste: "Strg+4", haken: fenster.reiter === "timer" },
                    { id: "s.fokus", de: "Fokus", en: "Focus", taste: "Strg+5", haken: fenster.reiter === "fokus" }] }
        ]
        onMenuePunkt: id => {
            if (id.startsWith("s."))
                fenster.reiter = id.slice(2);
            else if (id === "neuWecker") {
                fenster.reiter = "wecker";
                wecker.neu();
            } else if (id === "neuStadt") {
                fenster.reiter = "weltzeit";
                weltzeit.hinzufuegen();
            }
        }
        onGerufen: arg => {
            if (fenster.reiterListe.indexOf(arg) >= 0)
                fenster.reiter = arg;
        }
        Item {
            anchors.fill: parent
            Weltzeit {
                id: weltzeit
                anchors.fill: parent
                visible: fenster.reiter === "weltzeit"
                sichtbar: fenster.sichtbar
            }
            WeckerSeite {
                id: wecker
                anchors.fill: parent
                visible: fenster.reiter === "wecker"
            }
            Stoppuhr {
                anchors.fill: parent
                visible: fenster.reiter === "stoppuhr"
                sichtbar: fenster.sichtbar
            }
            TimerSeite {
                anchors.fill: parent
                visible: fenster.reiter === "timer"
                sichtbar: fenster.sichtbar
            }
            Fokus {
                anchors.fill: parent
                visible: fenster.reiter === "fokus"
                sichtbar: fenster.sichtbar
            }
        }
        Shortcut {
            sequence: "Ctrl+N"
            onActivated: {
                fenster.reiter = "wecker";
                wecker.neu();
            }
        }
        Repeater {
            model: fenster.reiterListe
            Item {
                required property string modelData
                required property int index
                Shortcut {
                    sequence: "Ctrl+" + (index + 1)
                    onActivated: fenster.reiter = modelData
                }
            }
        }
    }
}
