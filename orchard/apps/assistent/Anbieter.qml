import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Anbieter verwalten, Ordner freigeben, Assistent ausschalten.
Item {
    id: wurzel

    required property Leitung leitung
    required property Rueckfrage rueckfrage
    property var entwurf: null // der gerade bearbeitete Anbieter
    property string meldung: ""
    property bool gut: false
    signal einrichten
    readonly property var ordner: Einstellungen.wert("assistent.ordner", [])

    function melde(text, erfolg) {
        meldung = text;
        gut = erfolg === true;
    }
    function bearbeite(a) {
        melde("");
        entwurf = JSON.parse(JSON.stringify(a));
    }

    Ruf {
        id: speichern
        property string schluessel: ""
        onZeile: o => {
            // Erst die Adresse, dann der Schlüssel: So gehört er immer zur gezeigten Adresse.
            if (o.gespeichert !== undefined && schluessel !== "") {
                setzen.rufe(["orchard-ki", "schluessel", o.gespeichert], schluessel);
                schluessel = "";
            } else if (o.schluesselGeloescht) {
                wurzel.melde(Sprache.t("Gespeichert. Die Adresse ist neu, darum wurde der alte Schlüssel gelöscht.", "Saved. The address is new, so the old key was removed."), true);
            }
        }
        onFertig: (code, text) => {
            schluessel = "";
            if (code !== 0) {
                wurzel.melde(text);
                return;
            }
            wurzel.entwurf = null;
            wurzel.leitung.ladeAnbieter();
        }
    }
    Ruf {
        id: setzen
        onFertig: (code, text) => {
            wurzel.melde(code !== 0 ? text : Sprache.t("Schlüssel verschlüsselt gespeichert.", "Key stored encrypted."), code === 0);
            wurzel.leitung.ladeAnbieter();
        }
    }
    Ruf {
        id: pruefen
        onZeile: o => wurzel.melde(Sprache.t("Verbindung steht, %1 Modelle gefunden.", "Connected, %1 models found.").arg(o.modelle.length), true)
        onFertig: (code, text) => {
            if (code !== 0)
                wurzel.melde(text);
        }
    }
    Timer {
        id: nachladen // die Einstellung wird mit kurzer Verzögerung geschrieben
        interval: 500
        onTriggered: wurzel.leitung.ladeAnbieter()
    }

    Schrift {
        // Übersicht: der Titel steht in der Werkzeugleiste; beim Bearbeiten steht hier der Anbieter.
        id: kopf
        x: 24
        y: 0
        height: wurzel.entwurf === null ? 40 : implicitHeight // in der Übersicht Platz für „Neu einrichten“
        visible: wurzel.entwurf !== null
        text: wurzel.entwurf === null ? Sprache.t("Anbieter und Rechte", "Providers and permissions") : wurzel.entwurf.id ? wurzel.entwurf.name : Sprache.t("Eigener Server", "Your own server")
        groesse: Optik.gross + 9
        font.weight: Font.Bold
    }
    Knopf {
        anchors {
            right: parent.right
            rightMargin: 24
            top: parent.top
        }
        visible: wurzel.entwurf === null
        aktiv: true
        symbol: "auto_awesome"
        text: Sprache.t("Neu einrichten", "Set up again")
        onGedrueckt: wurzel.einrichten()
    }
    Rectangle {
        id: hinweis
        anchors {
            top: kopf.bottom
            topMargin: wurzel.meldung !== "" ? 14 : 0
            left: parent.left
            right: parent.right
            leftMargin: 24
            rightMargin: 24
        }
        visible: wurzel.meldung !== ""
        height: wurzel.meldung !== "" ? satz.implicitHeight + 20 : 0
        radius: 12
        color: Qt.alpha(wurzel.gut ? Optik.gut : Optik.warnung, 0.15)
        Schrift {
            id: satz
            x: 14
            y: 10
            width: parent.width - 28
            text: wurzel.meldung
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }

    ListView {
        id: liste
        anchors {
            top: hinweis.bottom
            topMargin: 16
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 24
        }
        visible: wurzel.entwurf === null
        spacing: 8
        clip: true
        bottomMargin: 20
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.leitung.anbieter
        delegate: Karte {
            id: karte
            required property var modelData
            readonly property bool programm: modelData.art === "claude" || modelData.art === "codex"
            width: ListView.view.width
            height: 58
            Symbol {
                x: 14
                height: parent.height
                name: karte.programm ? "terminal" : karte.modelData.art === "eigen" ? "dns" : karte.modelData.art === "mac" ? "laptop" : "memory"
                groesse: 22
            }
            Column {
                x: 48
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 48 - knoepfe.width - 24
                spacing: 2
                Row {
                    spacing: 8
                    Schrift {
                        text: karte.modelData.name
                        font.weight: Font.DemiBold
                    }
                    Plakette {
                        lokal: karte.modelData.lokal
                    }
                }
                Schrift {
                    width: parent.width
                    leise: true
                    groesse: Optik.klein
                    text: karte.programm ? (!karte.modelData.vorhanden ? Sprache.t("Nicht installiert", "Not installed") : karte.modelData.ordner ? Sprache.t("Nur lesen in ", "Read only in ") + karte.modelData.ordner : Sprache.t("Projektordner fehlt", "Project folder missing")) : (karte.modelData.dienst ? Sprache.t("SSH-Tunnel zu ", "SSH tunnel to ") + karte.modelData.dienst + (karte.modelData.tunnelAktiv ? Sprache.t(" (offen)", " (open)") : Sprache.t(" (zu)", " (closed)")) : karte.modelData.adresse) + (karte.modelData.tunnel ? Sprache.t("  ·  über SSH ", "  ·  via SSH ") + karte.modelData.tunnel : "") + (karte.modelData.angeboten ? Sprache.t("  ·  %1 Modelle angeboten", "  ·  %1 models offered").arg(karte.modelData.angeboten.length) : "") + (karte.modelData.schluessel ? Sprache.t("  ·  Schlüssel gespeichert", "  ·  key stored") : "")
                }
            }
            Row {
                id: knoepfe
                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6
                Knopf {
                    visible: !karte.programm
                    symbol: liste.width < 330 ? "network_check" : ""
                    text: liste.width < 330 ? "" : Sprache.t("Prüfen", "Test")
                    Accessible.name: Sprache.t("Verbindung prüfen", "Test connection")
                    onGedrueckt: {
                        wurzel.melde("");
                        pruefen.rufe(["orchard-ki", "modelle", karte.modelData.id]);
                    }
                }
                Knopf {
                    symbol: "edit"
                    Accessible.name: Sprache.t("Bearbeiten", "Edit")
                    onGedrueckt: wurzel.bearbeite(karte.modelData)
                }
            }
        }
        footer: Column {
            width: liste.width
            topPadding: 12
            spacing: 10
            Flow {
                width: parent.width
                spacing: 8
                Knopf {
                    symbol: "add"
                    text: Sprache.t("Eigenen Server hinzufügen", "Add your own server")
                    onGedrueckt: wurzel.bearbeite({ name: "", art: "eigen", adresse: "http://127.0.0.1:8080/v1", lokal: true })
                }
                Knopf {
                    symbol: "laptop"
                    text: Sprache.t("Mac mit MLX verbinden", "Connect a Mac with MLX")
                    visible: !wurzel.leitung.anbieter.some(a => a.art === "mac")
                    onGedrueckt: wurzel.bearbeite({ name: "Mac", art: "mac", lokal: true })
                }
            }
            Item {
                width: 1
                height: 8
            }
            Schrift {
                text: Sprache.t("Freigegebene Ordner", "Shared folders")
                groesse: Optik.gross + 4
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                leise: true
                text: Sprache.t("Nur hier darf der Agent lesen und, jedes Mal mit deiner Zustimmung, schreiben. Schlüssel, Browserprofile und Dateien wie .env bleiben immer gesperrt.", "Only here may the agent read and, with your consent each time, write. Keys, browser profiles and files such as .env always stay blocked.")
            }
            Repeater {
                model: wurzel.ordner
                Karte {
                    id: frei
                    required property string modelData
                    required property int index
                    readonly property bool gilt: wurzel.leitung.freigaben.includes(modelData)
                    width: liste.width
                    height: 42
                    Symbol {
                        x: 14
                        height: parent.height
                        name: frei.gilt ? "folder_open" : "folder_off"
                        color: frei.gilt ? Optik.text : Optik.warnung
                    }
                    Schrift {
                        x: 46
                        width: parent.width - 100
                        height: parent.height
                        text: frei.modelData + (frei.gilt ? "" : Sprache.t("  (fehlt oder gesperrt)", "  (missing or blocked)"))
                    }
                    Knopf {
                        anchors {
                            right: parent.right
                            rightMargin: 6
                            verticalCenter: parent.verticalCenter
                        }
                        flach: true
                        symbol: "close"
                        Accessible.name: Sprache.t("Freigabe entfernen", "Stop sharing")
                        onGedrueckt: {
                            Einstellungen.setze("assistent.ordner", wurzel.ordner.filter((_, i) => i !== frei.index));
                            nachladen.restart();
                        }
                    }
                }
            }
            // Ordner freigeben: echter Ordner-Dialog; eingetippte Pfade, die es nicht gibt, werden abgelehnt.
            Ordnerwahl {
                width: Math.min(liste.width, 460)
                titel: Sprache.t("Ordner freigeben", "Share a folder")
                pfad: ""
                leerText: Sprache.t("Weiteren Ordner freigeben …", "Share another folder …")
                onGewaehlt: p => {
                    if (p === "/" || p === "~") {
                        wurzel.melde(Sprache.t("Bitte einen Unterordner wählen, nicht den ganzen persönlichen Ordner.", "Please choose a subfolder, not your whole home folder."));
                        return;
                    }
                    wurzel.melde("");
                    if (!wurzel.ordner.includes(p))
                        Einstellungen.setze("assistent.ordner", wurzel.ordner.concat([p]));
                    nachladen.restart();
                }
            }
            Item {
                width: 1
                height: 8
            }
            Knopf {
                symbol: "power_settings_new"
                text: Sprache.t("Assistent ausschalten", "Turn the assistant off")
                onGedrueckt: {
                    wurzel.leitung.stopp();
                    Einstellungen.setze("assistent.an", false);
                }
            }
        }
    }

    Loader {
        anchors {
            top: hinweis.bottom
            topMargin: 16
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 24
        }
        active: wurzel.entwurf !== null && wurzel.entwurf.art !== "mac"
        sourceComponent: Flickable {
            id: formular
            readonly property var e: wurzel.entwurf ?? ({})
            readonly property bool programm: e.art === "claude" || e.art === "codex"
            contentHeight: felder.implicitHeight + 20
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            function fertig() {
                wurzel.melde("");
                const neu = { id: e.id, art: e.art, name: name.text };
                if (programm) {
                    neu.ordner = projekt.text.trim();
                } else if (e.art !== "openai") {
                    neu.adresse = adresse.text.trim();
                    neu.tunnel = tunnel.text.trim();
                    neu.lokal = lokal.an;
                }
                if (neu.ordner?.startsWith("~"))
                    neu.ordner = wurzel.leitung.heim + neu.ordner.slice(1);
                speichern.schluessel = programm ? "" : schluessel.text.trim();
                schluessel.text = "";
                speichern.rufe(["orchard-ki", "anbieter-setze"], JSON.stringify(neu));
            }
            Column {
                id: felder
                width: Math.min(560, formular.width)
                spacing: 8
                Titel {
                    text: Sprache.t("Name", "Name")
                }
                Suchfeld {
                    id: name
                    width: parent.width
                    symbol: "label"
                    hinweis: Sprache.t("z. B. Mein Server", "e.g. My server")
                    text: formular.e.name ?? ""
                    onAngenommen: formular.fertig()
                }
                Titel {
                    visible: !formular.programm
                    text: Sprache.t("Adresse", "Address")
                }
                Suchfeld {
                    id: adresse
                    width: parent.width
                    visible: !formular.programm
                    enabled: formular.e.art !== "openai"
                    opacity: enabled ? 1 : 0.6
                    symbol: "link"
                    hinweis: "http://127.0.0.1:8080/v1"
                    text: formular.e.adresse ?? ""
                    onAngenommen: formular.fertig()
                }
                Titel {
                    visible: tunnel.visible
                    text: Sprache.t("SSH-Tunnel (optional)", "SSH tunnel (optional)")
                }
                Suchfeld {
                    id: tunnel
                    width: parent.width
                    visible: formular.e.art === "eigen"
                    symbol: "vpn_key"
                    hinweis: Sprache.t("Name aus deiner SSH-Konfiguration", "Name from your SSH configuration")
                    text: formular.e.tunnel ?? ""
                    onAngenommen: formular.fertig()
                }
                Hilfe {
                    visible: tunnel.visible
                    text: Sprache.t("Mit Tunnel gilt die Adresse vom anderen Rechner aus gesehen, meist 127.0.0.1. Die Anmeldung muss ohne Passwort klappen.", "With a tunnel the address is seen from the other computer, usually 127.0.0.1. Signing in must work without a password.")
                }
                Item {
                    width: parent.width
                    height: 34
                    visible: formular.e.art === "ollama" || formular.e.art === "eigen"
                    Schrift {
                        height: parent.height
                        text: Sprache.t("Gehört mir (Lokal)", "Belongs to me (local)")
                    }
                    Schalter {
                        id: lokal
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        name: Sprache.t("Gehört mir (Lokal)", "Belongs to me (local)")
                        Component.onCompleted: an = formular.e.lokal === true
                        onUmgeschaltet: neu => an = neu
                    }
                }
                Hilfe {
                    visible: formular.e.art === "ollama" || formular.e.art === "eigen"
                    text: Sprache.t("Nur einschalten, wenn der Server dir gehört. Vertrauliche Gespräche gehen ausschließlich an lokale Anbieter.", "Only turn this on if the server is yours. Confidential conversations only go to local providers.")
                }
                Titel {
                    visible: !formular.programm
                    text: formular.e.schluessel ? Sprache.t("Schlüssel (gespeichert)", "Key (stored)") : formular.e.art === "openai" ? Sprache.t("Schlüssel", "Key") : Sprache.t("Schlüssel (falls nötig)", "Key (if needed)")
                }
                Suchfeld {
                    id: schluessel
                    width: parent.width
                    visible: !formular.programm
                    symbol: "key"
                    geheim: true
                    hinweis: formular.e.schluessel ? Sprache.t("Leer lassen, um ihn zu behalten", "Leave empty to keep it") : Sprache.t("Wird verschlüsselt gespeichert", "Is stored encrypted")
                    onAngenommen: formular.fertig()
                }
                Titel {
                    visible: formular.programm
                    text: Sprache.t("Projektordner", "Project folder")
                }
                Suchfeld {
                    id: projekt
                    width: parent.width
                    visible: formular.programm
                    symbol: "folder"
                    hinweis: "~/Projekte/beispiel"
                    text: formular.e.ordner ?? ""
                    onAngenommen: formular.fertig()
                }
                Hilfe {
                    visible: formular.programm
                    text: Sprache.t("Hier im Fenster darf das Programm in diesem Ordner nur lesen und sieht sonst nichts aus deinem persönlichen Ordner. Was es liest, geht an seinen Cloud-Anbieter. „Im Terminal weiterarbeiten“ startet es ganz normal.", "Inside this window the program may only read in this folder and sees nothing else from your home folder. What it reads goes to its cloud provider. “Continue in terminal” starts it normally.")
                }
                Item {
                    width: 1
                    height: 6
                }
                Row {
                    spacing: 8
                    Knopf {
                        text: Sprache.t("Speichern", "Save")
                        aktiv: true
                        enabled: name.text.trim() !== "" && !speichern.laeuft
                        onGedrueckt: formular.fertig()
                    }
                    Knopf {
                        text: Sprache.t("Abbrechen", "Cancel")
                        onGedrueckt: {
                            wurzel.melde("");
                            wurzel.entwurf = null;
                        }
                    }
                    Knopf {
                        visible: formular.e.schluessel === true
                        text: Sprache.t("Schlüssel löschen", "Delete key")
                        onGedrueckt: wurzel.rueckfrage.frage(Sprache.t("Schlüssel löschen?", "Delete key?"), formular.e.name, Sprache.t("Löschen", "Delete"), true, () => {
                            speichern.rufe(["orchard-ki", "schluessel-loesche", formular.e.id]);
                        })
                    }
                    Knopf {
                        visible: formular.e.art === "eigen" && formular.e.id !== undefined
                        text: Sprache.t("Entfernen", "Remove")
                        onGedrueckt: wurzel.rueckfrage.frage(Sprache.t("Anbieter entfernen?", "Remove provider?"), formular.e.name + "\n" + Sprache.t("Der gespeicherte Schlüssel wird auch gelöscht.", "The stored key is deleted as well."), Sprache.t("Entfernen", "Remove"), true, () => {
                            speichern.rufe(["orchard-ki", "anbieter-loesche", formular.e.id]);
                        })
                    }
                }
            }
        }
    }

    Loader {
        anchors {
            top: hinweis.bottom
            topMargin: 16
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 24
        }
        active: wurzel.entwurf !== null && wurzel.entwurf.art === "mac"
        sourceComponent: MacServer {
            leitung: wurzel.leitung
            entwurf: wurzel.entwurf
            onSchliessen: {
                wurzel.melde("");
                wurzel.entwurf = null;
                wurzel.leitung.ladeAnbieter();
            }
            onEntfernen: a => wurzel.rueckfrage.frage(Sprache.t("Mac entfernen?", "Remove the Mac?"), a.name + "\n" + Sprache.t("Der gespeicherte Schlüssel wird auch gelöscht, ein Tunnel geschlossen.", "The stored key is deleted as well, a tunnel is closed."), Sprache.t("Entfernen", "Remove"), true, () => {
                speichern.rufe(["orchard-ki", "anbieter-loesche", a.id]);
            })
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
