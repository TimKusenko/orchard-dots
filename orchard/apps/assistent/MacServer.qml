import QtQuick
import qs.dienste
import qs.bausteine

// Mac mit MLX-Server: Verbindung (Adresse oder dauerhafter SSH-Tunnel), Schlüssel, Zustand und welche Modelle
// der Assistent anbietet. Der Mac lädt ein Modell erst bei der ersten Frage und entlädt es nach Leerlauf;
// Orchard fragt den Zustand nur ab, solange diese Seite offen ist.
Flickable {
    id: wurzel

    required property Leitung leitung
    required property var entwurf
    signal gespeichert(string text)
    signal schliessen
    signal entfernen(var a)

    property string kennung: entwurf?.id ?? ""
    readonly property var a: leitung.anbieter.find(x => x.id === kennung) ?? entwurf ?? ({})
    property bool tunnelArt: (entwurf?.dienst ?? "") !== ""
    property var st: null // letzter Zustand: {modelle, geladen, zustand, warteschlange, status, tunnel}
    property string fehler: ""
    property bool gut: false
    property var angeboten: entwurf?.angeboten ?? []
    // Die Einrichtung merkt sich das Modell in den Einstellungen, die Seite hier zusätzlich beim Anbieter.
    property string standard: entwurf?.modell || Einstellungen.wert("assistent.modelle." + (entwurf?.id ?? ""), "")
    readonly property bool beschaeftigt: helfer.laeuft || pruefer.laeuft

    contentHeight: felder.implicitHeight + 24
    clip: true
    boundsBehavior: Flickable.StopAtBounds

    // ── Helfer: nacheinander, jeder Schritt nur nach dem Erfolg des vorigen ──
    function los(befehl, eingabe, dann) {
        fehler = "";
        helfer._zeilen = [];
        helfer._dann = dann ?? null;
        helfer.rufe(befehl, eingabe ?? "");
    }
    Ruf {
        id: helfer
        property var _zeilen: []
        property var _dann: null
        onZeile: o => _zeilen.push(o)
        onFertig: (code, meldung) => {
            const d = _dann;
            _dann = null;
            if (code === 0 && d)
                d(_zeilen);
            else if (code !== 0) {
                wurzel.gut = false;
                wurzel.fehler = meldung || Sprache.t("Das hat nicht geklappt.", "That did not work.");
            }
        }
    }
    Ruf {
        id: zustand
        onZeile: o => {
            if (o.mac) {
                wurzel.st = o.mac;
                wurzel.fehler = "";
            }
        }
        onFertig: (code, meldung) => {
            if (code !== 0) {
                wurzel.st = null;
                wurzel.fehler = meldung;
            }
        }
    }
    Ruf {
        id: merken // Haken und Standard sofort speichern, in Reihe
        reihe: true
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
            wurzel.leitung.ladeAnbieter();
        }
    }
    // Nur solange jemand hinsieht und die Verbindung steht; eine kurze Anfrage alle 15 Sekunden.
    Timer {
        interval: 15000
        repeat: true
        running: wurzel.visible && wurzel.kennung !== "" && wurzel.st !== null && !helfer.laeuft
        onTriggered: if (!zustand.laeuft)
            zustand.rufe(["orchard-ki", "mac", wurzel.kennung])
    }
    Component.onCompleted: if (kennung !== "")
        zustand.rufe(["orchard-ki", "mac", kennung])

    function daten() {
        const o = { id: kennung || undefined, art: "mac", name: name.text.trim() || "Mac", lokal: true, angeboten: angeboten, modell: standard };
        if (tunnelArt) {
            o.dienst = ssh.text.trim();
            o.dienstPort = parseInt(portHier.text) || 18080;
            o.fernPort = parseInt(portMac.text) || 8080;
        } else
            o.adresse = adresse.text.trim();
        return o;
    }
    // Mit Adresse erst Schritt für Schritt prüfen (nichts gespeichert, keine Frage gesendet), dann speichern.
    property var pruefung: []
    Ruf {
        id: pruefer
        property var _dann: null
        onZeile: o => {
            if (o.schritt)
                wurzel.pruefung = wurzel.pruefung.concat([o.schritt]);
            else if (o.pruefung) {
                const d = _dann;
                _dann = null;
                if (o.pruefung.ok && d)
                    d(o.pruefung);
                else if (!o.pruefung.ok)
                    wurzel.gut = false; // der Grund steht in der Prüfliste
            }
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
        }
    }
    function verbinde() {
        pruefung = [];
        if (tunnelArt)
            return speichere();
        fehler = "";
        pruefer._dann = p => {
            adresse.text = p.adresse;
            speichere();
        };
        pruefer.rufe(["orchard-ki", "pruefe"], JSON.stringify(Object.assign(daten(), { schluessel: schluessel.text.trim() })));
    }
    // Speichern, Schlüssel ablegen, Tunnel starten, dann den Zustand holen.
    function speichere() {
        const k = schluessel.text.trim();
        schluessel.text = "";
        los(["orchard-ki", "anbieter-setze"], JSON.stringify(daten()), z => {
            kennung = z[0].gespeichert;
            const pruefe = () => los(["orchard-ki", "mac", kennung], "", m => {
                st = m[0].mac;
                gut = true;
                fehler = Sprache.t("Verbunden. %1 Modelle auf dem Mac.", "Connected. %1 models on the Mac.").arg(st.modelle.length);
                if (standard === "" && st.modelle.length > 0)
                    setzeStandard(st.geladen[0] ?? st.modelle[0]);
                leitung.ladeAnbieter();
            });
            const tunnel = () => tunnelArt ? los(["orchard-ki", "mac-tunnel", kennung, "an"], "", pruefe) : pruefe();
            if (k !== "")
                los(["orchard-ki", "schluessel", kennung], k, tunnel);
            else
                tunnel();
        });
    }
    function speichereWahl() {
        if (kennung !== "")
            merken.rufe(["orchard-ki", "anbieter-setze"], JSON.stringify(Object.assign(daten(), { id: kennung })));
    }
    function schalteAngebot(m, an) {
        const alle = st?.modelle ?? [];
        // Leer heißt „alle“: Beim ersten Haken-Entfernen werden die übrigen ausdrücklich angeboten.
        let l = angeboten.length === 0 ? alle.slice() : angeboten.slice();
        l = an ? l.concat([m]) : l.filter(x => x !== m);
        angeboten = l.length === alle.length ? [] : Array.from(new Set(l));
        if (!an && standard === m)
            standard = angebotenListe()[0] ?? "";
        speichereWahl();
    }
    function angebotenListe() {
        return angeboten.length === 0 ? (st?.modelle ?? []) : angeboten;
    }
    function setzeStandard(m) {
        standard = m;
        if (angeboten.length > 0 && !angeboten.includes(m))
            angeboten = angeboten.concat([m]);
        if (kennung !== "")
            Einstellungen.setze("assistent.modelle." + kennung, m);
        speichereWahl();
    }

    Column {
        id: felder
        width: Math.min(560, wurzel.width)
        spacing: 8

        Hilfe {
            text: Sprache.t("Dein Mac rechnet, Orchard schickt nur die Fragen. Der Server lädt ein Modell erst, wenn du es benutzt, und gibt den Speicher nach einer Weile ohne Anfragen wieder frei.", "Your Mac does the work, Orchard only sends the questions. The server loads a model when you use it and frees the memory after a while without requests.")
        }
        Titel {
            text: Sprache.t("Name", "Name")
        }
        Suchfeld {
            id: name
            width: parent.width
            symbol: "label"
            hinweis: "Mac"
            text: wurzel.entwurf?.name ?? "Mac"
        }
        Titel {
            text: Sprache.t("Verbindung", "Connection")
        }
        Row {
            spacing: 8
            Knopf {
                symbol: "lan"
                text: Sprache.t("Adresse", "Address")
                aktiv: !wurzel.tunnelArt
                onGedrueckt: wurzel.tunnelArt = false
            }
            Knopf {
                symbol: "vpn_key"
                text: Sprache.t("SSH-Tunnel", "SSH tunnel")
                aktiv: wurzel.tunnelArt
                onGedrueckt: wurzel.tunnelArt = true
            }
        }
        Suchfeld {
            id: adresse
            width: parent.width
            visible: !wurzel.tunnelArt
            symbol: "link"
            hinweis: Sprache.t("z. B. 192.168.1.20 oder mein-mac:8080", "e.g. 192.168.1.20 or my-mac:8080")
            text: wurzel.entwurf?.dienst ? "" : (wurzel.entwurf?.adresse ?? "")
            onAngenommen: wurzel.verbinde()
        }
        Hilfe {
            visible: !wurzel.tunnelArt
            text: Sprache.t("Mit Tailscale reicht der Name des Mac im Tailnetz; der Schlüssel geht dann verschlüsselt durch Tailscale. Im Heimnetz ohne Tailscale bitte den SSH-Tunnel nehmen.", "With Tailscale the Mac's name in your tailnet is enough; the key then travels encrypted through Tailscale. On a home network without Tailscale please use the SSH tunnel.")
        }
        Suchfeld {
            id: ssh
            width: parent.width
            visible: wurzel.tunnelArt
            symbol: "vpn_key"
            hinweis: Sprache.t("Name aus deiner SSH-Konfiguration", "Name from your SSH configuration")
            text: wurzel.entwurf?.dienst ?? ""
            onAngenommen: wurzel.verbinde()
        }
        Row {
            visible: wurzel.tunnelArt
            spacing: 8
            width: parent.width
            Column {
                width: (parent.width - 8) / 2
                spacing: 4
                Schrift {
                    text: Sprache.t("Port auf diesem Computer", "Port on this computer")
                    leise: true
                    groesse: Optik.klein
                }
                Suchfeld {
                    id: portHier
                    width: parent.width
                    symbol: "lan"
                    hinweis: "18080"
                    text: String(wurzel.entwurf?.dienstPort ?? 18080)
                }
            }
            Column {
                width: (parent.width - 8) / 2
                spacing: 4
                Schrift {
                    text: Sprache.t("Port des Servers am Mac", "Server port on the Mac")
                    leise: true
                    groesse: Optik.klein
                }
                Suchfeld {
                    id: portMac
                    width: parent.width
                    symbol: "laptop"
                    hinweis: "8080"
                    text: String(wurzel.entwurf?.fernPort ?? 8080)
                }
            }
        }
        Hilfe {
            visible: wurzel.tunnelArt
            text: Sprache.t("Orchard hält den Tunnel als eigenen Dienst offen (ssh -N -L %1:127.0.0.1:%2 …). Die Anmeldung muss mit einem SSH-Schlüssel ohne Passwort klappen.", "Orchard keeps the tunnel open as its own service (ssh -N -L %1:127.0.0.1:%2 …). Signing in must work with an SSH key and no password.").arg(portHier.text || "18080").arg(portMac.text || "8080")
        }
        Item {
            width: parent.width
            height: 34
            visible: wurzel.tunnelArt && wurzel.kennung !== "" && (wurzel.a.dienst ?? "") !== ""
            Schrift {
                height: parent.height
                text: wurzel.a.tunnelAktiv ? Sprache.t("Tunnel ist offen", "Tunnel is open") : Sprache.t("Tunnel ist zu", "Tunnel is closed")
            }
            Schalter {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                name: Sprache.t("Tunnel", "Tunnel")
                an: wurzel.a.tunnelAktiv === true
                onUmgeschaltet: neu => wurzel.los(["orchard-ki", "mac-tunnel", wurzel.kennung, neu ? "an" : "aus"], "", () => {
                    wurzel.leitung.ladeAnbieter();
                    if (neu)
                        zustand.rufe(["orchard-ki", "mac", wurzel.kennung]);
                    else
                        wurzel.st = null;
                })
            }
        }
        Titel {
            text: wurzel.a.schluessel ? Sprache.t("Schlüssel (gespeichert)", "Key (stored)") : Sprache.t("Schlüssel", "Key")
        }
        Suchfeld {
            id: schluessel
            width: parent.width
            symbol: "key"
            geheim: true
            hinweis: wurzel.a.schluessel ? Sprache.t("Leer lassen, um ihn zu behalten", "Leave empty to keep it") : Sprache.t("Der Bearer-Schlüssel des Servers, wird verschlüsselt gespeichert", "The server's bearer key, stored encrypted")
            onAngenommen: wurzel.verbinde()
        }
        Row {
            topPadding: 4
            spacing: 8
            Knopf {
                aktiv: true
                symbol: "network_check"
                text: wurzel.beschaeftigt ? Sprache.t("Verbindet …", "Connecting …") : wurzel.kennung === "" ? Sprache.t("Verbinden", "Connect") : Sprache.t("Speichern und prüfen", "Save and test")
                enabled: !wurzel.beschaeftigt && (wurzel.tunnelArt ? ssh.text.trim() !== "" : adresse.text.trim() !== "")
                onGedrueckt: wurzel.verbinde()
            }
            Knopf {
                text: Sprache.t("Fertig", "Done")
                onGedrueckt: wurzel.schliessen()
            }
            Knopf {
                visible: wurzel.kennung !== ""
                text: Sprache.t("Entfernen", "Remove")
                onGedrueckt: wurzel.entfernen(wurzel.a)
            }
        }

        Pruefliste {
            width: parent.width
            schritte: wurzel.pruefung
            laeuft: pruefer.laeuft
        }
        // Meldung
        Rectangle {
            width: parent.width
            visible: wurzel.fehler !== ""
            height: visible ? meldung.implicitHeight + 20 : 0
            radius: 12
            color: Qt.alpha(wurzel.gut ? Optik.gut : Optik.warnung, 0.15)
            Schrift {
                id: meldung
                x: 14
                y: 10
                width: parent.width - 28
                text: wurzel.fehler
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
        }

        // Zustand des Servers
        Karte {
            width: parent.width
            height: 64
            visible: wurzel.st !== null
            Symbol {
                x: 16
                height: parent.height
                name: (wurzel.st?.geladen ?? []).length > 0 ? "memory" : "bedtime"
                groesse: 24
                color: (wurzel.st?.geladen ?? []).length > 0 ? Optik.akzent : Optik.leise
            }
            Column {
                x: 54
                width: parent.width - 70
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Schrift {
                    width: parent.width
                    font.weight: Font.DemiBold
                    text: !wurzel.st?.status ? Sprache.t("Verbunden", "Connected") : (wurzel.st.geladen ?? []).length > 0 ? Sprache.t("Geladen: ", "Loaded: ") + wurzel.st.geladen.join(", ") : Sprache.t("Leer – kein Modell im Speicher", "Idle – no model in memory")
                }
                Schrift {
                    width: parent.width
                    leise: true
                    groesse: Optik.klein
                    text: [!wurzel.st?.status ? Sprache.t("Der Server meldet nicht, was geladen ist.", "The server does not report what is loaded.") : "", wurzel.st?.zustand ? Sprache.t("Zustand: ", "State: ") + wurzel.st.zustand : "", (wurzel.st?.warteschlange ?? null) !== null ? Sprache.t("%1 in der Warteschlange", "%1 queued").arg(wurzel.st.warteschlange) : ""].filter(x => x !== "").join("  ·  ")
                }
            }
        }

        // Modelle
        Titel {
            visible: (wurzel.st?.modelle ?? []).length > 0
            text: Sprache.t("Modelle", "Models")
        }
        Hilfe {
            visible: (wurzel.st?.modelle ?? []).length > 0
            text: Sprache.t("Mit Haken bietet der Assistent das Modell zur Auswahl an. Der Punkt wählt das Standardmodell.", "Ticked models are offered in the assistant. The dot picks the default model.")
        }
        Repeater {
            model: wurzel.st?.modelle ?? []
            Karte {
                id: zeile
                required property string modelData
                readonly property bool an: wurzel.angebotenListe().includes(modelData)
                readonly property bool std: wurzel.standard === modelData
                width: felder.width
                height: 48
                Schalter {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    name: Sprache.t("Im Assistenten anbieten: ", "Offer in the assistant: ") + zeile.modelData
                    an: zeile.an
                    onUmgeschaltet: neu => wurzel.schalteAngebot(zeile.modelData, neu)
                }
                Schrift {
                    x: 74
                    width: parent.width - 74 - wahl.width - 20
                    height: parent.height
                    text: zeile.modelData + ((wurzel.st?.geladen ?? []).includes(zeile.modelData) ? Sprache.t("  ·  geladen", "  ·  loaded") : "")
                    opacity: zeile.an ? 1 : 0.6
                }
                Knopf {
                    id: wahl
                    anchors {
                        right: parent.right
                        rightMargin: 8
                        verticalCenter: parent.verticalCenter
                    }
                    flach: !zeile.std
                    aktiv: zeile.std
                    symbol: zeile.std ? "radio_button_checked" : "radio_button_unchecked"
                    text: zeile.std ? Sprache.t("Standard", "Default") : ""
                    Accessible.name: Sprache.t("Als Standard nehmen", "Use as default")
                    onGedrueckt: wurzel.setzeStandard(zeile.modelData)
                }
            }
        }
    }

    component Titel: Schrift {
        topPadding: 6
        font.weight: Font.DemiBold
    }
    component Hilfe: Schrift {
        width: parent.width
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        leise: true
        groesse: Optik.klein
    }
}
