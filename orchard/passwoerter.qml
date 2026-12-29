//@ pragma UseQApplication
//@ pragma AppId orchard-passwoerter
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.apps.passwoerter

// Passwörter: KeePass-Tresor (.kdbx). Argument „ausfuellen“: nur die kleine Ausfüll-Suche über allem
// (Tastenkürzel), danach beendet sich das Programm wieder, falls das Fenster nicht offen war.
ShellRoot {
    id: wurzel

    property bool haupt: (Quickshell.env("ORCHARD_ARGUMENT") || "") !== "ausfuellen"
    property bool ausfuellen: !haupt

    function ruf(arg) {
        if (arg === "ausfuellen")
            ausfuellen = true;
        else
            haupt = true;
    }

    // Läuft nur die Ausfüll-Suche, nimmt dieser Griff den Ruf von orchard-app an (sonst das Fenster selbst).
    IpcHandler {
        target: "fenster"
        enabled: !wurzel.haupt
        function zeige(arg: string): void {
            wurzel.ruf(arg);
        }
        function menue(id: string): void {}
    }

    LazyLoader {
        active: wurzel.haupt
        AppFenster {
            id: fenster
            titel: Sprache.t("Passwörter", "Passwords")
            einstellungsSeite: "passwoerter"
            leisteAus: !Tresor.offen
            werkzeugleiste: Tresor.offen
            implicitWidth: 980
            implicitHeight: 640
            minimumSize: Qt.size(720, 460)
            seiten: {
                const n = b => Tresor.filtere(b, "").length;
                const s = [
                    { id: "alle", symbol: "key", de: "Alle", en: "All", zusatz: String(Tresor.eintraege.length) },
                    { id: "favoriten", symbol: "star", de: "Favoriten", en: "Favourites", zusatz: String(n("favoriten") || "") },
                    { id: "totp", symbol: "timer", de: "Einmalcodes", en: "One-time codes", zusatz: String(n("totp") || "") },
                    { id: "sicherheit", symbol: "shield", de: "Sicherheit", en: "Security", zusatz: String(n("sicherheit") || "") }
                ];
                return s.concat(Tresor.gruppen.filter(g => g.indexOf("/") < 0).map(g => ({ id: "g:" + g, symbol: "folder", de: g, en: g, zusatz: String(n("g:" + g)) })));
            }
            suche: Tresor.offen
            suchHinweis: Sprache.t("Einträge suchen", "Search entries")
            aktionen: [
                Knopf {
                    visible: Tresor.offen
                    flach: true
                    width: 34
                    height: 34
                    symbol: "auto_awesome"
                    Accessible.name: Sprache.t("Passwort erzeugen", "Generate password")
                    onGedrueckt: inhalt.generator()
                },
                Knopf {
                    visible: Tresor.offen
                    flach: true
                    width: 34
                    height: 34
                    symbol: "add"
                    Accessible.name: Sprache.t("Neuer Eintrag", "New entry")
                    onGedrueckt: inhalt.neuerEintrag()
                },
                Knopf {
                    visible: Tresor.offen
                    flach: true
                    width: 34
                    height: 34
                    symbol: "lock"
                    Accessible.name: Sprache.t("Sperren", "Lock")
                    onGedrueckt: Tresor.sperren()
                }
            ]
            menues: [
                { id: "ablage", punkte: [
                        { id: "neu", de: "Neuer Eintrag", en: "New Entry", taste: "Strg+N", aus: !Tresor.offen },
                        { id: "generator", de: "Passwort erzeugen …", en: "Generate Password …", taste: "Strg+G" },
                        { strich: true },
                        { id: "sperren", de: "Tresor sperren", en: "Lock Vault", taste: "Strg+L", aus: !Tresor.offen }] },
                { id: "bearbeiten", punkte: [
                        { id: "kopiereNutzer", de: "Benutzername kopieren", en: "Copy User Name", taste: "Strg+B", aus: !Tresor.offen },
                        { id: "kopierePasswort", de: "Passwort kopieren", en: "Copy Password", taste: "Strg+C", aus: !Tresor.offen },
                        { id: "kopiereCode", de: "Einmalcode kopieren", en: "Copy One-Time Code", taste: "Strg+T", aus: !Tresor.offen },
                        { strich: true },
                        { id: "leeren", de: "Zwischenablage jetzt leeren", en: "Clear Clipboard Now", aus: Tresor.ablageRest <= 0 }] },
                { id: "darstellung", punkte: [
                        { id: "sortName", de: "Nach Name sortieren", en: "Sort by Name", haken: Tresor.sortierung === "name" },
                        { id: "sortGeaendert", de: "Zuletzt geänderte zuerst", en: "Recently Changed First", haken: Tresor.sortierung === "geaendert" }] }
            ]
            onMenuePunkt: id => {
                if (id === "neu")
                    inhalt.neuerEintrag();
                else if (id === "generator")
                    inhalt.generator();
                else if (id === "sperren")
                    Tresor.sperren();
                else if (id === "kopiereNutzer")
                    inhalt.kopiereGewaehlt("nutzer");
                else if (id === "kopierePasswort")
                    inhalt.kopiereGewaehlt("passwort");
                else if (id === "kopiereCode")
                    inhalt.kopiereGewaehlt("totp");
                else if (id === "leeren")
                    Tresor.leereJetzt();
                else if (id === "sortName")
                    Einstellungen.setze("passwoerter.sortierung", "name");
                else if (id === "sortGeaendert")
                    Einstellungen.setze("passwoerter.sortierung", "geaendert");
            }
            onGerufen: arg => wurzel.ruf(arg)
            onSeiteChanged: suchText = ""
            Shortcut {
                sequence: "Ctrl+F"
                enabled: Tresor.offen
                onActivated: fenster.suchfeld.feld.forceActiveFocus()
            }
            Connections {
                // Enter oder ↓ in der Suche: in die Liste, erster Treffer gewählt
                target: fenster.suchfeld
                function onAngenommen() {
                    inhalt.fokusListe();
                }
            }
            Shortcut {
                sequence: "Ctrl+N"
                onActivated: inhalt.neuerEintrag()
            }
            Shortcut {
                sequence: "Ctrl+G"
                onActivated: inhalt.generator()
            }
            Shortcut {
                sequence: "Ctrl+L"
                onActivated: Tresor.sperren()
            }
            Shortcut {
                sequence: "Ctrl+B"
                onActivated: inhalt.kopiereGewaehlt("nutzer")
            }
            Shortcut {
                sequence: "Ctrl+T"
                onActivated: inhalt.kopiereGewaehlt("totp")
            }
            Shortcut {
                // Strg+C kopiert das Passwort nur, wenn gerade kein Text markiert ist (Suche, Notiz).
                sequence: "Ctrl+C"
                enabled: !(fenster.activeFocusItem?.selectedText)
                onActivated: inhalt.kopiereGewaehlt("passwort")
            }
            Passwoerter {
                id: inhalt
                anchors.fill: parent
                bereich: fenster.seite
                suche: fenster.suchText
            }
        }
    }

    // Nach dem Ausfüllen ohne offenes Fenster beenden – der Helfer hat bis dahin fertig getippt
    // (beim Beenden sperrt er den Tresor ohnehin).
    Timer {
        id: ende
        interval: 4000
        onTriggered: if (!wurzel.haupt && !wurzel.ausfuellen)
            Qt.quit()
    }
    LazyLoader {
        active: wurzel.ausfuellen
        PanelWindow {
            id: tafel
            implicitWidth: 540
            implicitHeight: Tresor.offen ? 14 + 44 + 8 + Math.max(1, Tresor.filtere("alle", suchfeld.suche).slice(0, 7).length) * 54 + 34 : 330
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "orchard-passwoerter"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Ausfuellen {
                id: suchfeld
                anchors.fill: parent
                onFertig: getippt => {
                    wurzel.ausfuellen = false;
                    if (!getippt && !wurzel.haupt)
                        Qt.quit();
                    else if (!wurzel.haupt)
                        ende.start();
                }
            }
        }
    }
}
