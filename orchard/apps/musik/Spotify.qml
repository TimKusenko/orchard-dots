import QtQuick
import QtQuick.Controls
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Spotify: ohne Verbindung ein geführter Assistent (eigene App im Entwicklerportal, Client-ID, Freigabe im Browser,
// Ton auf diesem Computer), danach die eigene Spotify-Bibliothek und die Wahl, wo gespielt wird.
Item {
    id: wurzel

    readonly property var s: Bibliothek.spotify
    readonly property bool verbunden: Bibliothek.spotifyDa
    readonly property string ruecksprung: s.ruecksprung ?? ("http://127.0.0.1:" + Einstellungen.wert("spotify.port", 8898) + "/callback")
    property int schritt: 1
    property string fehler: ""
    property bool wartet: false
    property var listen: []
    property var alben: []
    property var lieblinge: []
    property var zuletzt: []
    property bool laedt: false

    function lade() {
        if (!verbunden)
            return;
        laedt = true;
        for (const art of ["listen", "alben", "titel", "zuletzt"])
            Bibliothek.rufe("sp_bibliothek", { art: art }, o => {
                if (!wurzel)
                    return;
                wurzel.laedt = false;
                if (o.fehler !== undefined) {
                    wurzel.fehler = Sprache.t(o.fehler, o.error);
                    return;
                }
                if (art === "listen")
                    wurzel.listen = o.zeilen;
                else if (art === "alben")
                    wurzel.alben = o.zeilen;
                else if (art === "titel")
                    wurzel.lieblinge = o.zeilen;
                else
                    wurzel.zuletzt = o.zeilen;
            });
    }
    // Eingefügte ID säubern wie der Helfer: Leerraum, unsichtbare Zeichen, Anführungszeichen weg; ID aus mehr Text holen.
    function sauber(t) {
        const c = String(t ?? "").replace(/[\s\u200b-\u200f\u2060\ufeff"'“”„‚‘’`]/g, "").toLowerCase();
        const m = c.match(/(?:^|[^0-9a-f])([0-9a-f]{32})(?![0-9a-f])/);
        return m ? m[1] : c;
    }
    function idHinweis(t) {
        const c = sauber(t);
        if (c === "" || /^[0-9a-f]{32}$/.test(c))
            return "";
        if (/[^0-9a-f]/.test(c))
            return Sprache.t("Nur Ziffern 0–9 und Buchstaben a–f – bitte die Client-ID kopieren, nicht das Client-Secret oder den App-Namen.", "Only digits 0–9 and letters a–f – please copy the client ID, not the client secret or the app name.");
        return Sprache.t("%1 von 32 Zeichen", "%1 of 32 characters").arg(c.length);
    }
    // text kommt vom Feld: das liegt im Loader und ist von hier aus nicht per id erreichbar.
    function verbinde(text) {
        fehler = "";
        try {
            const c = sauber(text);
            if (!/^[0-9a-f]{32}$/.test(c)) {
                fehler = idHinweis(text) || Sprache.t("Bitte zuerst die Client-ID eintragen.", "Please enter the client ID first.");
                return;
            }
            Einstellungen.setze("spotify.clientId", c);
            wartet = true;
            Bibliothek.rufe("sp_anmelden", { clientId: c }, o => {
                if (!wurzel)
                    return;
                wartet = false;
                if (o.fehler !== undefined)
                    fehler = Sprache.t(o.fehler, o.error) || Sprache.t("Die Anmeldung hat nicht geklappt.", "Sign-in did not work.");
                else {
                    Bibliothek.spotifyNeu();
                    schritt = 4;
                }
            });
        } catch (e) {
            // Nie still scheitern: auch ein Fehler hier im Programm wird gezeigt.
            wartet = false;
            fehler = Sprache.t("Interner Fehler beim Verbinden: ", "Internal error while connecting: ") + e;
        }
    }
    function freischalten(dann) {
        fehler = "";
        wartet = true;
        Bibliothek.rufe("sp_geraet_anmelden", {}, o => {
            if (!wurzel)
                return;
            wartet = false;
            if (o.fehler !== undefined)
                fehler = Sprache.t(o.fehler, o.error);
            else {
                Bibliothek.spotifyNeu();
                dann?.();
            }
        });
    }
    function geraeteMenue(von) {
        Bibliothek.rufe("sp_geraete", {}, o => {
            if (o.fehler !== undefined) {
                Bibliothek.melde(Sprache.t(o.fehler, o.error), false);
                return;
            }
            Ansicht.menue.zeige(von, 0, von.height + 4, o.liste.map(g => ({
                symbol: g.eigen ? "computer" : g.art === "smartphone" ? "smartphone" : g.art === "speaker" ? "speaker" : g.art === "tv" ? "tv" : "devices",
                text: (g.eigen ? Sprache.t("Dieser Computer", "This computer") : g.name) + (g.aktiv ? "  ✓" : ""),
                tun: () => Bibliothek.tue("sp_geraet", { id: g.id })
            })));
        });
    }

    Component.onCompleted: lade()
    onVerbundenChanged: if (verbunden && schritt !== 4)
        lade()

    // ---------- Assistent ----------
    Loader {
        anchors.fill: parent
        active: !wurzel.verbunden || wurzel.schritt === 4
        sourceComponent: Item {
            Schritt {
                anchors.fill: parent
                visible: wurzel.schritt === 1
                symbol: "graphic_eq"
                nummer: 1
                von: 4
                frage: Sprache.t("Spotify in der Musik-App", "Spotify in Music")
                text: Sprache.t("Such, stöbere in deinen Playlists und spiel Spotify hier ab – mit Liedtext, Steuerung in der Leiste und auf jedem deiner Geräte. Dafür braucht es Spotify Premium und einmal etwa fünf Minuten: Spotify lässt eigene Programme nur über eine eigene, kostenlose App im Entwicklerportal zu.", "Search, browse your playlists and play Spotify right here – with lyrics, controls in the bar and on any of your devices. This needs Spotify Premium and about five minutes once: Spotify only allows own programs through your own free app in the developer dashboard.")
                haupt: Sprache.t("Los geht’s", "Let’s go")
                hauptSymbol: "arrow_forward"
                onWeiter: wurzel.schritt = 2
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Herunterladen gibt es bei Spotify nicht: Die Titel sind kopiergeschützt, und die Nutzungsbedingungen verbieten es. Offline hören geht weiter in der Spotify-App.", "There is no downloading from Spotify: songs are copy-protected and the terms of use forbid it. Offline listening still works in the Spotify app.")
                }
            }
            Schritt {
                anchors.fill: parent
                visible: wurzel.schritt === 2
                symbol: "app_registration"
                nummer: 2
                von: 4
                zurueck: true
                frage: Sprache.t("Eigene App anlegen", "Create your own app")
                text: Sprache.t("Öffne das Entwicklerportal und melde dich mit deinem Spotify-Konto an. Dann „Create app“: Name und Beschreibung frei wählen, bei „Redirect URIs“ genau diese Adresse eintragen, „Web API“ ankreuzen und speichern.", "Open the developer dashboard and sign in with your Spotify account. Then “Create app”: pick any name and description, enter exactly this address under “Redirect URIs”, tick “Web API” and save.")
                haupt: Sprache.t("Weiter", "Next")
                hauptSymbol: "arrow_forward"
                onWeiter: wurzel.schritt = 3
                onZurueckGewaehlt: wurzel.schritt = 1
                Knopf {
                    height: 40
                    symbol: "open_in_new"
                    text: Sprache.t("Entwicklerportal öffnen", "Open developer dashboard")
                    onGedrueckt: Qt.openUrlExternally("https://developer.spotify.com/dashboard")
                }
                Rectangle {
                    width: parent.width
                    height: 48
                    radius: 12
                    color: Optik.beruehrt
                    Schrift {
                        x: 14
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 120
                        text: wurzel.ruecksprung
                        font.family: "monospace"
                    }
                    Knopf {
                        anchors.right: parent.right
                        anchors.rightMargin: 6
                        anchors.verticalCenter: parent.verticalCenter
                        height: 34
                        flach: true
                        symbol: "content_copy"
                        text: Sprache.t("Kopieren", "Copy")
                        onGedrueckt: {
                            Quickshell.clipboardText = wurzel.ruecksprung;
                            Bibliothek.melde(Sprache.t("Adresse kopiert.", "Address copied."), true);
                        }
                    }
                }
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Wichtig: „127.0.0.1“, nicht „localhost“ – Spotify nimmt nur diese Form an. Willst du Familie mitnutzen lassen: unter „User Management“ bis zu fünf Konten eintragen.", "Important: “127.0.0.1”, not “localhost” – Spotify only accepts this form. To let family use it: add up to five accounts under “User Management”.")
                }
            }
            Schritt {
                anchors.fill: parent
                visible: wurzel.schritt === 3
                symbol: "key"
                nummer: 3
                von: 4
                zurueck: true
                frage: Sprache.t("Client-ID eintragen", "Enter the client ID")
                text: Sprache.t("Bei deiner App unter „Settings“ steht die Client-ID (32 Zeichen). Ein Geheimnis brauchst du nicht. Danach öffnet sich der Browser: dort einmal „Zustimmen“.", "Your app’s “Settings” show the client ID (32 characters). You do not need a secret. Then your browser opens: click “Agree” once.")
                haupt: wurzel.wartet ? Sprache.t("Warte auf den Browser …", "Waiting for the browser …") : Sprache.t("Mit Spotify verbinden", "Connect to Spotify")
                hauptSymbol: "link"
                hauptGeht: /^[0-9a-f]{32}$/.test(wurzel.sauber(idFeld.text))
                beschaeftigt: wurzel.wartet
                fehler: wurzel.fehler
                onWeiter: wurzel.verbinde(idFeld.text)
                onZurueckGewaehlt: wurzel.schritt = 2
                Feld {
                    id: idFeld
                    width: parent.width
                    titel: Sprache.t("Client-ID", "Client ID")
                    hinweis: "0123456789abcdef…"
                    symbol: "badge"
                    Component.onCompleted: text = Einstellungen.wert("spotify.clientId", "")
                    onAngenommen: if (/^[0-9a-f]{32}$/.test(wurzel.sauber(text)))
                        wurzel.verbinde(text)
                }
                Schrift {
                    width: parent.width
                    visible: text !== ""
                    text: wurzel.idHinweis(idFeld.text)
                    wrapMode: Text.WordWrap
                    color: Optik.warnung
                }
                // Geht der Browser nicht von selbst auf: Link öffnen oder kopieren.
                Column {
                    width: parent.width
                    spacing: 8
                    visible: wurzel.wartet && (wurzel.s.adresse ?? "") !== ""
                    Schrift {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Sprache.t("Kein Browser aufgegangen? Öffne den Link selbst und klicke dort „Zustimmen“:", "No browser opened? Open the link yourself and click “Agree” there:")
                    }
                    Row {
                        spacing: 8
                        Knopf {
                            height: 36
                            symbol: "open_in_new"
                            text: Sprache.t("Link öffnen", "Open link")
                            onGedrueckt: Qt.openUrlExternally(wurzel.s.adresse)
                        }
                        Knopf {
                            height: 36
                            flach: true
                            symbol: "content_copy"
                            text: Sprache.t("Link kopieren", "Copy link")
                            onGedrueckt: Quickshell.clipboardText = wurzel.s.adresse
                        }
                    }
                }
            }
            Schritt {
                anchors.fill: parent
                visible: wurzel.schritt === 4
                symbol: "speaker"
                nummer: 4
                von: 4
                frage: Sprache.t("Ton auf diesem Computer", "Audio on this computer")
                text: (wurzel.s.konto?.name ? Sprache.t("Verbunden als %1. ", "Connected as %1. ").arg(wurzel.s.konto.name) : "") + Sprache.t("Damit Spotify auch hier erklingt, wird dieser Computer ein Spotify-Lautsprecher („%1“). Spotify fragt dafür noch einmal im Browser nach. Ohne das steuerst du nur andere Geräte wie Handy oder Box.", "For Spotify to play here too, this computer becomes a Spotify speaker (“%1”). Spotify asks once more in your browser. Without it you only control other devices such as your phone or a speaker.").arg(Einstellungen.wert("spotify.geraetName", "Orchard"))
                haupt: wurzel.wartet ? Sprache.t("Warte auf den Browser …", "Waiting for the browser …") : Sprache.t("Freischalten", "Unlock")
                hauptSymbol: "lock_open"
                hauptGeht: wurzel.s.motor !== false
                beschaeftigt: wurzel.wartet
                neben: Sprache.t("Später", "Later")
                fehler: wurzel.s.motor === false ? Sprache.t("spotifyd fehlt noch: Einstellungen → Aktualisieren installiert es nach.", "spotifyd is still missing: Settings → Update installs it.") : wurzel.fehler
                onWeiter: wurzel.freischalten(() => {
                    wurzel.schritt = 5;
                    wurzel.lade();
                })
                onNebenGewaehlt: {
                    wurzel.schritt = 5;
                    wurzel.lade();
                }
                // spotifyd öffnet den Browser selbst; geht keiner auf: Link öffnen oder kopieren.
                Column {
                    width: parent.width
                    spacing: 8
                    visible: wurzel.wartet && (wurzel.s.adresse ?? "") !== ""
                    Schrift {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        text: Sprache.t("Kein Browser aufgegangen? Öffne den Link selbst und bestätige dort:", "No browser opened? Open the link yourself and confirm there:")
                    }
                    Row {
                        spacing: 8
                        Knopf {
                            height: 36
                            symbol: "open_in_new"
                            text: Sprache.t("Link öffnen", "Open link")
                            onGedrueckt: Qt.openUrlExternally(wurzel.s.adresse)
                        }
                        Knopf {
                            height: 36
                            flach: true
                            symbol: "content_copy"
                            text: Sprache.t("Link kopieren", "Copy link")
                            onGedrueckt: Quickshell.clipboardText = wurzel.s.adresse
                        }
                    }
                }
            }
        }
    }

    // ---------- Bibliothek ----------
    Flickable {
        anchors.fill: parent
        visible: wurzel.verbunden && wurzel.schritt !== 4
        clip: true
        contentHeight: spalte.height + 40
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}

        Column {
            id: spalte
            x: 24
            y: 8
            width: parent.width - 48
            spacing: 24

            // Konto und wo gespielt wird
            Item {
                width: parent.width
                height: 48
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Rectangle {
                        width: 40
                        height: 40
                        radius: 20
                        color: Qt.alpha(Optik.akzent, 0.16)
                        Symbol {
                            anchors.centerIn: parent
                            name: "graphic_eq"
                            color: Optik.akzent
                        }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Schrift {
                            text: wurzel.s.konto?.name ?? "Spotify"
                            font.weight: Font.DemiBold
                        }
                        Schrift {
                            leise: true
                            groesse: Optik.klein
                            text: wurzel.s.konto?.premium === false ? Sprache.t("Kein Premium – Abspielen geht nicht", "No Premium – playback is not possible") : Sprache.t("Spotify Premium", "Spotify Premium")
                            color: wurzel.s.konto?.premium === false ? Optik.warnung : Optik.leise
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Knopf {
                        id: geraetKnopf
                        height: 36
                        symbol: Bibliothek.stand.spotify && !Bibliothek.stand.spotify.eigen ? "devices" : "computer"
                        text: Bibliothek.stand.spotify?.geraet && !Bibliothek.stand.spotify.eigen ? Bibliothek.stand.spotify.geraet : Sprache.t("Dieser Computer", "This computer")
                        Accessible.name: Sprache.t("Wiedergabe auf …", "Play on …")
                        onGedrueckt: wurzel.geraeteMenue(geraetKnopf)
                    }
                    Knopf {
                        width: 36
                        height: 36
                        flach: true
                        symbol: "refresh"
                        Accessible.name: Sprache.t("Neu laden", "Reload")
                        onGedrueckt: wurzel.lade()
                    }
                }
            }

            // Ton noch nicht freigeschaltet
            Karte {
                visible: wurzel.s.geraet === false
                width: parent.width
                height: 76
                Symbol {
                    x: 18
                    anchors.verticalCenter: parent.verticalCenter
                    name: "speaker"
                    color: Optik.akzent
                }
                Column {
                    x: 52
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 52 - freiKnopf.width - 30
                    Schrift {
                        text: Sprache.t("Ton auf diesem Computer", "Audio on this computer")
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        leise: true
                        groesse: Optik.klein
                        text: Sprache.t("Noch nicht freigeschaltet – du steuerst gerade nur andere Geräte.", "Not unlocked yet – you only control other devices for now.")
                    }
                }
                Knopf {
                    id: freiKnopf
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    height: 36
                    aktiv: true
                    symbol: wurzel.wartet ? "hourglass_top" : "lock_open"
                    enabled: !wurzel.wartet
                    text: Sprache.t("Freischalten", "Unlock")
                    onGedrueckt: wurzel.freischalten()
                }
            }

            Sucht {
                visible: wurzel.laedt && wurzel.listen.length + wurzel.alben.length + wurzel.lieblinge.length === 0
                anchors.horizontalCenter: parent.horizontalCenter
                text: Sprache.t("Deine Spotify-Bibliothek wird geladen …", "Loading your Spotify library …")
            }

            Regal {
                width: parent.width
                titel: Sprache.t("Deine Playlists", "Your playlists")
                alben: wurzel.listen
                art: "liste"
                kachel: 150
            }
            Regal {
                width: parent.width
                titel: Sprache.t("Gespeicherte Alben", "Saved albums")
                alben: wurzel.alben
                kachel: 150
            }
            Column {
                visible: wurzel.zuletzt.length > 0
                width: parent.width
                spacing: 6
                Schrift {
                    text: Sprache.t("Zuletzt gehört", "Recently played")
                    groesse: Optik.gross + 5
                    font.weight: Font.Bold
                }
                Repeater {
                    model: wurzel.zuletzt.slice(0, 6)
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: spalte.width
                        titel: modelData
                        onSpielen: Bibliothek.spiele({ titel: wurzel.zuletzt.map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
            Column {
                visible: wurzel.lieblinge.length > 0
                width: parent.width
                spacing: 6
                Item {
                    width: parent.width
                    height: 32
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.t("Lieblingssongs", "Liked songs")
                        groesse: Optik.gross + 5
                        font.weight: Font.Bold
                    }
                    Knopf {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 32
                        aktiv: true
                        symbol: "play_arrow"
                        text: Sprache.t("Abspielen", "Play")
                        onGedrueckt: Bibliothek.spiele({ titel: wurzel.lieblinge.map(t => t.id), ab: 0 })
                    }
                }
                Repeater {
                    model: wurzel.lieblinge
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: spalte.width
                        titel: modelData
                        onSpielen: Bibliothek.spiele({ titel: wurzel.lieblinge.map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
            Schrift {
                visible: wurzel.fehler !== "" && !wurzel.laedt
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Optik.warnung
                text: wurzel.fehler
            }

            // Leise unten: warum es kein Herunterladen gibt, Abmelden
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.kartenLinie
            }
            Item {
                width: parent.width
                height: Math.max(hinweis.implicitHeight, 34)
                Schrift {
                    id: hinweis
                    width: parent.width - abmelden.width - 16
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Ton über spotifyd · Angaben über die Spotify Web API. Herunterladen gibt es bei Spotify nicht: Die Titel sind kopiergeschützt, und die Nutzungsbedingungen verbieten es – offline hören geht in der Spotify-App.", "Audio via spotifyd · details via the Spotify Web API. There is no downloading from Spotify: songs are copy-protected and the terms of use forbid it – offline listening works in the Spotify app.")
                }
                Knopf {
                    id: abmelden
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    flach: true
                    symbol: "logout"
                    text: Sprache.t("Abmelden", "Sign out")
                    onGedrueckt: Ansicht.frage.frage(Sprache.t("Spotify abmelden?", "Sign out of Spotify?"), Sprache.t("Die Anmeldung wird von diesem Computer gelöscht. Deine Spotify-Bibliothek bleibt bei Spotify.", "The sign-in is removed from this computer. Your Spotify library stays with Spotify."), Sprache.t("Abmelden", "Sign out"), true, () => Bibliothek.tue("sp_abmelden", {}, () => {
                            wurzel.schritt = 1;
                            Bibliothek.spotifyNeu();
                        }))
                }
            }
        }
    }
}
