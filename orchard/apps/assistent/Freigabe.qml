import QtQuick
import qs.dienste
import qs.bausteine

// Rückfrage des Assistenten. Zeigt genau das, was ausgeführt wird, immer nur für dieses eine Mal.
// Der Fokus liegt auf „Nein", und „Erlauben" reagiert erst nach einem Moment: Wer gerade tippt, erlaubt nichts aus Versehen.
FocusScope {
    id: wurzel

    required property Leitung leitung
    readonly property var f: leitung.frage
    readonly property string art: f?.werkzeug ?? ""
    readonly property bool cloud: f?.grund === "cloud"
    property bool scharf: false
    property bool gesehen: false // bis unten angesehen
    property real rundung: 0 // Ecken des Schleiers, wenn die Rückfrage in einer runden Fläche liegt

    function antworte(ja) {
        if (f !== null && (!ja || (scharf && gesehen)))
            leitung.antworte(f.id, ja);
    }

    function pruefe() {
        if (scharf && rolle.atYEnd && (diff.count === 0 || diff.atYEnd))
            gesehen = true;
    }
    // Mit den Pfeiltasten: erst durch den Unterschied, dann weiter nach unten.
    function rolleUm(weg) {
        const l = diff.count > 0 && (weg > 0 ? !diff.atYEnd : !diff.atYBeginning) ? diff : rolle;
        l.contentY = Math.max(l.originY, Math.min(l.originY + Math.max(0, l.contentHeight - l.height), l.contentY + weg));
    }

    anchors.fill: parent
    visible: f !== null
    z: 120
    onFChanged: {
        scharf = false;
        gesehen = false;
        if (f !== null) {
            rolle.contentY = 0;
            bereit.restart();
            nein.forceActiveFocus();
        }
    }
    Keys.onEscapePressed: antworte(false)
    Keys.onDownPressed: rolleUm(60)
    Keys.onUpPressed: rolleUm(-60)

    Timer {
        id: bereit
        interval: 900
        onTriggered: {
            wurzel.scharf = true;
            wurzel.pruefe();
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: wurzel.rundung
        color: Qt.rgba(0, 0, 0, 0.5)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(680, parent.width - 40)
        height: Math.min(parent.height - 40, kopf.height + inhalt.implicitHeight + fuss.height + 76)
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Column {
            id: kopf
            x: 22
            y: 22
            width: parent.width - 44
            spacing: 6
            Row {
                spacing: 10
                Symbol {
                    name: wurzel.cloud ? "cloud_upload" : "front_hand"
                    groesse: 26
                    color: wurzel.cloud ? Optik.warnung : Optik.akzent
                }
                Schrift {
                    width: kopf.width - 40
                    wrapMode: Text.Wrap
                    groesse: Optik.gross + 4
                    font.weight: Font.Bold
                    text: ({
                            befehl_ausfuehren: Sprache.t("Diesen Befehl ausführen?", "Run this command?"),
                            datei_schreiben: wurzel.f?.neu ? Sprache.t("Diese Datei anlegen?", "Create this file?") : Sprache.t("Diese Datei ändern?", "Change this file?"),
                            programm_oeffnen: Sprache.t("Dieses Programm öffnen?", "Open this app?"),
                            erinnerung: Sprache.t("Diese Erinnerung anlegen?", "Create this reminder?"),
                            datei_lesen: Sprache.t("Diese Datei an die Cloud senden?", "Send this file to the cloud?"),
                            ordner_liste: Sprache.t("Diese Dateinamen an die Cloud senden?", "Send these file names to the cloud?"),
                            protokoll_lesen: Sprache.t("Das System-Protokoll an die Cloud senden?", "Send the system journal to the cloud?"),
                            infrastruktur_zustand: Sprache.t("Den Zustand deiner Geräte an die Cloud senden?", "Send the state of your devices to the cloud?"),
                            dateien_suchen: Sprache.t("Suchergebnisse an die Cloud senden?", "Send search results to the cloud?"),
                            einstellungen_suchen: Sprache.t("Deine Einstellungen an die Cloud senden?", "Send your settings to the cloud?"),
                            einstellung_aendern: Sprache.t("Diese Einstellung ändern?", "Change this setting?"),
                            timer: Sprache.t("Diesen Timer stellen?", "Set this timer?"),
                            befehl_vorschlagen: Sprache.t("Im Terminal vorschlagen?", "Suggest in the terminal?"),
                            wlan: Sprache.t("WLAN schalten?", "Switch Wi-Fi?"),
                            bluetooth: Sprache.t("Bluetooth schalten?", "Switch Bluetooth?"),
                            termin_anlegen: Sprache.t("Diesen Termin eintragen?", "Add this event?"),
                            erinnerung_anlegen: Sprache.t("Diese Erinnerung anlegen?", "Add this reminder?"),
                            notiz_anlegen: Sprache.t("Diese Notiz anlegen?", "Create this note?"),
                            fenster_schliessen: Sprache.t("Dieses Fenster schließen?", "Close this window?"),
                            termine: Sprache.t("Deine Termine an die Cloud senden?", "Send your events to the cloud?"),
                            notizen_suchen: Sprache.t("Treffer aus deinen Notizen an die Cloud senden?", "Send matches from your notes to the cloud?"),
                            fenster_liste: Sprache.t("Titel deiner Fenster an die Cloud senden?", "Send your window titles to the cloud?"),
                            verlauf_senden: Sprache.t("Dieses Gespräch an die Cloud senden?", "Send this conversation to the cloud?")
                        })[wurzel.art] ?? Werkzeuge.name(wurzel.art) + "?"
                }
            }
            Schrift {
                width: parent.width
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                leise: true
                text: wurzel.art === "verlauf_senden" ? Sprache.t("Bisher blieb es lokal. Es enthält %1 Nachrichten und geht als Ganzes an %2.", "So far it stayed local. It contains %1 messages and goes to %2 as a whole.").arg(wurzel.f?.anzahl ?? 0).arg(wurzel.f?.name ?? "") : wurzel.cloud ? Sprache.t("Der Inhalt verlässt dein Gerät und geht an ", "The content leaves your device and goes to ") + (wurzel.leitung.wahl?.name ?? "") + "." : Sprache.t("Der Assistent möchte das tun. Deine Antwort gilt nur für dieses eine Mal.", "The assistant wants to do this. Your answer only counts this once.") + (wurzel.art === "befehl_ausfuehren" && !wurzel.leitung.lokal ? Sprache.t(" Die Ausgabe geht an die Cloud: ", " The output goes to the cloud: ") + (wurzel.leitung.wahl?.name ?? "") + "." : "")
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                wrapMode: Text.Wrap
                elide: Text.ElideNone
                color: Optik.warnung
                text: wurzel.f?.root === true ? Sprache.t("Dieser Befehl läuft mit Administratorrechten. Im Terminal fragt er nach deinem Passwort.", "This command runs with administrator rights. It asks for your password in the terminal.") : wurzel.art === "befehl_vorschlagen" ? Sprache.t("Ausgeführt wird erst, wenn du im Terminal Enter drückst.", "It only runs when you press Enter in the terminal.") : wurzel.f?.versteckt === true ? Sprache.t("Versteckte Datei: Sie kann beeinflussen, was beim Anmelden oder in Programmen passiert.", "Hidden file: it can affect what happens at login or inside apps.") : wurzel.f?.schirm === false ? Sprache.t("Ohne bubblewrap kann dieser Befehl auch private Ordner lesen: sudo pacman -S bubblewrap", "Without bubblewrap this command can also read private folders: sudo pacman -S bubblewrap") : wurzel.f?.ausserhalb === true ? Sprache.t("Der Befehl reicht über deine freigegebenen Ordner hinaus. Seine Ausgabe geht an ", "The command reaches beyond your shared folders. Its output goes to ") + (wurzel.leitung.wahl?.name ?? "") + "." : ""
            }
        }
        Flickable {
            id: rolle
            anchors {
                top: kopf.bottom
                topMargin: 14
                bottom: fuss.top
                bottomMargin: 16
                left: parent.left
                right: parent.right
                leftMargin: 22
                rightMargin: 22
            }
            contentHeight: inhalt.implicitHeight
            clip: true
            onAtYEndChanged: wurzel.pruefe()
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: inhalt
                width: rolle.width
                spacing: 8

                // Befehl: jedes Argument in eigener Zeile, damit nichts verschwimmt
                Repeater {
                    model: wurzel.f?.argumente ?? []
                    Rectangle {
                        id: zeile
                        required property string modelData
                        required property int index
                        width: inhalt.width
                        height: wert.implicitHeight + 12
                        radius: 8
                        color: index === 0 ? Qt.alpha(Optik.akzent, 0.2) : Optik.erhoben
                        Schrift {
                            x: 10
                            height: parent.height
                            text: zeile.index === 0 ? "›" : zeile.index
                            leise: true
                            groesse: Optik.klein
                        }
                        Mono {
                            id: wert
                            x: 36
                            y: 6
                            width: parent.width - 46
                            text: zeile.modelData === "" ? Sprache.t("(leer)", "(empty)") : zeile.modelData
                        }
                    }
                }
                Feld {
                    de: "Befehl"
                    en: "Command"
                    wert: wurzel.f?.befehlszeile ?? ""
                }
                Feld {
                    de: "Einstellung"
                    en: "Setting"
                    wert: wurzel.f?.einstellung ?? ""
                }
                Feld {
                    de: "Bisher"
                    en: "Before"
                    wert: wurzel.f?.alt ?? ""
                }
                Feld {
                    de: "Neu"
                    en: "New"
                    wert: wurzel.f?.neu !== undefined && typeof wurzel.f.neu === "string" ? wurzel.f.neu : ""
                }
                Feld {
                    de: "Suche"
                    en: "Search"
                    wert: wurzel.f?.suche ?? ""
                }
                Feld {
                    de: "Dauer"
                    en: "Duration"
                    wert: wurzel.f?.minuten ? Sprache.t("%1 Minuten", "%1 minutes").arg(wurzel.f.minuten) : ""
                }
                Feld {
                    de: "Programm"
                    en: "Program"
                    wert: wurzel.f?.programm ?? ""
                }
                Feld {
                    de: "Name"
                    en: "Name"
                    wert: wurzel.art === "programm_oeffnen" ? wurzel.f?.name ?? "" : ""
                }
                Feld {
                    de: "Startet"
                    en: "Runs"
                    wert: wurzel.f?.befehl ?? ""
                }
                Feld {
                    de: "Im Ordner"
                    en: "In folder"
                    wert: wurzel.f?.ordner ?? ""
                }
                Feld {
                    de: "Höchstens"
                    en: "At most"
                    wert: wurzel.f?.zeitlimit ? wurzel.f.zeitlimit + " s" : ""
                }
                Feld {
                    de: "Datei"
                    en: "Path"
                    wert: wurzel.f?.pfad ?? ""
                }
                Feld {
                    de: "Dienst"
                    en: "Service"
                    wert: wurzel.f?.einheit ?? ""
                }
                Feld {
                    de: "Zeilen"
                    en: "Lines"
                    wert: wurzel.f?.zeilen ? String(wurzel.f.zeilen) : ""
                }
                Feld {
                    de: "Text"
                    en: "Text"
                    wert: wurzel.f?.text ?? ""
                }
                Feld {
                    de: "Wann"
                    en: "When"
                    wert: wurzel.f?.zeit ? new Date(wurzel.f.zeit * 1000).toLocaleString(Sprache.gebiet, "dddd, d. MMMM, HH:mm") : wurzel.f?.wann ?? ""
                }
                Feld {
                    de: "Ort"
                    en: "Place"
                    wert: wurzel.f?.ort ?? ""
                }
                Feld {
                    de: "Inhalt"
                    en: "Content"
                    wert: wurzel.f?.inhalt ?? ""
                }
                Feld {
                    de: "Achtung"
                    en: "Note"
                    wert: wurzel.f?.hinweis ?? ""
                }
                Schrift {
                    visible: diff.count > 0
                    leise: true
                    groesse: Optik.klein
                    text: "+" + (wurzel.f?.diff ?? []).filter(z => z.startsWith("+")).length + "  −" + (wurzel.f?.diff ?? []).filter(z => z.startsWith("-")).length + (wurzel.f?.neu === false ? Sprache.t("  ·  Die alte Fassung wird daneben gesichert.", "  ·  The old version is kept next to it.") : "")
                }
                // Unterschied: Zeilen nur bauen, wenn man sie sieht
                ListView {
                    id: diff
                    width: parent.width
                    height: visible ? Math.min(contentHeight, 300) : 0
                    visible: count > 0
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    model: wurzel.f?.diff ?? []
                    onAtYEndChanged: wurzel.pruefe()
                    delegate: Rectangle {
                        id: stelle
                        required property string modelData
                        readonly property string zeichen: modelData.charAt(0)
                        width: ListView.view.width
                        height: satz.implicitHeight + 4
                        color: zeichen === "+" ? Qt.alpha(Optik.gut, 0.18) : zeichen === "-" ? Qt.alpha(Optik.warnung, 0.18) : "transparent"
                        Mono {
                            id: satz
                            x: 8
                            y: 2
                            width: parent.width - 16
                            text: stelle.modelData
                            leise: stelle.zeichen === "@"
                        }
                    }
                }
            }
        }
        Item {
            id: fuss
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 22
            }
            readonly property bool schmal: width < 480 // dann Hinweis, Antwort und Stopp untereinander
            height: schmal ? 102 : 34
            Knopf {
                y: fuss.schmal ? 68 : 0
                text: Sprache.t("Alles stoppen", "Stop everything")
                symbol: "stop"
                flach: true
                onGedrueckt: wurzel.leitung.stopp()
                KeyNavigation.tab: nein
            }
            Schrift {
                anchors {
                    right: parent.right
                    rightMargin: fuss.schmal ? 0 : antworten.width + 12
                }
                height: fuss.schmal ? 20 : 34
                visible: wurzel.scharf && !wurzel.gesehen
                text: Sprache.t("Erst ganz ansehen ↓", "Scroll to the end ↓")
                leise: true
            }
            Row {
                id: antworten
                y: fuss.schmal ? 26 : 0
                anchors.right: parent.right
                spacing: 8
                Knopf {
                    id: nein
                    text: Sprache.t("Nein", "No")
                    onGedrueckt: wurzel.antworte(false)
                    KeyNavigation.tab: ja
                }
                Knopf {
                    id: ja
                    text: wurzel.cloud ? Sprache.t("Einmal senden", "Send once") : Sprache.t("Einmal erlauben", "Allow once")
                    aktiv: true
                    enabled: wurzel.scharf && wurzel.gesehen
                    onGedrueckt: wurzel.antworte(true)
                }
            }
        }
    }

    component Mono: Schrift {
        font.family: Optik.schriftFest
        font.features: ({ calt: 0, liga: 0 }) // sonst verschmilzt „--" zu einem Strich
        wrapMode: Text.WrapAnywhere
        elide: Text.ElideNone
    }
    component Feld: Item {
        property string de: ""
        property string en: ""
        property string wert: ""
        width: parent.width
        height: inhaltWert.implicitHeight
        visible: wert !== ""
        Schrift {
            width: 90
            text: Sprache.t(parent.de, parent.en)
            leise: true
        }
        Mono {
            id: inhaltWert
            x: 96
            width: parent.width - 96
            text: parent.wert
        }
    }
}
