//@ pragma UseQApplication
//@ pragma AppId orchard-musik
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.musik

// Musik: eigene Server, Ordner auf diesem Computer, Radio. Argument: eine Seite (start, alben, …, offline) oder „laeuft".
// Das Fenster schließen beendet nur die Ansicht; die Musik spielt im Dienst orchard-musik weiter.
ShellRoot {
    AppFenster {
        id: fenster

        function gehe(arg) {
            if (arg === "laeuft")
                Ansicht.laeuftOffen = true;
            else if (seiten.some(s => s.id === arg))
                Ansicht.waehle(arg);
        }
        titel: Sprache.t("Musik", "Music")
        seiten: [
            { id: "start", symbol: "home", de: "Start", en: "Home" },
            { id: "alben", symbol: "album", de: "Alben", en: "Albums" },
            { id: "kuenstler", symbol: "artist", de: "Künstler", en: "Artists" },
            { id: "titel", symbol: "music_note", de: "Titel", en: "Songs" },
            { id: "listen", symbol: "queue_music", de: "Listen", en: "Playlists" },
            { id: "radio", symbol: "radio", de: "Radio", en: "Radio" },
            { id: "offline", symbol: "download_for_offline", de: "Offline", en: "Offline", zusatz: (Bibliothek.laden.wartet ?? 0) > 0 ? "↓ " + Bibliothek.laden.wartet : "" },
            { id: "einrichten", symbol: "tune", de: "Quellen", en: "Sources", zusatz: Bibliothek.quellen.some(q => !q.online) ? "!" : "" }
        ]
        // Über einer Seite (Album, Suche, Läuft gerade) ist kein Eintrag gewählt –
        // so führt auch ein Klick auf die eigene Seite zurück zu ihr.
        readonly property bool unterwegs: Ansicht.laeuftOffen || Ansicht.weg.length > 0 || Ansicht.suche !== ""
        onUnterwegsChanged: seite = unterwegs ? "" : Ansicht.seite
        onSeiteChanged: if (seite !== "" && (seite !== Ansicht.seite || unterwegs))
            Ansicht.waehle(seite)
        Connections {
            target: Ansicht
            function onSeiteChanged() {
                if (!fenster.unterwegs)
                    fenster.seite = Ansicht.seite;
            }
        }
        onGerufen: arg => gehe(arg)
        Component.onCompleted: gehe(argument)

        Musik {
            id: musik
            anchors.fill: parent
            focus: true
        }
        // Tastatur überall; Medientasten gehen über MPRIS an mpv.
        Shortcut {
            sequence: "Ctrl+F"
            onActivated: musik.suchfeld.feld.forceActiveFocus()
        }
        Shortcut {
            sequences: ["Ctrl+Space", "Media Play"]
            onActivated: Bibliothek.taste("umschalten")
        }
        Shortcut {
            sequence: "Ctrl+Right"
            onActivated: Bibliothek.taste("weiter")
        }
        Shortcut {
            sequence: "Ctrl+Left"
            onActivated: Bibliothek.taste("zurueck")
        }
        Shortcut {
            sequence: "Ctrl+Up"
            onActivated: Bibliothek.tue("lautstaerke", { w: Math.min(130, (Bibliothek.stand.lautstaerke ?? 80) + 5) })
        }
        Shortcut {
            sequence: "Ctrl+Down"
            onActivated: Bibliothek.tue("lautstaerke", { w: Math.max(0, (Bibliothek.stand.lautstaerke ?? 80) - 5) })
        }
        Shortcut {
            sequence: "Ctrl+L"
            onActivated: Ansicht.laeuftOffen = !Ansicht.laeuftOffen
        }
        Shortcut {
            sequences: ["Alt+Left", "Backspace", "Escape"]
            enabled: !(fenster.activeFocusItem instanceof TextInput)
            onActivated: Ansicht.zurueck()
        }
        Shortcut {
            sequence: "Space"
            enabled: !(fenster.activeFocusItem instanceof TextInput)
            onActivated: Bibliothek.taste("umschalten")
        }
    }
}
