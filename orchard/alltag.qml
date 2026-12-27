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
            { id: "heute", symbol: "today", de: "Heute", en: "Today" }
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
            model: [["heute", heute]]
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
