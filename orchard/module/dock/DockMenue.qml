import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "dock.js" as DockJs

// Rechtsklickmenü eines Programms im Dock: offene Fenster, Neues Fenster, Ausblenden, Optionen, Beenden.
PopupWindow {
    id: menue

    required property var dock
    required property Item boden
    property var teil: null
    readonly property var m: teil?.modelData ?? null
    readonly property var laufend: teil?.laufend ?? []

    readonly property bool alleWeg: laufend.length > 0 && laufend.every(f => dock.istMinimiert(f))
    property bool optionen: false
    property bool autostartAn: false
    readonly property string autostartOrdner: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/autostart"
    readonly property string autostartDatei: m?.eintrag ? DockJs.autostartDatei(m.eintrag.id) : ""

    function zeige(t) {
        teil = t;
        optionen = false;
        autostartAn = false;
        if (autostartDatei !== "")
            pruefer.exec(["sh", "-c", 'test -e "$1" && ! grep -q "^Hidden=true" "$1"', "sh", autostartOrdner + "/" + autostartDatei]);
        visible = true;
    }
    Process {
        id: pruefer
        onExited: code => menue.autostartAn = code === 0
    }
    // Eigene Autostart-Datei anlegen oder (nur wenn sie vom Dock stammt) wieder entfernen.
    function schalteAutostart() {
        const d = autostartOrdner + "/" + autostartDatei;
        if (autostartAn)
            Quickshell.execDetached(["sh", "-c", 'grep -q "^X-Orchard=dock" "$1" && rm -f "$1" || sed -i "s/^Hidden=false/Hidden=true/" "$1"', "sh", d]);
        else
            Quickshell.execDetached(["sh", "-c", 'mkdir -p "$1" && printf "%s" "$2" > "$1/$3"', "sh", autostartOrdner, DockJs.autostart(m.eintrag.name, m.eintrag.execString, m.eintrag.icon), autostartDatei]);
        autostartAn = !autostartAn;
    }
    function tue(was) {
        visible = false;
        was();
    }

    component Trenner: Item {
        width: parent?.width ?? 0
        height: 9
        Rectangle {
            x: 12
            y: 4
            width: parent.width - 24
            height: 1
            color: Optik.linie
        }
    }

    readonly property real mitte: teil ? (dock.hoch ? boden.y + teil.y + teil.height / 2 : boden.x + teil.x + teil.width / 2) : 0
    anchor.window: dock
    anchor.rect.x: dock.lage === "links" ? boden.x + boden.width + 8 : dock.lage === "rechts" ? boden.x - width - 8 : mitte - width / 2
    anchor.rect.y: dock.hoch ? mitte - height / 2 : boden.y - height - 8
    implicitWidth: 258
    // Das Fenster ist gleich so hoch wie mit offenen Optionen: es ändert seine Größe nie,
    // nur die sichtbare Fläche darin wächst (Größenwechsel von Popups mögen nicht alle Compositoren).
    readonly property real optionenHoehe: menue.m?.eintrag && !menue.m?.minimiert ? (autostartDatei !== "" ? 2 * 34 + 2 : 34) + 2 : 0
    // Höhe nur aus dem Inhalt gerechnet, nicht aus dem Layout: sonst zittert sie beim Aufklappen.
    readonly property real volleHoehe: {
        const z = 34, n = laufend.length, e = !!m?.eintrag;
        let h = 26, teile = 1;
        const dazu = (an, hoehe) => {
            if (an) {
                h += hoehe;
                teile++;
            }
        };
        if (m?.minimiert) {
            dazu(true, z);
            dazu(true, z);
        } else {
            h += n * z;
            teile += n;
            dazu(n > 0, 9);
            dazu(e, z);
            dazu(n > 0, z);
            dazu(e, z);
            dazu(e, z);
            dazu(true, optionenHoehe);
            dazu(n > 0, 9);
            dazu(n > 0, z);
        }
        return Math.ceil(h + 2 * (teile - 1) + 16 + 4);
    }
    implicitHeight: volleHoehe
    mask: Region {
        item: inneres
    }
    color: "transparent"
    grabFocus: true

    HoverHandler {
        id: drauf
    }
    Timer {
        // Vergessene Menüs verschwinden von selbst.
        interval: 2500
        running: menue.visible && !drauf.hovered && !menue.dock.beruehrt
        onTriggered: menue.visible = false
    }

    property real auf: visible ? 1 : 0
    Behavior on auf {
        enabled: menue.visible
        NumberAnimation {
            duration: Bewegung.effekt
            easing.type: Easing.OutCubic
        }
    }

    Item {
        id: inneres
        width: parent.width
        height: spalte.implicitHeight + 16
        y: parent.height - height
        opacity: menue.auf
        scale: 0.95 + 0.05 * menue.auf
        transformOrigin: menue.dock.lage === "links" ? Item.Left : menue.dock.lage === "rechts" ? Item.Right : Item.Bottom
        Flaeche {
            anchors.fill: parent
            radius: Math.min(Optik.rundung, 24)
            deckung: Optik.decke("menue")
            ortX: menue.anchor.rect.x + (menue.dock.lage === "rechts" ? menue.dock.modelData.width - menue.dock.width : 0)
            ortY: menue.anchor.rect.y + inneres.y + (menue.dock.hoch ? Flaechen.obenBelegt : menue.dock.modelData.height - Flaechen.untenBelegt - menue.dock.height)
            schirmB: menue.dock.modelData.width
            schirmH: menue.dock.modelData.height
        }
        Column {
            id: spalte
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 2
            Schrift {
                width: parent.width
                height: 26
                leftPadding: 12
                leise: true
                groesse: Optik.klein
                text: menue.m?.name ?? ""
            }
            // Minimiertes Fenster: zurückholen oder schließen.
            MenueZeile {
                visible: !!menue.m?.minimiert
                width: spalte.width
                symbol: "open_in_new"
                text: Sprache.t("Zurückholen", "Restore")
                onGedrueckt: menue.tue(() => menue.dock.hole(menue.m.fenster))
            }
            MenueZeile {
                visible: !!menue.m?.minimiert
                width: spalte.width
                symbol: "close"
                warnt: true
                text: Sprache.t("Schließen", "Close")
                onGedrueckt: menue.tue(() => menue.m.fenster.close())
            }
            Repeater {
                model: menue.m?.minimiert ? [] : menue.laufend
                MenueZeile {
                    required property var modelData
                    readonly property bool weg: menue.dock.istMinimiert(modelData)
                    width: spalte.width
                    symbol: weg ? "minimize" : modelData.activated ? "radio_button_checked" : "web_asset"
                    leise: weg
                    text: modelData.title || menue.m.name
                    onGedrueckt: menue.tue(() => menue.dock.hole(modelData))
                }
            }
            Trenner {
                visible: !menue.m?.minimiert && menue.laufend.length > 0
            }
            MenueZeile {
                visible: !menue.m?.minimiert && !!menue.m?.eintrag
                width: spalte.width
                symbol: "add"
                text: menue.laufend.length > 0 ? Sprache.t("Neues Fenster", "New window") : Sprache.t("Öffnen", "Open")
                onGedrueckt: menue.tue(() => Programme.starte(menue.m.eintrag))
            }
            MenueZeile {
                visible: !menue.m?.minimiert && menue.laufend.length > 0
                width: spalte.width
                symbol: menue.alleWeg ? "open_in_new" : "minimize"
                text: menue.alleWeg ? Sprache.t("Alle Fenster zeigen", "Show all windows") : Sprache.t("Ausblenden", "Hide")
                onGedrueckt: menue.tue(() => menue.alleWeg ? menue.dock.zeigeAlle(menue.laufend) : menue.dock.blendeAus(menue.laufend))
            }
            MenueZeile {
                visible: !menue.m?.minimiert && !!menue.m?.eintrag
                width: spalte.width
                symbol: menue.m?.angeheftet ? "keep_off" : "keep"
                text: menue.m?.angeheftet ? Sprache.t("Aus dem Dock entfernen", "Remove from Dock") : Sprache.t("Im Dock behalten", "Keep in Dock")
                onGedrueckt: menue.tue(() => menue.dock.hefte(menue.m))
            }
            // Optionen klappen im Menü auf, statt ein zweites Fenster zu öffnen.
            MenueZeile {
                visible: !menue.m?.minimiert && !!menue.m?.eintrag
                width: spalte.width
                symbol: "tune"
                text: Sprache.t("Optionen", "Options")
                rechts: "expand_more"
                drehung: menue.optionen ? 180 : 0
                onGedrueckt: menue.optionen = !menue.optionen
            }
            Column {
                id: optionenSpalte
                width: spalte.width
                clip: true
                height: menue.optionen ? menue.optionenHoehe : 0
                Behavior on height {
                    NumberAnimation {
                        duration: Bewegung.effekt
                        easing.type: Easing.OutCubic
                    }
                }
                spacing: 2
                MenueZeile {
                    x: 14
                    width: spalte.width - 14
                    symbol: "login"
                    text: Sprache.t("Bei der Anmeldung öffnen", "Open at login")
                    rechts: menue.autostartAn ? "check" : ""
                    visible: menue.autostartDatei !== ""
                    onGedrueckt: menue.schalteAutostart()
                }
                MenueZeile {
                    x: 14
                    width: spalte.width - 14
                    symbol: "settings"
                    text: Sprache.t("Dock-Einstellungen …", "Dock settings …")
                    onGedrueckt: menue.tue(() => Flaechen.oeffne("einstellungen", "dock"))
                }
            }
            Trenner {
                visible: !menue.m?.minimiert && menue.laufend.length > 0
            }
            MenueZeile {
                visible: !menue.m?.minimiert && menue.laufend.length > 0
                width: spalte.width
                symbol: "power_settings_new"
                warnt: true
                text: Sprache.t("Beenden", "Quit") + (menue.laufend.length > 1 ? " (" + menue.laufend.length + ")" : "")
                onGedrueckt: menue.tue(() => menue.dock.beende(menue.laufend))
            }
        }
    }
}
