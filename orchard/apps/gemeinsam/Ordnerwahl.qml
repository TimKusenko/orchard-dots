import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Ordnerwahl, in allen Programmen gleich: der gewählte Ordner als Zeile, daneben „Wählen …" mit einem
// echten Ordnerbrowser in Orchard-Optik (der Qt-eigene Dialog ist grau, englisch und passt nicht).
// Für Fortgeschrittene lässt sich der Pfad eintippen; ein Ordner,
// den es nicht gibt, wird abgelehnt („Diesen Ordner gibt es nicht"). Erst ein geprüfter Ordner löst
// gewaehlt(pfad) aus; der Pfad kommt mit ~ für den persönlichen Ordner zurück.
Column {
    id: wurzel

    property string pfad: "" // angezeigter Ordner (~ oder voller Pfad)
    property string titel: Sprache.t("Ordner wählen", "Choose a folder")
    property bool tippen: true // Textfeld für Fortgeschrittene anbieten
    property string leerText: Sprache.t("Kein Ordner gewählt", "No folder chosen")
    readonly property string heim: Quickshell.env("HOME") || ""
    property string fehler: ""
    signal gewaehlt(string pfad)

    function voll(p) {
        p = String(p).trim().replace(/^file:\/\//, "");
        try {
            p = decodeURIComponent(p);
        } catch (e) {}
        if (p === "~" || p.startsWith("~/"))
            p = heim + p.slice(1);
        return p.length > 1 ? p.replace(/\/+$/, "") : p;
    }
    function kurz(p) {
        return heim !== "" && (p === heim || p.startsWith(heim + "/")) ? "~" + p.slice(heim.length) : p;
    }
    // Erst prüfen, dann melden: es zählen nur Ordner, die es wirklich gibt.
    function pruefe(p) {
        const v = voll(p);
        fehler = "";
        if (!v.startsWith("/")) {
            fehler = Sprache.t("Bitte einen vollen Pfad angeben, zum Beispiel ~/Bilder.", "Please enter a full path, for example ~/Pictures.");
            return;
        }
        test.ziel = v;
        test.running = false;
        test.running = true;
    }
    property Item _browser: null
    function waehle() {
        const fenster = wurzel.Window.window;
        if (!_browser && fenster)
            _browser = browserVorlage.createObject(fenster.contentItem);
        _browser?.oeffne(voll(pfad !== "" ? pfad : "~"));
    }

    width: 360
    spacing: 8

    Item {
        width: parent.width
        height: 40
        Rectangle {
            anchors {
                left: parent.left
                right: knopf.left
                rightMargin: 8
                verticalCenter: parent.verticalCenter
            }
            height: 40
            radius: 12
            color: Optik.erhoben
            border.width: 1
            border.color: Optik.kartenLinie
            Symbol {
                id: mappe
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                name: "folder"
                voll: true
                color: Optik.akzent
            }
            Schrift {
                anchors {
                    left: mappe.right
                    right: parent.right
                    leftMargin: 8
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                text: wurzel.pfad !== "" ? wurzel.kurz(wurzel.voll(wurzel.pfad)) : wurzel.leerText
                leise: wurzel.pfad === ""
                elide: Text.ElideMiddle
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.waehle()
            }
        }
        Knopf {
            id: knopf
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 40
            symbol: "folder_open"
            text: Sprache.t("Wählen …", "Choose …")
            onGedrueckt: wurzel.waehle()
        }
    }
    Item {
        width: parent.width
        height: 22
        visible: wurzel.tippen && !feld.visible
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Pfad eintippen …", "Type a path …")
            groesse: Optik.klein
            color: tippMaus.containsMouse ? Optik.akzent : Optik.leise
            MouseArea {
                id: tippMaus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    feld.visible = true;
                    feld.text = wurzel.pfad;
                    feld.feld.forceActiveFocus();
                    feld.feld.selectAll();
                }
            }
        }
    }
    Suchfeld {
        id: feld
        visible: false
        width: parent.width
        symbol: "edit"
        hinweis: Sprache.t("Pfad, zum Beispiel ~/Bilder", "Path, for example ~/Pictures")
        onAngenommen: wurzel.pruefe(text)
        onTextChanged: wurzel.fehler = ""
        feld.Keys.onEscapePressed: {
            visible = false;
            wurzel.fehler = "";
        }
    }
    Schrift {
        width: parent.width
        visible: wurzel.fehler !== ""
        text: wurzel.fehler
        color: Optik.warnung
        groesse: Optik.klein
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Knopf {
        visible: feld.visible
        implicitHeight: 34
        text: Sprache.t("Übernehmen", "Apply")
        enabled: feld.text.trim() !== ""
        onGedrueckt: wurzel.pruefe(feld.text)
    }

    Process {
        id: test
        property string ziel: ""
        command: ["test", "-d", ziel]
        onExited: code => {
            if (code === 0) {
                feld.visible = false;
                wurzel.gewaehlt(wurzel.kurz(ziel));
            } else
                wurzel.fehler = Sprache.t("Diesen Ordner gibt es nicht.", "This folder does not exist.");
        }
    }
    Component {
        id: browserVorlage
        Ordnerbrowser {
            titel: wurzel.titel
            onGewaehlt: p => wurzel.pruefe(p)
        }
    }
}
