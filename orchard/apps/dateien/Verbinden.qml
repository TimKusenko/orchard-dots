import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad

// „Mit Server verbinden“ (Strg+K): Adresse, Anmeldung, merken. Das Passwort geht nur über stdin an
// orchard-verbinden und liegt danach in orchard-geheim. Gemerkte Server werden erst still versucht;
// das Blatt erscheint nur, wenn etwas fehlt oder schiefgeht – mit der Meldung, nie still.
Blatt {
    id: wurzel

    property string kennung: "" // gemerkter Server: Adresse steht fest
    property string meldung: ""
    property string braucht: "" // passwort | schluessel | paket
    property bool _still: false
    readonly property bool laeuft: ruf.laeuft
    readonly property bool geht: adresse.text.trim() !== "" && !laeuft
    signal verbunden(string pfad)

    titel: kennung !== "" ? Sprache.t("Anmelden", "Sign in") : Sprache.t("Mit Server verbinden", "Connect to server")
    breite: 480

    function _fuelle(o) {
        kennung = o?.id ?? "";
        adresse.text = o?.url ?? "";
        benutzer.text = o?.benutzer ?? "";
        passwort.text = "";
        merken.an = true;
        meldung = "";
        braucht = "";
    }
    function oeffne(o) {
        _fuelle(o);
        auf();
        (adresse.text === "" ? adresse : benutzer.text === "" ? benutzer : passwort).feld.forceActiveFocus();
    }
    function versuche(o) {
        _fuelle(o);
        _still = true;
        ruf.rufe(["orchard-verbinden", "verbinde", "-"], Pfad.json({ id: o.id }));
    }
    function los() {
        if (!geht)
            return;
        _still = false;
        meldung = "";
        braucht = "";
        const a = kennung !== "" ? { id: kennung } : { url: adresse.text.trim(), merken: merken.an };
        a.benutzer = benutzer.text.trim();
        if (passwort.text !== "")
            a.passwort = passwort.text;
        ruf.rufe(["orchard-verbinden", "verbinde", "-"], Pfad.json(a));
    }
    // ssh-Ziel aus der Adresse, für die Prüfung des Serverschlüssels im Terminal.
    function sshZiel() {
        const m = /^[a-z]+:\/\/([^\/]+)/i.exec(adresse.text.trim());
        if (!m)
            return [];
        const n = /^(.*?)(?::(\d+))?$/.exec(m[1]);
        const ziel = (benutzer.text.trim() !== "" && n[1].indexOf("@") < 0 ? benutzer.text.trim() + "@" : "") + n[1].replace(/^\[|\]$/g, "");
        return (n[2] ? ["-p", n[2]] : []).concat([ziel]);
    }

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.braucht)
                wurzel.braucht = o.braucht;
            if (o.ergebnis?.pfad) {
                passwort.text = "";
                wurzel.zu();
                wurzel.verbunden(o.ergebnis.pfad);
            }
        }
        onFertig: (code, m) => {
            if (code === 0)
                return;
            wurzel.meldung = m !== "" ? m : Sprache.t("Verbinden hat nicht geklappt.", "Connecting did not work.");
            if (wurzel._still) {
                // Gemerkt, aber es fehlt etwas: jetzt fragen, mit dem Grund.
                const m_ = wurzel.meldung, b = wurzel.braucht;
                wurzel.auf();
                wurzel.meldung = m_;
                wurzel.braucht = b;
            }
            if (wurzel.braucht === "passwort")
                passwort.feld.forceActiveFocus();
        }
    }

    Schrift {
        width: parent.width
        visible: wurzel.kennung === ""
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
        text: Sprache.t("Zum Beispiel smb://nas/fotos, sftp://rechner, davs://cloud.beispiel.de oder ftp://server", "For example smb://nas/photos, sftp://computer, davs://cloud.example.com or ftp://server")
    }
    Suchfeld {
        id: adresse
        width: parent.width
        symbol: "dns"
        hinweis: Sprache.t("Adresse des Servers", "Server address")
        enabled: wurzel.kennung === ""
        opacity: enabled ? 1 : 0.7
        loeschbar: enabled
        onAngenommen: benutzer.feld.forceActiveFocus()
    }
    Suchfeld {
        id: benutzer
        width: parent.width
        symbol: "person"
        hinweis: Sprache.t("Benutzer (leer: als Gast)", "User (empty: as guest)")
        onAngenommen: passwort.feld.forceActiveFocus()
    }
    Suchfeld {
        id: passwort
        width: parent.width
        symbol: "key"
        geheim: true
        hinweis: Sprache.t("Passwort", "Password")
        onAngenommen: wurzel.los()
    }
    Row {
        visible: wurzel.kennung === ""
        spacing: 10
        Schalter {
            id: merken
            anchors.verticalCenter: parent.verticalCenter
            name: Sprache.t("Server merken", "Remember server")
            onUmgeschaltet: neu => an = neu
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("In der Seitenleiste merken, Passwort sicher ablegen", "Remember in the sidebar, store the password safely")
            groesse: Optik.klein
        }
    }
    Schrift {
        width: parent.width
        visible: wurzel.meldung !== ""
        color: Optik.warnung
        wrapMode: Text.Wrap
        text: wurzel.meldung
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Knopf {
            visible: wurzel.braucht === "schluessel"
            symbol: "terminal"
            text: Sprache.t("Im Terminal prüfen", "Check in terminal")
            onGedrueckt: Quickshell.execDetached(["kitty", "--title", Sprache.t("Server prüfen", "Check server"), "--hold", "-e", "ssh"].concat(wurzel.sshZiel()))
        }
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: {
                ruf.abbrechen();
                passwort.text = "";
                wurzel.zu();
            }
        }
        Knopf {
            text: wurzel.laeuft ? Sprache.t("Verbinde …", "Connecting …") : Sprache.t("Verbinden", "Connect")
            aktiv: true
            enabled: wurzel.geht
            onGedrueckt: wurzel.los()
        }
    }
}
