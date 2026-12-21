import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Programme holen: Startseite nach Themen, Suche in Arch-Paketen (und Flatpak, falls da),
// installierte Pakete. Installiert und entfernt wird sichtbar im Terminal.
Item {
    id: wurzel

    property string seite: "entdecken"
    property var themen: []
    property string aur: ""
    property bool flatpak: false
    property var treffer: null // null = keine Suche
    property var installiert: []
    property bool sucht: false
    property var offen: null
    property string wartet: "" // Paket, für das gerade ein Terminal läuft
    readonly property string frage: suche.text.trim()

    function start() {
        anfang.rufe(["orchard-laden", "start", "-"], "{}");
    }
    function oeffne(e) {
        offen = e;
        detail.d = null;
        info.rufe(["orchard-laden", "details", "-"], JSON.stringify({ quelle: e.quelle, paket: e.paket }));
    }
    function tue(was) {
        const e = offen;
        if (!e)
            return;
        wartet = e.paket;
        // setsid: das Terminal läuft weiter, auch wenn dieses Fenster vorher geschlossen wird.
        terminal.command = ["setsid", "-w", "kitty", "--class", "orchard-laden-terminal", "--title", (was === "installiere" ? Sprache.t("Installieren: ", "Installing: ") : Sprache.t("Entfernen: ", "Removing: ")) + e.paket, "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-laden", "tun", was, e.quelle, e.paket];
        terminal.running = true;
    }
    Component.onCompleted: start()
    onSeiteChanged: {
        offen = null;
        if (seite === "installiert")
            liste.rufe(["orchard-laden", "installiert", "-"], "{}");
    }

    Ruf {
        id: anfang
        onZeile: o => {
            wurzel.themen = o.themen ?? [];
            wurzel.aur = o.aur ?? "";
            wurzel.flatpak = o.flatpak === true;
        }
    }
    Ruf {
        id: sucher
        onZeile: o => {
            if (o.fertig) {
                wurzel.treffer = o.treffer;
                wurzel.sucht = false;
            }
        }
        onFertig: wurzel.sucht = false
    }
    Ruf {
        id: liste
        onZeile: o => {
            if (o.fertig)
                wurzel.installiert = o.treffer;
        }
    }
    Ruf {
        id: info
        onZeile: o => {
            if (wurzel.offen && o.paket === wurzel.offen.paket)
                detail.d = o;
        }
    }
    Timer {
        id: tipper
        interval: 350
        onTriggered: {
            if (wurzel.frage.length < 2) {
                wurzel.treffer = null;
                return;
            }
            wurzel.sucht = true;
            sucher.rufe(["orchard-laden", "suche", "-"], JSON.stringify({ text: wurzel.frage }));
        }
    }
    Process {
        id: terminal
        onExited: {
            wurzel.wartet = "";
            wurzel.start();
            if (wurzel.offen)
                info.rufe(["orchard-laden", "details", "-"], JSON.stringify({ quelle: wurzel.offen.quelle, paket: wurzel.offen.paket }));
            if (wurzel.seite === "installiert")
                liste.rufe(["orchard-laden", "installiert", "-"], "{}");
        }
    }

    // --- Übersicht ---
    Item {
        anchors.fill: parent
        visible: wurzel.offen === null
        Suchfeld {
            id: suche
            visible: wurzel.seite === "entdecken"
            x: Math.max(24, (parent.width - 760) / 2)
            y: 20
            width: Math.min(760, parent.width - 48)
            hinweis: wurzel.flatpak ? Sprache.t("Programme suchen – Arch und Flatpak", "Search programs – Arch and Flatpak") : Sprache.t("Programme suchen", "Search programs")
            onTextChanged: tipper.restart()
            Component.onCompleted: feld.forceActiveFocus()
            Keys.onEscapePressed: text = ""
        }
        Flickable {
            id: flaeche
            anchors {
                top: suche.visible ? suche.bottom : parent.top
                topMargin: 14
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            clip: true
            contentHeight: spalte.height + 30
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                x: Math.max(24, (parent.width - 760) / 2)
                width: Math.min(760, parent.width - 48)
                spacing: 6

                // Startseite
                Schrift {
                    visible: wurzel.seite === "entdecken" && wurzel.treffer === null
                    text: Sprache.t("Ausgewählt für den Anfang", "Picked to get started")
                    groesse: Optik.gross + 6
                    font.weight: Font.Bold
                    bottomPadding: 6
                }
                Repeater {
                    model: wurzel.seite === "entdecken" && wurzel.treffer === null ? wurzel.themen : []
                    Column {
                        required property var modelData
                        width: spalte.width
                        spacing: 2
                        bottomPadding: 10
                        Schrift {
                            text: modelData.name
                            font.weight: Font.DemiBold
                            leise: true
                            bottomPadding: 4
                        }
                        Repeater {
                            model: modelData.apps
                            Eintrag {
                                required property var modelData
                                width: spalte.width
                                e: modelData
                                onOeffne: wurzel.oeffne(modelData)
                            }
                        }
                    }
                }
                // Treffer / Installiert
                Schrift {
                    visible: wurzel.seite === "installiert"
                    text: Sprache.t("Selbst installiert · %1", "Installed by you · %1").arg(wurzel.installiert.length)
                    groesse: Optik.gross + 6
                    font.weight: Font.Bold
                    bottomPadding: 6
                }
                Repeater {
                    model: wurzel.seite === "installiert" ? wurzel.installiert : wurzel.treffer ?? []
                    Eintrag {
                        required property var modelData
                        width: spalte.width
                        e: modelData
                        onOeffne: wurzel.oeffne(modelData)
                    }
                }
            }
        }
        Column {
            anchors.centerIn: flaeche
            spacing: 10
            visible: wurzel.seite === "entdecken" && wurzel.treffer !== null && wurzel.treffer.length === 0 || wurzel.sucht && wurzel.treffer === null
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                name: wurzel.sucht ? "search" : "search_off"
                groesse: 48
                color: Optik.akzent
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                text: wurzel.sucht ? Sprache.t("Suche …", "Searching …") : Sprache.t("Nichts gefunden für „%1“", "Nothing found for “%1”").arg(wurzel.frage)
                leise: true
            }
        }
    }

    Detail {
        id: detail
        anchors.fill: parent
        visible: wurzel.offen !== null
        e: wurzel.offen
        aur: wurzel.aur
        wartet: wurzel.offen !== null && wurzel.wartet === wurzel.offen.paket
        onZurueck: {
            wurzel.offen = null;
            suche.feld.forceActiveFocus();
        }
        onTue: was => wurzel.tue(was)
    }
}
