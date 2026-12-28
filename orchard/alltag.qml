//@ pragma UseQApplication
//@ pragma AppId orchard-alltag
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.alltag

// Alltag: der Tag auf einen Blick. Argument: Name eines Bereichs (heute, …).
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Alltag", "Everyday")
        implicitWidth: 1120
        implicitHeight: 740
        minimumSize: Qt.size(720, 480)
        einstellungsSeite: "alltag"
        readonly property var bereiche: [
            { id: "heute", symbol: "today", de: "Heute", en: "Today" },
            { id: "aufgaben", symbol: "task_alt", de: "Aufgaben", en: "Tasks" },
            { id: "projekte", symbol: "folder_special", de: "Projekte", en: "Projects" },
            { id: "plan", symbol: "view_timeline", de: "Tagesplan", en: "Day plan" },
            { id: "gesundheit", symbol: "monitor_heart", de: "Gesundheit", en: "Health" },
            { id: "training", symbol: "directions_run", de: "Sport", en: "Sport" },
            { id: "quellen", symbol: "download", de: "Quellen", en: "Sources" }
        ]
        seiten: bereiche
        Component.onCompleted: {
            const s = bereiche.some(b => b.id === argument) ? argument : Einstellungen.wert("alltag.start", "heute");
            seite = bereiche.some(b => b.id === s) ? s : "heute";
        }
        onGerufen: arg => {
            if (bereiche.some(b => b.id === arg))
                seite = arg;
        }
        Connections {
            target: Alltag
            function onOeffne(s) {
                if (fenster.bereiche.some(b => b.id === s))
                    fenster.seite = s;
            }
        }

        // Seiten entstehen beim ersten Besuch und behalten danach ihren Stand.
        Repeater {
            model: [["heute", heute], ["aufgaben", aufgaben], ["projekte", projekte], ["plan", plan], ["gesundheit", gesundheit], ["training", training], ["quellen", quellen]]
            Loader {
                required property var modelData
                readonly property bool dran: fenster.seite === modelData[0]
                anchors.fill: parent
                visible: dran
                active: false
                sourceComponent: modelData[1]
                onDranChanged: if (dran)
                    active = true
                Component.onCompleted: if (dran)
                    active = true
            }
        }
        Component {
            id: heute
            HeuteSeite {}
        }
        Component {
            id: aufgaben
            AufgabenSeite {}
        }
        Component {
            id: projekte
            ProjekteSeite {}
        }
        Component {
            id: plan
            PlanSeite {}
        }
        Component {
            id: gesundheit
            GesundheitSeite {}
        }
        Component {
            id: training
            TrainingSeite {}
        }
        Component {
            id: quellen
            QuellenSeite {}
        }
        menues: [{ id: "ablage", punkte: [
                    { id: "neu.aufgabe", de: "Neue Aufgabe", en: "New Task", taste: "Strg+N" },
                    { id: "neu.projekt", de: "Neues Projekt", en: "New Project" },
                    { id: "neu.block", de: "Zeitblock planen", en: "Plan Time Block" },
                    { id: "neu.plan", de: "Neuer Trainingsplan", en: "New Training Plan" },
                    { id: "import", de: "Gesundheitsdaten einlesen …", en: "Import Health Data …" }] }]
        onMenuePunkt: id => {
            if (id === "neu.aufgabe")
                seite = "aufgaben";
            else if (id === "neu.projekt")
                seite = "projekte";
            else if (id === "neu.block")
                seite = "plan";
            else if (id === "neu.plan")
                seite = "training";
            else if (id === "import")
                seite = "quellen";
        }
        Shortcut {
            sequences: ["Ctrl+N"]
            onActivated: fenster.seite = "aufgaben"
        }
        Repeater {
            model: fenster.bereiche
            Item {
                required property var modelData
                required property int index
                Shortcut {
                    sequence: "Ctrl+" + (index + 1)
                    onActivated: fenster.seite = modelData.id
                }
            }
        }

        // Meldung unten (Fehler oder kurze Bestätigung)
        Rectangle {
            visible: Alltag.meldung !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 18
            z: 50
            width: Math.min(parent.width - 48, meldungText.implicitWidth + 36)
            height: 40
            radius: 20
            color: Alltag.meldungGut ? Rahmen.karte : Qt.tint(Rahmen.karte, Qt.alpha(Optik.warnung, 0.22))
            border.width: 1
            border.color: Optik.kartenLinie
            Schrift {
                id: meldungText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, parent.width - 36)
                text: Alltag.meldung
            }
        }
    }
}
