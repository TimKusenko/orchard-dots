import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.dienste
import qs.bausteine
import qs.module.leiste
import QtQml
import Quickshell.Hyprland
import qs.apps.gemeinsam as Gemeinsam
import "../../../apps/gemeinsam/menues.js" as Menues

// Menüleiste des Programms im Vordergrund: Name fett, daneben Ablage, Bearbeiten, Darstellung, Fenster, Hilfe.
// Orchard-Programme legen ihre Menüs als JSON ab (AppFenster), fremde bekommen Fenster und Hilfe.
// Ein Klick öffnet ein Menü; ist eines offen, wechselt schon das Überfahren eines anderen Titels.
// Wird es eng, fallen erst die hinteren Menüs weg, der Name bleibt bis zuletzt.
// Fremde Programme (Browser, Electron-Programme wie Claude oder ChatGPT …) zeichnen unter Hyprland keine eigenen
// Fensterknöpfe. Ist das Zusatzmodul hyprbars nicht geladen, stehen die drei Punkte hier vor dem Namen – über einem
// Fenster holt die Maus am oberen Rand die Leiste samt Punkten hervor. Mit hyprbars gibt es sie nur am Fenster.
Baustein {
    id: wurzel

    readonly property var fenster: ToplevelManager.activeToplevel?.activated ? ToplevelManager.activeToplevel : null
    readonly property string appId: fenster?.appId ?? ""
    // „orchard-rechner“ → „rechner“; nur Programme, die es wirklich gibt (die Datei liegt neben der Shell).
    readonly property string orchard: {
        const m = /^orchard-([a-z]+)$/.exec(appId);
        return m && ["dateien", "assistent", "infrastruktur", "geschaeft", "notizen", "rechner", "monitor", "fotos", "laden", "musik", "vorschau", "aufnahme", "passwoerter", "mail", "video", "kamera", "kalender", "uhr", "alltag"].indexOf(m[1]) >= 0 ? m[1] : "";
    }
    readonly property bool fremd: fenster !== null && orchard === "" && appId !== "" && !/^(orchard-.*|org\.quickshell)$/.test(appId)
    readonly property bool punkte: fremd && Einstellungen.wert("fenster.knoepfeFremd", true) === true && !Hypr.leistenDa
    // So weit rücken die Menütitel nach rechts, wenn die Punkte davor stehen.
    readonly property int punkteBreite: punkte ? 3 * 12 + 2 * 8 + 12 : 0
    // Hyprlands Adresse des aktiven Fensters, damit die Punkte sicher dieses treffen (sonst: das aktive).
    readonly property string adresse: {
        const a = String(Hyprland.activeToplevel?.lastIpcObject?.address ?? "");
        return /^0x[0-9a-fA-F]{1,16}$/.test(a) ? "address:" + a : "";
    }
    readonly property var eintrag: fenster ? Programme.eintrag(appId) : null
    readonly property string appName: fenster ? eintrag?.name || fenster.title || appId : ""
    readonly property var abgelegt: {
        if (orchard === "")
            return null;
        try {
            const j = JSON.parse(ablage.text() || "null");
            return j && Array.isArray(j.menues) ? j : null;
        } catch (e) {
            return null;
        }
    }
    readonly property var menues: abgelegt ? Menues.sauber(abgelegt.menues) : Menues.sauber(Menues.allgemein(appName))
    readonly property bool haelt: zeiger.hovered
    property int offenesMenue: -1

    FileView {
        id: ablage
        path: wurzel.orchard === "" ? "" : (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/orchard-menue-" + wurzel.orchard + ".json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }

    function tu(id) {
        if (Menues.wer(id) === "app" && orchard !== "") {
            Quickshell.execDetached(["qs", "-p", Quickshell.shellPath(orchard + ".qml"), "ipc", "call", "fenster", "menue", id]);
        } else if (id.startsWith("fenster.")) {
            Quickshell.execDetached(["orchard-fenster", id.slice(8)]);
        } else if (id === "hilfe.tasten") {
            Flaechen.oeffne("einstellungen", "tasten");
        } else if (id === "app.einstellungen") {
            Flaechen.oeffne("einstellungen", abgelegt?.einstellungen ?? "");
        }
    }
    function oeffne(i, titel) {
        offenesMenue = i;
        wurzel.leiste.info.zeigeListe(titel, menues[i].punkte, wurzel.tu, wurzel);
    }
    readonly property bool menueOffen: leiste.info.offen && leiste.info.art === "Liste" && leiste.info.halter === wurzel
    onMenueOffenChanged: if (!menueOffen)
        offenesMenue = -1

    klickbar: false
    mitGrund: false
    name: appName
    da: fenster !== null && appName !== ""
    // Rechtes Ende jedes Titels, von links gezählt: daraus Wunsch, Mindestbreite (der Name) und was noch passt.
    readonly property int schriftGroesse: Optik.klein + (leiste.hoehe >= 46 ? 2 : 1)
    readonly property var enden: {
        let summe = punkteBreite;
        const l = [];
        for (let i = 0; i < masse.count; i++) {
            summe += Math.ceil(masse.objectAt(i)?.advanceWidth ?? 0) + 1 + 20;
            l.push(summe);
        }
        return l;
    }
    Instantiator {
        id: masse
        model: wurzel.menues
        delegate: TextMetrics {
            required property var modelData
            font.family: Optik.schrift
            font.pixelSize: wurzel.schriftGroesse
            font.weight: modelData.fett ? Font.Bold : Font.Medium
            text: Sprache.t(modelData.de, modelData.en)
        }
    }
    wunsch: Math.ceil((enden[enden.length - 1] ?? 0) + 2 * luft)
    mindest: Math.ceil((enden[0] ?? 0) + 2 * luft)

    HoverHandler {
        id: zeiger
    }
    Row {
        id: reihe
        x: wurzel.luft
        height: parent.height
        Item {
            visible: wurzel.punkte
            width: wurzel.punkteBreite
            height: parent.height
            Gemeinsam.Fensterknoepfe {
                anchors.verticalCenter: parent.verticalCenter
                x: 4
                immerVorn: true
                adresse: wurzel.adresse
            }
        }
        Repeater {
            model: wurzel.menues
            Item {
                id: titel
                required property var modelData
                required property int index
                readonly property bool an: wurzel.offenesMenue === index
                // Passt der Titel nicht mehr ganz hinein, fällt er weg (der Name zuerst nie).
                visible: index === 0 || (wurzel.enden[index] ?? 0) <= wurzel.width - 2 * wurzel.luft + 1
                width: mass.breite + 20
                height: parent.height
                Accessible.role: Accessible.MenuItem
                Accessible.name: schrift.text
                Accessible.onPressAction: wurzel.oeffne(index, titel)
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: wurzel.grundHoehe
                    radius: Math.min(height / 2, Optik.rundung * 0.7)
                    color: titel.an || maus.containsMouse ? wurzel.leiste.beruehrt : "transparent"
                    Behavior on color {
                        ColorAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                }
                Mass {
                    id: mass
                    von: schrift
                }
                Schrift {
                    id: schrift
                    anchors.centerIn: parent
                    text: Sprache.t(titel.modelData.de, titel.modelData.en)
                    color: wurzel.leiste.text
                    groesse: wurzel.schriftGroesse
                    font.weight: titel.modelData.fett ? Font.Bold : Font.Medium
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    anchors.topMargin: wurzel.leiste.unten ? 0 : -wurzel.leiste.abstand
                    hoverEnabled: true
                    onClicked: {
                        if (titel.an)
                            wurzel.leiste.info.zu();
                        else
                            wurzel.oeffne(titel.index, titel);
                    }
                    // Ist schon ein Menü offen, genügt das Überfahren.
                    onContainsMouseChanged: if (containsMouse && wurzel.menueOffen && !titel.an)
                        wurzel.oeffne(titel.index, titel)
                }
            }
        }
    }
}
