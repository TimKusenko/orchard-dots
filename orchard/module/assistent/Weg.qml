import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.assistent

// Ein Weg zur Antwort: eigener Rechner, eigener Server, Cloud oder ein installiertes Programm.
Karte {
    id: wurzel

    property var a: ({})
    property var leitung
    property bool offen: false
    property bool gewaehlt: false
    readonly property string art: a.art ?? ""
    readonly property bool programm: art === "claude" || art === "codex"
    readonly property var alleModelle: leitung.modelle[a.id]
    readonly property var modelle: (alleModelle ?? []).filter(m => m.toLowerCase().includes(filter.text.trim().toLowerCase()))
    property string meldung: ""
    property bool gesucht: false
    signal um
    signal angelegt(string id)
    signal fertig

    height: kopf.height + (offen ? rumpf.implicitHeight + 14 : 0)
    clip: true
    beruehrt: !offen && maus.containsMouse
    border.width: gewaehlt ? 2 : Optik.glas ? 1 : 0
    border.color: gewaehlt ? Optik.akzent : Optik.kartenLinie
    Behavior on height {
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    function lade() {
        meldung = "";
        gesucht = true;
        leitung.ladeModelle(a.id);
    }
    function speichere() {
        meldung = "";
        const o = { art: programm ? art : "eigen", name: a.name };
        if (art !== "neu")
            o.id = a.id;
        if (programm) {
            const p = projekt.text.trim();
            o.ordner = p.startsWith("~") ? leitung.heim + p.slice(1) : p;
        } else {
            o.name = adresse.text.replace(/^https?:\/\//, "").split("/")[0];
            o.adresse = adresse.text.trim();
            o.lokal = meins.an;
        }
        anlegen.rufe(["orchard-ki", "anbieter-setze"], JSON.stringify(o));
    }
    Ruf {
        id: anlegen
        property string kennung: ""
        onZeile: o => kennung = o.gespeichert ?? ""
        onFertig: (code, text) => {
            if (code !== 0) {
                wurzel.meldung = text;
                return;
            }
            wurzel.leitung.ladeAnbieter();
            if (wurzel.programm) {
                wurzel.leitung.waehle(wurzel.a.id, "");
                wurzel.fertig();
            } else if (schluessel.text.trim() !== "") {
                setzen.kennung = kennung;
                setzen.rufe(["orchard-ki", "schluessel", kennung], schluessel.text.trim());
                schluessel.text = "";
            } else {
                wurzel._weiter(kennung);
            }
        }
    }
    Ruf {
        id: setzen
        property string kennung: ""
        onFertig: (code, text) => {
            if (code !== 0) {
                wurzel.meldung = text;
                return;
            }
            wurzel.leitung.ladeAnbieter();
            wurzel._weiter(kennung);
        }
    }
    Ruf {
        id: entfernen
        onFertig: (code, text) => {
            if (code !== 0)
                wurzel.meldung = text;
            wurzel.leitung.ladeAnbieter();
        }
    }
    function _weiter(id) {
        gesucht = true;
        leitung.ladeModelle(id);
        if (id !== a.id)
            angelegt(id);
    }

    Item {
        id: kopf
        width: parent.width
        height: 58
        Rectangle {
            id: scheibe
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: 34
            radius: 17
            color: wurzel.gewaehlt ? Optik.akzent : Optik.dunkel ? Optik.beruehrt : Qt.rgba(0, 0, 0, 0.07)
            Symbol {
                anchors.centerIn: parent
                name: wurzel.gewaehlt ? "check" : ({ ollama: "memory", eigen: "dns", neu: "add_link", openai: "cloud" })[wurzel.art] ?? "terminal"
                color: wurzel.gewaehlt ? Optik.aufAkzent : Optik.text
            }
        }
        Column {
            anchors {
                left: scheibe.right
                leftMargin: 11
                right: marke.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            spacing: 1
            Schrift {
                width: parent.width
                text: wurzel.a.name ?? ""
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                leise: true
                groesse: Optik.klein
                text: wurzel.gewaehlt && wurzel.leitung.modell !== "" ? wurzel.leitung.modell : ({
                        ollama: Sprache.t("Läuft auf diesem Computer, kostenlos", "Runs on this computer, free"),
                        neu: Sprache.t("MLX, llama.cpp, vLLM … im eigenen Netz", "MLX, llama.cpp, vLLM … on your network"),
                        eigen: wurzel.a.adresse ?? "",
                        openai: Sprache.t("Mit eigenem Schlüssel, kostet pro Frage", "With your own key, costs per question")
                    })[wurzel.art] ?? Sprache.t("Installiert. Liest nur in einem Projektordner", "Installed. Only reads in one project folder")
            }
        }
        Row {
            id: marke
            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            spacing: 6
            Plakette {
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.art !== "neu"
                lokal: wurzel.a.lokal === true
            }
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "expand_more"
                color: Optik.leise
                rotation: wurzel.offen ? 180 : 0
                Behavior on rotation {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: wurzel.a.name ?? ""
            Accessible.onPressAction: wurzel.um()
            Keys.onReturnPressed: wurzel.um()
            Keys.onSpacePressed: wurzel.um()
            onClicked: wurzel.um()
            Rectangle {
                anchors.fill: parent
                radius: wurzel.radius
                color: "transparent"
                visible: maus.activeFocus
                border.width: 2
                border.color: Optik.akzent
            }
        }
    }

    Column {
        id: rumpf
        y: kopf.height
        x: 14
        width: parent.width - 28
        visible: wurzel.offen
        spacing: 8

        // Eigener Server
        Suchfeld {
            id: adresse
            width: parent.width
            visible: wurzel.art === "neu"
            symbol: "link"
            text: "http://127.0.0.1:8080/v1"
            hinweis: Sprache.t("Adresse, endet meist auf /v1", "Address, usually ends in /v1")
            onAngenommen: wurzel.speichere()
        }
        Item {
            width: parent.width
            height: 30
            visible: wurzel.art === "neu"
            Schrift {
                width: parent.width - 60
                height: parent.height
                text: Sprache.t("Der Server gehört mir", "This server is mine")
            }
            Schalter {
                id: meins
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                name: Sprache.t("Der Server gehört mir", "This server is mine")
                an: true
                onUmgeschaltet: neu => an = neu
            }
        }
        // Schlüssel
        Suchfeld {
            id: schluessel
            width: parent.width
            visible: wurzel.art === "neu" || wurzel.art === "openai"
            symbol: "key"
            geheim: true
            hinweis: wurzel.a.schluessel ? Sprache.t("Schlüssel ist gespeichert", "Key is stored") : wurzel.art === "neu" ? Sprache.t("Schlüssel, falls nötig", "Key, if needed") : Sprache.t("Schlüssel einfügen (sk-…)", "Paste your key (sk-…)")
            onAngenommen: los.gedrueckt()
        }
        // Installiertes Programm
        Suchfeld {
            id: projekt
            width: parent.width
            visible: wurzel.programm
            symbol: "folder"
            text: wurzel.a.ordner ?? ""
            hinweis: Sprache.t("Projektordner, z. B. ~/Projekte/Garten", "Project folder, e.g. ~/Projects/Garden")
            onAngenommen: wurzel.speichere()
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            groesse: Optik.klein + 1
            text: wurzel.art === "ollama" && wurzel.alleModelle === undefined && !wurzel.gesucht ? Sprache.t("Sieht auf 127.0.0.1:11434 nach, ob Ollama läuft.", "Looks on 127.0.0.1:11434 to see whether Ollama is running.") : wurzel.art === "openai" ? Sprache.t("Wird verschlüsselt auf diesem Computer abgelegt. Deine Fragen gehen an OpenAI.", "Stored encrypted on this computer. Your questions go to OpenAI.") : ""
        }
        Knopf {
            id: los
            width: parent.width
            aktiv: wurzel.alleModelle === undefined
            enabled: !wurzel.leitung.modelleLaden && !anlegen.laeuft
            symbol: wurzel.leitung.modelleLaden ? "hourglass_top" : wurzel.programm ? "check" : "search"
            text: wurzel.leitung.modelleLaden ? Sprache.t("Sucht …", "Searching …") : wurzel.programm ? Sprache.t("Benutzen", "Use it") : wurzel.alleModelle !== undefined ? Sprache.t("Neu laden", "Reload") : wurzel.art === "ollama" ? Sprache.t("Ollama suchen", "Look for Ollama") : Sprache.t("Verbinden", "Connect")
            onGedrueckt: {
                if (wurzel.programm || wurzel.art === "neu")
                    wurzel.speichere();
                else if (schluessel.text.trim() !== "") {
                    setzen.kennung = wurzel.a.id;
                    setzen.rufe(["orchard-ki", "schluessel", wurzel.a.id], schluessel.text.trim());
                    schluessel.text = "";
                } else
                    wurzel.lade();
            }
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Optik.warnung
            text: wurzel.meldung !== "" ? wurzel.meldung : wurzel.gesucht && !wurzel.leitung.modelleLaden ? wurzel.leitung.modellFehler : ""
        }
        // Ollama fehlt: die zwei Befehle zum Kopieren
        Repeater {
            model: wurzel.art === "ollama" && wurzel.gesucht && !wurzel.leitung.modelleLaden && (wurzel.alleModelle ?? []).length === 0 ? [["sudo pacman -S ollama && sudo systemctl enable --now ollama", Sprache.t("Befehl zum Installieren kopieren", "Copy command to install")], ["ollama pull llama3.2:3b", Sprache.t("Befehl für ein kleines Modell kopieren (2 GB)", "Copy command for a small model (2 GB)")]] : []
            Knopf {
                id: befehl
                required property var modelData
                property bool kopiert: false
                width: rumpf.width
                symbol: kopiert ? "check" : "content_copy"
                text: modelData[1]
                onGedrueckt: {
                    Quickshell.clipboardText = modelData[0];
                    kopiert = true;
                }
            }
        }
        // Modelle zur Wahl
        Suchfeld {
            id: filter
            width: parent.width
            visible: (wurzel.alleModelle ?? []).length > 8
            hinweis: Sprache.t("Modell suchen", "Search models")
        }
        Flow {
            width: parent.width
            spacing: 6
            visible: wurzel.modelle.length > 0
            Repeater {
                model: wurzel.modelle.slice(0, 12)
                Knopf {
                    required property string modelData
                    implicitHeight: 30
                    radius: 15
                    text: modelData.length > 40 ? "…" + modelData.slice(-39) : modelData
                    Accessible.name: modelData
                    aktiv: wurzel.gewaehlt && wurzel.leitung.modell === modelData
                    onGedrueckt: {
                        wurzel.leitung.waehle(wurzel.a.id, modelData);
                        wurzel.fertig();
                    }
                }
            }
        }
        Knopf {
            anchors.right: parent.right
            visible: wurzel.art === "eigen" && !wurzel.gewaehlt
            flach: true
            symbol: "delete"
            property bool sicher: false
            text: sicher ? Sprache.t("Wirklich entfernen?", "Really remove?") : Sprache.t("Entfernen", "Remove")
            onGedrueckt: if (!sicher)
                sicher = true;
            else
                entfernen.rufe(["orchard-ki", "anbieter-loesche", wurzel.a.id])
        }
    }
}
