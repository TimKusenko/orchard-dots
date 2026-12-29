//@ pragma UseQApplication
//@ pragma AppId orchard-video
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.video

// Video: Mediathek und Spieler. Argument: eine Videodatei (Doppelklick in Dateien), eine Adresse
// oder eine Seite (start, alle, ordner). Beim Abspielen gehört dem Bild das ganze Fenster.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Video", "Video")
        einstellungsSeite: "video"
        implicitWidth: 1120
        implicitHeight: 700
        readonly property bool spielt: video.spielt
        leisteAus: spielt
        werkzeugleiste: !spielt
        // Über dem Bild nur, solange die Steuerung zu sehen ist
        knoepfe: !spielt || video.spieler.zeigt || !video.spieler.spielt
        seiten: [
            { id: "start", symbol: "play_circle", de: "Weiterschauen", en: "Watch now" },
            { id: "alle", symbol: "video_library", de: "Alle Videos", en: "All videos" },
            { id: "ordner", symbol: "folder", de: "Ordner", en: "Folders" }
        ]
        seitenTitel: "" // die Seiten haben eigene Überschriften
        suche: true
        suchHinweis: Sprache.t("Videos suchen", "Search videos")
        onSeiteChanged: video.ordnerOffen = ""
        aktionen: [
            Knopf {
                flach: true
                symbol: "link"
                Accessible.name: Sprache.t("Adresse öffnen (Strg+U)", "Open address (Ctrl+U)")
                onGedrueckt: video.oeffneAdresseDialog()
            },
            Knopf {
                flach: true
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu einlesen", "Reload")
                onGedrueckt: video.lies()
            },
            Knopf {
                symbol: "file_open"
                text: Sprache.t("Öffnen …", "Open …")
                onGedrueckt: video.dateiOeffnen()
            }
        ]
        unten: [
            LeistenZeile {
                width: parent.width
                symbol: "folder_open"
                text: Sprache.t("Videoordner …", "Videos folder …")
                onGewaehlt: video.ordnerWaehlen()
            }
        ]
        menues: [
            { id: "ablage", punkte: [
                    { id: "oeffnen", de: "Öffnen …", en: "Open …", taste: "Strg+O" },
                    { id: "adresse", de: "Adresse öffnen …", en: "Open Address …", taste: "Strg+U" },
                    { id: "ordner", de: "Videoordner wählen …", en: "Choose Videos Folder …" },
                    { id: "mpv", de: "In mpv öffnen", en: "Open in mpv", aus: !spielt }] },
            { id: "darstellung", punkte: [
                    { id: "vollbild", de: "Vollbild", en: "Full Screen", taste: "F", aus: !spielt, haken: fenster.vollbild },
                    { id: "pip", de: "Bild im Bild", en: "Picture in Picture", taste: "P", aus: !spielt, haken: fenster.pip }] },
            { id: "wiedergabe", de: "Wiedergabe", en: "Playback", punkte: [
                    { id: "spiel", de: "Abspielen/Pause", en: "Play/Pause", taste: "Leertaste", aus: !spielt },
                    { id: "zurueck10", de: "10 s zurück", en: "Back 10 s", taste: "J", aus: !spielt },
                    { id: "vor10", de: "10 s vor", en: "Forward 10 s", taste: "L", aus: !spielt },
                    { id: "naechstes", de: "Nächstes Video", en: "Next Video", taste: "N", aus: !spielt || video.naechstes === null },
                    { id: "kapitelVor", de: "Nächstes Kapitel", en: "Next Chapter", taste: "Bild↓", aus: !spielt || video.spieler.kapitel.length === 0 },
                    { id: "kapitelZurueck", de: "Voriges Kapitel", en: "Previous Chapter", taste: "Bild↑", aus: !spielt || video.spieler.kapitel.length === 0 },
                    { id: "wiederholen", de: "Wiederholen", en: "Repeat", taste: "R", aus: !spielt, haken: video.spieler.wiederholen },
                    { strich: true },
                    { id: "schneller", de: "Schneller", en: "Faster", taste: "]", aus: !spielt },
                    { id: "langsamer", de: "Langsamer", en: "Slower", taste: "[", aus: !spielt },
                    { id: "normal", de: "Normales Tempo", en: "Normal Speed", taste: "=", aus: !spielt },
                    { strich: true },
                    { id: "untertitel", de: "Nächste Untertitel", en: "Next Subtitles", taste: "C", aus: !spielt },
                    { id: "tonspur", de: "Nächste Tonspur", en: "Next Audio Track", taste: "A", aus: !spielt },
                    { id: "standbild", de: "Standbild sichern", en: "Save Still", taste: "S", aus: !spielt },
                    { id: "info", de: "Informationen", en: "Information", taste: "I", aus: !spielt, haken: video.spieler.infoOffen },
                    { id: "tasten", de: "Tastenkürzel", en: "Keyboard Shortcuts", taste: "?", aus: !spielt },
                    { strich: true },
                    { id: "schliessen", de: "Zur Mediathek", en: "Back to Library", taste: "Esc", aus: !spielt }] }
        ]
        onMenuePunkt: id => {
            const s = video.spieler;
            if (id === "oeffnen")
                video.dateiOeffnen();
            else if (id === "adresse")
                video.oeffneAdresseDialog();
            else if (id === "ordner")
                video.ordnerWaehlen();
            else if (id === "mpv" && s.video)
                s.zeigeMenue(s, s.width / 2, s.height / 2);
            else if (id === "vollbild")
                fenster.vollbildUmschalten();
            else if (id === "pip")
                fenster.pipUmschalten();
            else if (id === "spiel")
                s.umschalten();
            else if (id === "zurueck10")
                s.spring(-Number(Einstellungen.wert("video.sprung", 10)) * 1000);
            else if (id === "vor10")
                s.spring(Number(Einstellungen.wert("video.sprung", 10)) * 1000);
            else if (id === "naechstes" && video.naechstes)
                video.spiele(video.naechstes);
            else if (id === "schneller")
                s.setzeTempo(s.tempo + 0.25);
            else if (id === "langsamer")
                s.setzeTempo(s.tempo - 0.25);
            else if (id === "normal")
                s.setzeTempo(1);
            else if (id === "untertitel")
                s.naechsterUntertitel();
            else if (id === "tonspur")
                s.naechsteTonspur();
            else if (id === "standbild")
                s.standbildSichern();
            else if (id === "kapitelVor")
                s.kapitelSprung(1);
            else if (id === "kapitelZurueck")
                s.kapitelSprung(-1);
            else if (id === "wiederholen")
                s.wiederholenUmschalten();
            else if (id === "info")
                s.infoUmschalten();
            else if (id === "tasten")
                s.hilfeOffen = true;
            else if (id === "schliessen")
                s.schliessen();
        }

        property bool vollbild: false
        property bool pip: false
        function vollbildUmschalten() {
            vollbild = !vollbild;
            Quickshell.execDetached(["orchard-fenster", "vollbild"]);
        }
        function pipUmschalten() {
            if (!pip && !video.spielt)
                return;
            pip = !pip;
            if (!pip)
                Quickshell.execDetached(["orchard-app", "video"]); // großes Fenster nach vorn
        }
        onSuchTextChanged: video.suche = suchText
        onGerufen: arg => {
            if (["start", "alle", "ordner"].indexOf(arg) >= 0)
                seite = arg;
            else
                video.oeffneArgument(arg);
        }
        Component.onCompleted: if (["start", "alle", "ordner"].indexOf(argument) >= 0)
            seite = argument

        Video {
            id: video
            anchors.fill: parent
            seite: fenster.seite
            argument: ["start", "alle", "ordner"].indexOf(fenster.argument) >= 0 ? "" : fenster.argument
            bildImBild: fenster.pip
            pipAusgabe: pipFenster.ausgabe
            vollbild: fenster.vollbild
            linksFrei: fenster.knoepfeBreite
            onPipUmschalten: fenster.pipUmschalten()
            onVollbildUmschalten: fenster.vollbildUmschalten()
        }
        Shortcut {
            sequence: "Ctrl+O"
            onActivated: video.dateiOeffnen()
        }
        Shortcut {
            sequence: "Ctrl+U"
            onActivated: video.oeffneAdresseDialog()
        }
        Shortcut {
            sequence: "Ctrl+F"
            enabled: !fenster.spielt
            onActivated: fenster.suchfeld.feld.forceActiveFocus()
        }
    }
    BildImBild {
        id: pipFenster
        visible: fenster.pip
        spieler: video.spieler
        onZurueck: fenster.pipUmschalten()
    }
}
