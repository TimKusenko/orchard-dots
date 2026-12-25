import QtQuick
import QtQuick.Dialogs
import Quickshell
import qs.dienste
import qs.bausteine

// Gesperrter Tresor: Hauptpasswort eingeben – oder einen neuen Tresor anlegen bzw. einen anderen öffnen.
// Das Passwort bleibt nur im Feld und geht beim Öffnen über stdin an den Helfer; danach wird das Feld geleert.
Item {
    id: wurzel

    property bool klein: false // im Ausfüllen-Fenster: ohne Anlegen und Wechseln
    property string modus: Tresor.tresorPfad === "" ? "start" : "oeffnen" // start | oeffnen | neu
    property string pfad: Tresor.tresorPfad
    property string schluessel: Einstellungen.wert("passwoerter.schluessel", "") || ""
    property string meldung: ""
    signal geoeffnet

    function name(p) {
        return p.split("/").pop();
    }
    function fokus() {
        if (modus === "neu")
            neu1.forceActiveFocus();
        else if (modus === "oeffnen")
            feld.forceActiveFocus();
    }
    function los() {
        if (Tresor.beschaeftigt)
            return;
        meldung = "";
        if (modus === "neu") {
            if (neu1.text !== neu2.text) {
                meldung = Sprache.t("Die beiden Passwörter sind nicht gleich.", "The two passwords do not match.");
                return;
            }
            Tresor.neu(neuPfad.text, neu1.text, "", o => {
                neu1.text = "";
                neu2.text = "";
                if (o.fehler !== undefined)
                    wurzel.meldung = Sprache.t(o.fehler, o.error);
                else
                    wurzel.geoeffnet();
            });
            return;
        }
        if (feld.text === "" && schluessel === "")
            return;
        Tresor.oeffne(pfad, feld.text, schluessel, o => {
            feld.text = "";
            if (o.fehler !== undefined) {
                wurzel.meldung = Sprache.t(o.fehler, o.error);
                wackeln.restart();
                feld.forceActiveFocus();
            } else
                wurzel.geoeffnet();
        });
    }
    Component.onCompleted: Qt.callLater(fokus)
    onModusChanged: Qt.callLater(fokus)

    FileDialog {
        id: waehle
        title: Sprache.t("Tresor öffnen", "Open vault")
        nameFilters: [Sprache.t("KeePass-Tresor", "KeePass vault") + " (*.kdbx)"]
        onAccepted: {
            wurzel.pfad = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            wurzel.modus = "oeffnen";
        }
    }
    FileDialog {
        id: schluesselWahl
        title: Sprache.t("Schlüsseldatei", "Key file")
        onAccepted: {
            wurzel.schluessel = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            Einstellungen.setze("passwoerter.schluessel", wurzel.schluessel);
        }
    }

    Column {
        id: spalte
        anchors.centerIn: parent
        anchors.verticalCenterOffset: wurzel.klein ? 0 : -20
        width: Math.min(360, wurzel.width - 48)
        spacing: 10

        Rectangle {
            visible: !wurzel.klein
            anchors.horizontalCenter: parent.horizontalCenter
            width: 88
            height: 88
            radius: 44
            color: Qt.alpha(Optik.akzent, 0.14)
            Symbol {
                anchors.centerIn: parent
                name: wurzel.modus === "neu" ? "add_moderator" : "key"
                groesse: 46
                voll: true
                color: Optik.akzent
            }
        }
        Item {
            width: 1
            height: 4
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.modus === "neu" ? Sprache.t("Neuer Tresor", "New vault") : wurzel.modus === "start" ? Sprache.t("Passwörter", "Passwords") : wurzel.name(wurzel.pfad).replace(/\.kdbx$/, "")
            groesse: Optik.gross + 6
            font.weight: Font.Bold
            elide: Text.ElideMiddle
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            leise: true
            text: !Tresor.bibliothek ? Sprache.t("Es fehlt python-pykeepass. Im Terminal: sudo pacman -S python-pykeepass", "python-pykeepass is missing. In a terminal: sudo pacman -S python-pykeepass") : wurzel.modus === "neu" ? Sprache.t("Ein verschlüsselter KeePass-Tresor. Dieselbe Datei öffnen auch KeePassXC und KeePass-Apps auf dem Handy.", "An encrypted KeePass vault. KeePassXC and KeePass apps on your phone open the same file.") : wurzel.modus === "start" ? Sprache.t("Alle Passwörter sicher an einem Ort – verschlüsselt mit einem Hauptpasswort, das nur du kennst.", "All your passwords safe in one place – encrypted with a master password only you know.") : Sprache.t("Gesperrt. Gib dein Hauptpasswort ein.", "Locked. Enter your master password.")
        }
        Item {
            width: 1
            height: 8
        }

        // ── Öffnen ──
        Item {
            id: kapsel
            visible: wurzel.modus === "oeffnen"
            width: parent.width
            height: 44
            transform: Translate {
                id: ruck
            }
            SequentialAnimation {
                id: wackeln
                loops: 3
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: -8
                    duration: 45
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 8
                    duration: 70
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 0
                    duration: 45
                }
            }
            Passwortfeld {
                id: feld
                anchors.fill: parent
                hinweis: Sprache.t("Hauptpasswort", "Master password")
                fehler: wurzel.meldung !== ""
                beschaeftigt: Tresor.beschaeftigt
                pfeil: true
                onAngenommen: wurzel.los()
            }
        }
        Schrift {
            visible: wurzel.modus === "oeffnen" && wurzel.schluessel !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Mit Schlüsseldatei: ", "With key file: ") + wurzel.name(wurzel.schluessel)
            elide: Text.ElideMiddle
        }

        // ── Neu ──
        Column {
            visible: wurzel.modus === "neu"
            width: parent.width
            spacing: 8
            Eingabe {
                id: neuPfad
                width: parent.width
                text: Tresor.vorschlag
                hinweis: Sprache.t("Speicherort (.kdbx)", "Location (.kdbx)")
            }
            Passwortfeld {
                id: neu1
                width: parent.width
                height: 44
                hinweis: Sprache.t("Hauptpasswort (mind. 8 Zeichen)", "Master password (min. 8 characters)")
                onAngenommen: neu2.forceActiveFocus()
            }
            Staerke {
                width: parent.width
                passwort: neu1.text
            }
            Passwortfeld {
                id: neu2
                width: parent.width
                height: 44
                hinweis: Sprache.t("Noch einmal", "Once more")
                fehler: neu2.text !== "" && neu2.text !== neu1.text
                onAngenommen: wurzel.los()
            }
            Schrift {
                width: parent.width
                wrapMode: Text.Wrap
                leise: true
                groesse: Optik.klein
                text: Sprache.t("Wichtig: Vergisst du das Hauptpasswort, kann niemand den Tresor wieder öffnen – auch Orchard nicht.", "Important: if you forget the master password, nobody can open the vault again – not even Orchard.")
            }
            Knopf {
                width: parent.width
                height: 40
                farbe: Optik.akzent
                text: Sprache.t("Tresor anlegen", "Create vault")
                aktiv: neu1.text.length >= 8 && neu1.text === neu2.text && !Tresor.beschaeftigt
                onGedrueckt: if (aktiv)
                    wurzel.los()
            }
        }

        // ── Start: noch kein Tresor ──
        Column {
            visible: wurzel.modus === "start"
            width: parent.width
            spacing: 8
            Knopf {
                width: parent.width
                height: 40
                farbe: Optik.akzent
                symbol: "add"
                text: Sprache.t("Neuen Tresor anlegen", "Create a new vault")
                onGedrueckt: wurzel.modus = "neu"
            }
            Knopf {
                width: parent.width
                height: 40
                symbol: "folder_open"
                text: Sprache.t("Vorhandenen Tresor öffnen …", "Open an existing vault …")
                onGedrueckt: waehle.open()
            }
        }

        Schrift {
            visible: wurzel.meldung !== ""
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            color: Optik.warnung
            font.weight: Font.Medium
            text: wurzel.meldung
        }
        Item {
            width: 1
            height: 6
        }
        Row {
            visible: !wurzel.klein && wurzel.modus !== "start"
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 6
            Knopf {
                flach: true
                visible: wurzel.modus === "neu"
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: wurzel.modus = Tresor.tresorPfad === "" ? "start" : "oeffnen"
            }
            Knopf {
                flach: true
                visible: wurzel.modus === "oeffnen"
                symbol: "folder_open"
                text: Sprache.t("Anderer Tresor", "Other vault")
                onGedrueckt: waehle.open()
            }
            Knopf {
                flach: true
                visible: wurzel.modus === "oeffnen"
                symbol: "add"
                text: Sprache.t("Neu", "New")
                onGedrueckt: wurzel.modus = "neu"
            }
            Knopf {
                flach: true
                visible: wurzel.modus === "oeffnen"
                symbol: "key_vertical"
                text: wurzel.schluessel === "" ? Sprache.t("Schlüsseldatei", "Key file") : Sprache.t("Ohne Datei", "No key file")
                onGedrueckt: {
                    if (wurzel.schluessel === "")
                        schluesselWahl.open();
                    else {
                        wurzel.schluessel = "";
                        Einstellungen.setze("passwoerter.schluessel", "");
                    }
                }
            }
        }
    }
}
