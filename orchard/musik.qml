//@ pragma UseQApplication
//@ pragma AppId orchard-musik
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.musik

// Musik: eigene Server, Ordner auf diesem Computer, Radio. Argument: eine Seite (start, entdecken, neu, alben, …,
// offline, einrichten – auch „quellen“), „laeuft“, „zufall“ oder „suche:<Text>“. Im Vollbildspieler weicht die Seitenleiste.
// Das Fenster schließen beendet nur die Ansicht; die Musik spielt im Dienst orchard-musik weiter.
ShellRoot {
    AppFenster {
        id: fenster
        einstellungsSeite: "musik" // „Einstellungen …“ im Programmmenü

        // Argumente: Seiten-Kennung oder ihr sichtbarer Name („quellen“ für „Quellen“), „laeuft“,
        // „zufall“ (alles gemischt abspielen) oder „suche:<Text>“.
        property bool zufallOffen: false
        Connections {
            target: Bibliothek
            function onBereitChanged() {
                if (Bibliothek.bereit && fenster.zufallOffen) {
                    fenster.zufallOffen = false;
                    Bibliothek.spiele({ art: "alle", zufall: true });
                }
            }
        }
        readonly property var namen: ({ quellen: "einrichten", sources: "einrichten", playlists: "listen", songs: "titel", albums: "alben", artists: "kuenstler" })
        function gehe(arg) {
            arg = String(arg ?? "").trim();
            const klein = arg.toLowerCase();
            const id = namen[klein] ?? klein;
            if (klein === "laeuft")
                Ansicht.laeuftOffen = true;
            else if (klein === "zufall") {
                if (Bibliothek.bereit)
                    Bibliothek.spiele({ art: "alle", zufall: true });
                else
                    zufallOffen = true; // gleich nach dem Start: erst wenn der Dienst antwortet
            }
            else if (klein.startsWith("suche:"))
                Ansicht.suche = arg.slice(6).trim();
            else if (seiten.some(s => s.id === id))
                Ansicht.waehle(id);
        }
        titel: Sprache.t("Musik", "Music")
        leisteAus: Ansicht.laeuftOffen
        // Werkzeugleiste wie überall: Zurück und Titel links, Hinweis ohne Netz und Suche rechts.
        seitenTitel: Ansicht.laeuftOffen ? Sprache.t("Läuft gerade", "Now playing") : Ansicht.oben ? "" : Ansicht.suche !== "" ? Sprache.t("Suche", "Search") : (seiten.find(s => s.id === Ansicht.seite) ? Sprache.t(seiten.find(s => s.id === Ansicht.seite).de, seiten.find(s => s.id === Ansicht.seite).en) : "")
        suche: true
        suchHinweis: Sprache.t("Suchen  (Strg+F)", "Search  (Ctrl+F)")
        onSuchTextChanged: if (suchText !== Ansicht.suche) {
            Ansicht.suche = suchText;
            Ansicht.weg = [];
            Ansicht.laeuftOffen = false;
        }
        links: [
            Knopf {
                visible: musik.zurueckGeht
                width: 36
                height: 36
                flach: true
                symbol: Ansicht.laeuftOffen ? "keyboard_arrow_down" : "arrow_back"
                Accessible.name: Sprache.t("Zurück", "Back")
                onGedrueckt: Ansicht.zurueck()
            }
        ]
        aktionen: [
            Rectangle {
                visible: Bibliothek.ohneNetz
                width: netz.implicitWidth + 40
                height: 30
                radius: 15
                color: Qt.alpha(Optik.warnung, 0.16)
                Symbol {
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    name: "cloud_off"
                    groesse: 16
                    color: Optik.warnung
                }
                Schrift {
                    id: netz
                    x: 32
                    anchors.verticalCenter: parent.verticalCenter
                    text: Einstellungen.wert("musik.nurOffline", false) ? Sprache.t("Nur Heruntergeladenes", "Downloads only") : Sprache.t("Ohne Netz · nur Heruntergeladenes", "Offline · downloads only")
                    groesse: Optik.klein
                    color: Optik.warnung
                }
            }
        ]
        seiten: [
            { id: "start", symbol: "play_circle", de: "Jetzt hören", en: "Listen now" },
            { id: "entdecken", symbol: "explore", de: "Entdecken", en: "Discover" },
            { id: "neu", symbol: "schedule", de: "Zuletzt hinzugefügt", en: "Recently added" },
            { id: "kuenstler", symbol: "artist", de: "Künstler", en: "Artists" },
            { id: "alben", symbol: "album", de: "Alben", en: "Albums" },
            { id: "titel", symbol: "music_note", de: "Titel", en: "Songs" },
            { id: "listen", symbol: "queue_music", de: "Playlists", en: "Playlists" },
            { id: "radio", symbol: "radio", de: "Radio", en: "Radio" },
            { id: "spotify", symbol: "graphic_eq", de: "Spotify", en: "Spotify", zusatz: Bibliothek.spotifyDa && Bibliothek.spotify.geraet === false ? "!" : "" },
            { id: "frei", symbol: "public", de: "Freie Musik", en: "Free music" },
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
            function onSucheChanged() {
                if (fenster.suchText !== Ansicht.suche)
                    fenster.suchText = Ansicht.suche;
            }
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
            onActivated: fenster.suchfeld.feld.forceActiveFocus()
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
        // Strg+1 … Strg+9: Seiten der Leiste der Reihe nach
        Repeater {
            model: 9
            Item {
                required property int index
                Shortcut {
                    sequence: "Ctrl+" + (parent.index + 1)
                    enabled: parent.index < fenster.seiten.length
                    onActivated: Ansicht.waehle(fenster.seiten[parent.index].id)
                }
            }
        }
        Shortcut {
            sequence: "Ctrl+L"
            onActivated: Ansicht.laeuftOffen = !Ansicht.laeuftOffen
        }
        Shortcut {
            sequences: ["Alt+Left", "Backspace", "Escape"]
            enabled: !(fenster.activeFocusItem instanceof TextInput || fenster.activeFocusItem instanceof TextEdit)
            onActivated: Ansicht.zurueck()
        }
        Shortcut {
            sequence: "Space"
            enabled: !(fenster.activeFocusItem instanceof TextInput || fenster.activeFocusItem instanceof TextEdit)
            onActivated: Bibliothek.taste("umschalten")
        }
    }
}
