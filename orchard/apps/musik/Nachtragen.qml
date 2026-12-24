import QtQuick
import qs.dienste
import qs.bausteine

// Angaben und Cover für ein Album auf diesem Computer nachtragen: Suche bei MusicBrainz, Vorschau der
// Änderungen, erst „Übernehmen" schreibt in die Dateien. Nur auf Knopfdruck, höchstens eine Anfrage je
// Sekunde (orchard-musik-netz). Danach liest der Dienst den Musikordner neu ein.
Blatt {
    id: wurzel

    property var album: null
    property var vorschlaege: []
    property var gewaehlt: null
    property var vorschau: null
    property bool mitCover: true
    property string stand: "" // suchen | vorschau | schreiben
    property string fehler: ""
    property bool gesucht: false

    function zeige(a) {
        album = a;
        vorschlaege = [];
        gewaehlt = null;
        vorschau = null;
        fehler = "";
        gesucht = false;
        stand = "";
        mitCover = true;
        sAlbum.text = a?.name ?? "";
        sKuenstler.text = a?.kuenstler ?? "";
        auf();
    }
    function suche() {
        fehler = "";
        vorschau = null;
        gewaehlt = null;
        stand = "suchen";
        ruf.rufe(["orchard-musik-netz", "mb-suche", "-"], JSON.stringify({ album: sAlbum.text.trim(), kuenstler: sKuenstler.text.trim() }));
    }
    function waehle(v) {
        gewaehlt = v;
        vorschau = null;
        fehler = "";
        stand = "vorschau";
        ruf.rufe(["orchard-musik-netz", "mb-vorschau", "-"], JSON.stringify({ album_id: album.id, mbid: v.mbid }));
    }
    function uebernehmen() {
        stand = "schreiben";
        fehler = "";
        ruf.rufe(["orchard-musik-netz", "nachtragen", "-"], JSON.stringify({ album_id: album.id, mbid: gewaehlt.mbid, cover: mitCover }));
    }

    titel: Sprache.t("Angaben nachtragen", "Fill in details")
    breite: 600

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.vorschlaege !== undefined) {
                wurzel.vorschlaege = o.vorschlaege;
                wurzel.gesucht = true;
            } else if (o.vorschau !== undefined)
                wurzel.vorschau = o.vorschau;
            else if (o.ergebnis !== undefined) {
                const e = o.ergebnis;
                Bibliothek.melde(Sprache.t("%1 Dateien aktualisiert%2.", "%1 files updated%2.").arg(e.geschrieben).arg(e.cover ? Sprache.t(", Cover gespeichert", ", cover saved") : ""), true);
                // Den Musikordner neu einlesen, damit die neuen Angaben erscheinen.
                for (const q of Bibliothek.quellen)
                    if (q.art === "ordner")
                        Bibliothek.tue("abgleich", { id: q.id });
                wurzel.zu();
            }
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung !== "" ? meldung : Sprache.t("Das hat nicht geklappt.", "That did not work.");
        }
    }

    Schrift {
        width: parent.width
        text: Sprache.t("Sucht das Album bei MusicBrainz und das Cover im Cover Art Archive. Es geht erst etwas ins Netz, wenn du auf „Suchen“ drückst.", "Looks the album up on MusicBrainz and the cover on the Cover Art Archive. Nothing goes online until you press “Search”.")
        leise: true
        wrapMode: Text.Wrap
    }
    Row {
        width: parent.width
        spacing: 10
        Feld {
            id: sAlbum
            width: (parent.width - suchKnopf.width - 20) / 2
            titel: Sprache.t("Album", "Album")
            symbol: "album"
            onAngenommen: wurzel.suche()
        }
        Feld {
            id: sKuenstler
            width: (parent.width - suchKnopf.width - 20) / 2
            titel: Sprache.t("Künstler", "Artist")
            symbol: "person"
            onAngenommen: wurzel.suche()
        }
        Knopf {
            id: suchKnopf
            anchors.bottom: parent.bottom
            height: 38
            aktiv: true
            symbol: "travel_explore"
            text: Sprache.t("Suchen", "Search")
            enabled: sAlbum.text.trim() !== "" && !ruf.laeuft
            onGedrueckt: wurzel.suche()
        }
    }
    Schrift {
        width: parent.width
        visible: wurzel.fehler !== ""
        text: wurzel.fehler
        color: Optik.warnung
        wrapMode: Text.Wrap
    }
    Schrift {
        visible: ruf.laeuft
        text: wurzel.stand === "schreiben" ? Sprache.t("Schreibt in die Dateien …", "Writing to the files …") : Sprache.t("Fragt bei MusicBrainz an …", "Asking MusicBrainz …")
        leise: true
    }
    Schrift {
        width: parent.width
        visible: wurzel.gesucht && wurzel.vorschlaege.length === 0 && !ruf.laeuft
        text: Sprache.t("Nichts gefunden. Versuch es mit einer kürzeren Schreibweise.", "Nothing found. Try a shorter spelling.")
        leise: true
        wrapMode: Text.Wrap
    }

    // Vorschläge
    Column {
        width: parent.width
        spacing: 2
        visible: wurzel.vorschau === null && wurzel.vorschlaege.length > 0
        Repeater {
            model: wurzel.vorschlaege
            Rectangle {
                id: zeile
                required property var modelData
                width: parent.width
                height: 48
                radius: Math.min(10, Optik.rundung)
                color: wahlMaus.containsMouse ? Optik.beruehrt : "transparent"
                Accessible.role: Accessible.Button
                Accessible.name: modelData.titel + ", " + modelData.kuenstler
                Column {
                    x: 10
                    width: parent.width - 20
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 1
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.titel
                        font.weight: Font.Medium
                    }
                    Schrift {
                        width: parent.width
                        text: [zeile.modelData.kuenstler, zeile.modelData.jahr, zeile.modelData.land, Sprache.t("%1 Titel", "%1 tracks").arg(zeile.modelData.titelzahl)].filter(x => x && x !== "").join("  ·  ")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: wahlMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !ruf.laeuft
                    onClicked: wurzel.waehle(zeile.modelData)
                }
            }
        }
    }

    // Vorschau der Änderungen
    Column {
        width: parent.width
        spacing: 6
        visible: wurzel.vorschau !== null
        Schrift {
            width: parent.width
            text: Sprache.t("Album: %1 → %2", "Album: %1 → %2").arg(wurzel.vorschau?.album?.alt ?? "").arg(wurzel.vorschau?.album?.neu ?? "")
            wrapMode: Text.Wrap
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Künstler: %1 · Jahr: %2", "Artist: %1 · Year: %2").arg(wurzel.vorschau?.kuenstler ?? "").arg(wurzel.vorschau?.jahr?.neu || "–")
            wrapMode: Text.Wrap
        }
        Schrift {
            width: parent.width
            text: (wurzel.vorschau?.titel ?? []).length > 0 ? Sprache.t("%1 Titelnamen ändern sich, %2 bleiben gleich:", "%1 song titles change, %2 stay the same:").arg(wurzel.vorschau.titel.length).arg(wurzel.vorschau.gleich) : Sprache.t("Alle Titelnamen bleiben gleich.", "All song titles stay the same.")
            leise: true
            wrapMode: Text.Wrap
        }
        Repeater {
            model: (wurzel.vorschau?.titel ?? []).slice(0, 30)
            Schrift {
                required property var modelData
                width: parent.width
                text: modelData.nr + ".  " + modelData.alt + "  →  " + modelData.neu
                groesse: Optik.klein
            }
        }
        Item {
            width: parent.width
            height: 36
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Cover aus dem Cover Art Archive holen", "Fetch the cover from the Cover Art Archive")
            }
            Schalter {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                an: wurzel.mitCover
                name: Sprache.t("Cover holen", "Fetch cover")
                onUmgeschaltet: neu => wurzel.mitCover = neu
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                height: 38
                text: Sprache.t("Andere Wahl", "Other choice")
                enabled: !ruf.laeuft
                onGedrueckt: wurzel.vorschau = null
            }
            Knopf {
                height: 38
                aktiv: true
                symbol: "save"
                text: Sprache.t("Übernehmen", "Apply")
                enabled: !ruf.laeuft
                onGedrueckt: wurzel.uebernehmen()
            }
        }
    }
}
