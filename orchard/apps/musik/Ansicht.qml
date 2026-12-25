pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Wo man im Programm ist und was man mit Titeln und Alben tun kann.
Singleton {
    id: wurzel

    property string seite: "start"
    property var weg: [] // [{ art: "album"|"kuenstler"|"liste", id }]
    readonly property var oben: weg.length > 0 ? weg[weg.length - 1] : null
    property bool laeuftOffen: false
    // Welche Hälfte „Läuft gerade" rechts zeigt: liedtext oder schlange
    property string laeuftReiter: "liedtext"
    property string suche: ""
    property Item menue: null
    property Item listenWahl: null
    property Item frage: null
    property Item nachtragen: null

    // Neu getippt: zurück zur Suche, auch wenn gerade ein Album aus ihr offen ist.
    onSucheChanged: if (suche !== "" && weg.length > 0)
        weg = []
    function waehle(s) {
        seite = s;
        weg = [];
        suche = "";
        laeuftOffen = false;
    }
    function oeffne(art, id) {
        weg = weg.concat([{ art: art, id: id }]);
        laeuftOffen = false;
    }
    function zurueck() {
        if (laeuftOffen)
            laeuftOffen = false;
        else if (weg.length > 0)
            weg = weg.slice(0, -1);
        else if (suche !== "")
            suche = "";
    }
    function laden(art, id) {
        Bibliothek.tue("laden", { art: art, id: id }, o => Bibliothek.melde(o.neu > 0 ? Sprache.t(o.neu + " Titel werden heruntergeladen.", o.neu + " tracks are being downloaded.") : Sprache.t("Ist schon auf diesem Computer.", "Already on this computer."), true));
    }
    function einreihen(art, id, naechstes) {
        Bibliothek.tue("einreihen", { art: art, id: id, titel: art === "titel" ? [id] : [], naechstes: naechstes }, () => Bibliothek.melde(naechstes ? Sprache.t("Kommt als Nächstes.", "Plays next.") : Sprache.t("Hinten angehängt.", "Added to the queue."), true));
    }
    function titelMenue(von, x, y, t, mehr) {
        if (!menue || !t)
            return;
        if (t.quelle === "spotify") {
            menue.zeige(von, x, y, [
                { symbol: "queue_music", text: Sprache.t("In die Spotify-Warteschlange", "Add to Spotify queue"), tun: () => einreihen("titel", t.id, false) },
                { symbol: "favorite", text: t.favorit ? Sprache.t("Aus Lieblingssongs entfernen", "Remove from Liked Songs") : Sprache.t("Zu Lieblingssongs", "Add to Liked Songs"), tun: () => Bibliothek.tue("favorit", { id: t.id, an: !t.favorit }) },
                { symbol: "download", text: Sprache.t("Herunterladen geht bei Spotify nicht", "Spotify songs cannot be downloaded"), aus: true },
                null,
                { symbol: "album", text: Sprache.t("Zum Album", "Go to album"), aus: !t.album_id, tun: () => oeffne("album", t.album_id) },
                { symbol: "person", text: Sprache.t("Zum Künstler", "Go to artist"), aus: !t.kuenstler_id, tun: () => oeffne("kuenstler", t.kuenstler_id) }
            ]);
            return;
        }
        const offline = t.quelle !== "lokal";
        menue.zeige(von, x, y, [
            { symbol: "playlist_play", text: Sprache.t("Als Nächstes", "Play next"), tun: () => einreihen("titel", t.id, true) },
            { symbol: "queue_music", text: Sprache.t("Hinten anhängen", "Add to queue"), tun: () => einreihen("titel", t.id, false) },
            { symbol: "playlist_add", text: Sprache.t("Zu einer Liste …", "Add to playlist …"), tun: () => listenWahl.zeige([t.id]) },
            null,
            { symbol: "favorite", text: t.favorit ? Sprache.t("Kein Favorit mehr", "Remove favourite") : Sprache.t("Favorit", "Favourite"), tun: () => Bibliothek.tue("favorit", { id: t.id, an: !t.favorit }) },
            { symbol: "download", text: Sprache.t("Herunterladen", "Download"), aus: !offline || t.offline === "da", tun: () => laden("titel", t.id) },
            { symbol: "delete", text: Sprache.t("Vom Computer löschen", "Remove download"), aus: t.offline !== "da", gefahr: true, tun: () => Bibliothek.tue("offline_loesche", { art: "titel", id: t.id }) },
            null,
            { symbol: "album", text: Sprache.t("Zum Album", "Go to album"), aus: !t.album_id, tun: () => oeffne("album", t.album_id) },
            { symbol: "person", text: Sprache.t("Zum Künstler", "Go to artist"), aus: !t.kuenstler_id, tun: () => oeffne("kuenstler", t.kuenstler_id) }
        ].concat(mehr ?? []));
    }
    function albumMenue(von, x, y, a, art) {
        if (!menue || !a)
            return;
        art = art ?? "album";
        menue.zeige(von, x, y, [
            { symbol: "play_arrow", text: Sprache.t("Abspielen", "Play"), tun: () => Bibliothek.spiele({ art: art, id: a.id }) },
            { symbol: "shuffle", text: Sprache.t("Zufällig", "Shuffle"), tun: () => Bibliothek.spiele({ art: art, id: a.id, zufall: true }) },
            { symbol: "playlist_play", text: Sprache.t("Als Nächstes", "Play next"), tun: () => einreihen(art, a.id, true) },
            { symbol: "queue_music", text: Sprache.t("Hinten anhängen", "Add to queue"), tun: () => einreihen(art, a.id, false) },
            null,
            { symbol: "download", text: a.quelle === "spotify" ? Sprache.t("Herunterladen geht bei Spotify nicht", "Spotify songs cannot be downloaded") : Sprache.t("Herunterladen", "Download"), aus: a.quelle === "lokal" || a.quelle === "spotify", tun: () => laden(art, a.id) },
            { symbol: "person", text: Sprache.t("Zum Künstler", "Go to artist"), aus: !a.kuenstler_id || art !== "album", tun: () => oeffne("kuenstler", a.kuenstler_id) }
        ].concat(art === "album" && a.quelle === "lokal" && nachtragen ? [null, { symbol: "travel_explore", text: Sprache.t("Angaben nachtragen …", "Fill in details …"), tun: () => nachtragen.zeige(a) }] : []));
    }
}
