import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D

// Fotos: alle Bilder aus dem Bilderordner nach Monaten, groß ansehen, als Kopie bearbeiten.
// Argument: eine Bilddatei (dann ihr Ordner, das Bild offen) oder ein Ordner.
Item {
    id: wurzel

    property string argument: ""
    readonly property string heim: Quickshell.env("HOME")
    property string seite: "mediathek" // mediathek | bildschirmfotos
    property alias rasterGroesse: raster.groesse
    readonly property bool betrachtet: ansicht.visible
    readonly property bool menueOffen: menue.visible
    // Leer oder die alte Vorgabe ~/Pictures: der Bilderordner des Systems (bin/orchard-ordner, deutsch zuerst).
    readonly property string einstellung: {
        const e = String(Einstellungen.wert("fotos.ordner", "")).trim();
        return e === "" || e === "~/Pictures" ? bilder.pfad : e;
    }
    readonly property string einzeln: /\.[A-Za-z0-9]{2,5}$/.test(argument) ? argument : ""
    readonly property string ordner: {
        const a = einzeln !== "" ? einzeln.slice(0, einzeln.lastIndexOf("/")) : argument;
        let o = a !== "" ? a : einstellung;
        if (o === "")
            return "";
        o = o.startsWith("~/") ? heim + o.slice(1) : o;
        return a === "" && seite === "bildschirmfotos" ? o + "/Screenshots" : o;
    }
    Standardordner {
        id: bilder
        art: "PICTURES"
    }
    property var alle: []
    property bool geladen: false
    property var karte: ({}) // Pfad → Vorschaubild
    property int stand: 0
    property string meldung: ""
    property string _oeffnen: "" // nach dem Laden zeigen

    function lies() {
        if (ordner === "")
            return; // der Bilderordner wird noch erfragt
        liste.neu = [];
        liste.rufe(["orchard-fotos", "liste", "-"], JSON.stringify({ ordner: ordner, flach: einzeln !== "" || argument !== "" }));
    }
    onOrdnerChanged: lies()
    onEinzelnChanged: if (einzeln !== "") {
        _oeffnen = einzeln;
        zeigeOffen();
    }
    Component.onCompleted: {
        _oeffnen = einzeln;
        lies();
    }
    function zeigeOffen() {
        if (_oeffnen === "" || !geladen)
            return;
        const i = alle.findIndex(e => e.p === _oeffnen);
        if (i >= 0) {
            ansicht.stelle = i;
            ansicht.forceActiveFocus();
        }
        _oeffnen = "";
    }
    function vorschau(e) {
        stand; // neu lesen, wenn Vorschaubilder kommen
        return karte[e.p] ?? e.v;
    }
    property string _bitten: ""
    function bitte(p) {
        if (vorschauer.processId) {
            vorschauer.write(p + "\n");
            return;
        }
        _bitten += p + "\n";
        vorschauer.running = true;
    }
    function url(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    function umwandeln(p) {
        wandler.rufe(["orchard-fotos", "zeige", "-"], JSON.stringify({ pfad: p }));
    }
    function bearbeite(auftrag) {
        rufe.rufe(["orchard-fotos", "bearbeite", "-"], JSON.stringify(auftrag));
        melde(Sprache.t("Wird gespeichert …", "Saving …"));
    }
    function wegwerfen(i) {
        const e = alle[i];
        if (!e)
            return;
        rufe.rufe(["orchard-fotos", "papierkorb", "-"], JSON.stringify({ pfad: e.p }));
        const l = alle.slice();
        l.splice(i, 1);
        alle = l;
        if (l.length === 0)
            ansicht.stelle = -1;
        else if (ansicht.stelle >= l.length)
            ansicht.stelle = l.length - 1;
        else
            ansicht.neu();
        melde(Sprache.t("In den Papierkorb gelegt", "Moved to trash"));
        Klang.spiele("papierkorb");
    }
    function hintergrund(p) {
        Einstellungen.setze("bild.datei", p.startsWith(heim + "/") ? "~" + p.slice(heim.length) : p);
        melde(Sprache.t("Ist jetzt der Hintergrund", "Is now the wallpaper"));
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }
    // Das Bild selbst in die Zwischenablage, damit man es woanders einfügen kann.
    function kopiere(p) {
        const endung = p.slice(p.lastIndexOf(".") + 1).toLowerCase();
        const art = { jpg: "image/jpeg", jpeg: "image/jpeg", png: "image/png", gif: "image/gif", webp: "image/webp", bmp: "image/bmp", tif: "image/tiff", tiff: "image/tiff", heic: "image/heic", heif: "image/heif", avif: "image/avif", jxl: "image/jxl" }[endung] ?? "application/octet-stream";
        Quickshell.execDetached(["sh", "-c", "exec wl-copy --type \"$2\" <\"$1\"", "sh", p, art]);
        melde(Sprache.t("Bild kopiert", "Image copied"));
    }
    // Rechtsklick auf eine Kachel oder im Betrachter
    function zeigeMenue(i, x, y, imBetrachter) {
        const e = alle[i];
        if (!e)
            return;
        menue.zeige(x, y, [
            { symbol: "open_in_full", text: Sprache.t("Öffnen", "Open"), tun: () => {
                    ansicht.stelle = i;
                    ansicht.forceActiveFocus();
                }, aus: imBetrachter },
            { symbol: "tune", text: Sprache.t("Bearbeiten", "Edit"), tun: () => {
                    ansicht.stelle = i;
                    ansicht.bearbeitet = true;
                    ansicht.forceActiveFocus();
                } },
            { symbol: "rotate_right", text: Sprache.t("Nach rechts drehen", "Rotate right"), tun: () => {
                    ansicht.stelle = i;
                    ansicht.bearbeitet = true;
                    ansicht.drehen = (ansicht.drehen + 90) % 360;
                    ansicht.forceActiveFocus();
                } },
            { symbol: "slideshow", text: Sprache.t("Diashow ab hier", "Slideshow from here"), tun: () => {
                    ansicht.stelle = i;
                    ansicht.diashow = true;
                    ansicht.forceActiveFocus();
                } },
            null,
            { symbol: "wallpaper", text: Sprache.t("Als Hintergrund", "Set as wallpaper"), tun: () => hintergrund(e.p) },
            { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), tun: () => kopiere(e.p) },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", e.p]) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wegwerfen(i) }
        ], 250);
    }
    function ordnerWaehlen() {
        ordnerFrage.auf();
    }

    Timer {
        id: weg
        interval: 3000
        onTriggered: wurzel.meldung = ""
    }
    Ruf {
        id: liste
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                const l = neu;
                if (wurzel.einzeln !== "" || wurzel.argument !== "")
                    l.sort((a, b) => a.p.localeCompare(b.p, undefined, { numeric: true }));
                else
                    l.sort((a, b) => b.d - a.d);
                wurzel.alle = l;
                wurzel.geladen = true;
                wurzel.zeigeOffen();
            }
        }
        onFertig: (code, m) => {
            neu = [];
            wurzel.geladen = true;
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: wandler
        onZeile: o => {
            if (o.pfad)
                ansicht.ersatz = o.pfad;
        }
    }
    Ruf {
        id: rufe
        reihe: true
        onZeile: o => {
            if (o.pfad) {
                wurzel._oeffnen = o.pfad;
                wurzel.geladen = false;
                wurzel.lies();
                wurzel.melde(Sprache.t("Als Kopie gespeichert", "Saved as a copy"));
            }
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    // Läuft, solange das Fenster offen ist, und rechnet nur, worum gebeten wird.
    Process {
        id: vorschauer
        command: ["orchard-fotos", "vorschau", "-"]
        stdinEnabled: true
        onStarted: {
            write(wurzel._bitten);
            wurzel._bitten = "";
        }
        stdout: SplitParser {
            onRead: z => {
                try {
                    const o = JSON.parse(z);
                    if (o.v) {
                        wurzel.karte[o.p] = o.v;
                        neuZeichnen.restart();
                    }
                } catch (e) {}
            }
        }
    }
    Timer {
        id: neuZeichnen
        interval: 120
        onTriggered: wurzel.stand++
    }

    // --- Raster --- (Titel und Knöpfe stehen in der Werkzeugleiste des Fensters)
    Raster {
        id: raster
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            // Bündig mit dem Titel der Werkzeugleiste
            leftMargin: Rahmen.rand
            rightMargin: Rahmen.rand
        }
        fotos: wurzel
        focus: true
        onMenue: (i, x, y) => {
            const p = raster.mapToItem(wurzel, x, y);
            wurzel.zeigeMenue(i, p.x, p.y, false);
        }
        onOeffne: i => {
            ansicht.stelle = i;
            ansicht.forceActiveFocus();
        }
        Keys.onPressed: k => {
            if (k.modifiers & Qt.ControlModifier && (k.key === Qt.Key_Plus || k.key === Qt.Key_Equal) && groesse < 300)
                groesse += 40;
            else if (k.modifiers & Qt.ControlModifier && k.key === Qt.Key_Minus && groesse > 100)
                groesse -= 40;
            else if (k.key === Qt.Key_Return && wurzel.alle.length > 0)
                oeffne(0);
            else
                return;
            k.accepted = true;
        }
    }

    // Leer
    Leer {
        anchors.centerIn: parent
        visible: wurzel.geladen && wurzel.alle.length === 0
        symbol: wurzel.seite === "bildschirmfotos" && wurzel.argument === "" ? "screenshot_monitor" : "photo_library"
        titel: wurzel.seite === "bildschirmfotos" && wurzel.argument === "" ? Sprache.t("Noch keine Bildschirmfotos", "No screenshots yet") : Sprache.t("Noch keine Bilder", "No pictures yet")
        text: Sprache.t("Fotos zeigt alle Bilder in %1 und seinen Unterordnern.", "Photos shows every picture in %1 and its subfolders.").arg(wurzel.ordner.replace(wurzel.heim, "~"))
        knopf: wurzel.argument === "" && wurzel.seite === "mediathek" ? Sprache.t("Anderen Ordner wählen …", "Choose another folder …") : ""
        knopfSymbol: "folder_open"
        onGedrueckt: wurzel.ordnerWaehlen()
    }

    Ansicht {
        id: ansicht
        anchors.fill: parent
        fotos: wurzel
        onZu: {
            stelle = -1;
            diashow = false;
            bearbeitet = false;
            raster.forceActiveFocus();
        }
    }

    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: ansicht.visible ? 84 : 22
        width: meldungText.implicitWidth + 36
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            text: wurzel.meldung
        }
    }

    D.Menue {
        id: menue
    }
    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Bilderordner", "Pictures folder")
        Ordnerwahl {
            width: parent.width
            titel: Sprache.t("Bilderordner wählen", "Choose the pictures folder")
            pfad: wurzel.einstellung
            onGewaehlt: p => {
                Einstellungen.setze("fotos.ordner", p);
                ordnerFrage.zu();
            }
        }
        Knopf {
            anchors.right: parent.right
            text: Sprache.t("Fertig", "Done")
            onGedrueckt: ordnerFrage.zu()
        }
    }
}
