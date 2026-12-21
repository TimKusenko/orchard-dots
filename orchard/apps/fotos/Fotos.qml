import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import "../dateien" as D

// Fotos: alle Bilder aus dem Bilderordner nach Monaten, groß ansehen, als Kopie bearbeiten.
// Argument: eine Bilddatei (dann ihr Ordner, das Bild offen) oder ein Ordner.
Item {
    id: wurzel

    property string argument: ""
    readonly property string heim: Quickshell.env("HOME")
    readonly property string einstellung: Einstellungen.wert("fotos.ordner", "~/Pictures")
    readonly property string einzeln: /\.[A-Za-z0-9]{2,5}$/.test(argument) ? argument : ""
    readonly property string ordner: {
        const a = einzeln !== "" ? einzeln.slice(0, einzeln.lastIndexOf("/")) : argument;
        const o = a !== "" ? a : einstellung;
        return o.startsWith("~/") ? heim + o.slice(1) : o;
    }
    property var alle: []
    property bool geladen: false
    property var karte: ({}) // Pfad → Vorschaubild
    property int stand: 0
    property string meldung: ""
    property string _oeffnen: "" // nach dem Laden zeigen

    function lies() {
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
    function ordnerWaehlen() {
        ordnerFrage.auf();
        ordnerFeld.text = einstellung;
        ordnerFeld.feld.forceActiveFocus();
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

    // --- Raster ---
    Item {
        id: kopf
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        height: 70
        Schrift {
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.argument !== "" ? wurzel.ordner.slice(wurzel.ordner.lastIndexOf("/") + 1) : Sprache.t("Fotos", "Photos")
            groesse: Optik.gross + 9
            font.weight: Font.Bold
            Schrift {
                anchors.left: parent.right
                anchors.leftMargin: 12
                anchors.baseline: parent.baseline
                visible: wurzel.alle.length > 0
                text: Sprache.t("%1 Bilder", "%1 pictures").arg(Number(wurzel.alle.length).toLocaleString(Sprache.gebiet, "f", 0))
                leise: true
            }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Knopf {
                flach: true
                symbol: "zoom_out"
                Accessible.name: Sprache.t("Kleinere Vorschau", "Smaller previews")
                enabled: raster.groesse > 100
                onGedrueckt: raster.groesse -= 40
            }
            Knopf {
                flach: true
                symbol: "zoom_in"
                Accessible.name: Sprache.t("Größere Vorschau", "Larger previews")
                enabled: raster.groesse < 300
                onGedrueckt: raster.groesse += 40
            }
            Knopf {
                flach: true
                symbol: "refresh"
                Accessible.name: Sprache.t("Neu einlesen", "Reload")
                onGedrueckt: wurzel.lies()
            }
            Knopf {
                symbol: "folder_open"
                text: Sprache.t("Ordner …", "Folder …")
                visible: wurzel.argument === ""
                onGedrueckt: wurzel.ordnerWaehlen()
            }
        }
    }
    Raster {
        id: raster
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 14
            rightMargin: 14
        }
        fotos: wurzel
        focus: true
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
    Column {
        anchors.centerIn: parent
        visible: wurzel.geladen && wurzel.alle.length === 0
        spacing: 12
        width: Math.min(380, parent.width - 40)
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "photo_library"
            groesse: 64
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            text: Sprache.t("Noch keine Bilder", "No pictures yet")
            groesse: Optik.gross + 5
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: Sprache.t("Fotos zeigt alle Bilder in %1 und seinen Unterordnern.", "Photos shows every picture in %1 and its subfolders.").arg(wurzel.ordner.replace(wurzel.heim, "~"))
            leise: true
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: wurzel.argument === ""
            symbol: "folder_open"
            text: Sprache.t("Anderen Ordner wählen …", "Choose another folder …")
            onGedrueckt: wurzel.ordnerWaehlen()
        }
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
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            text: wurzel.meldung
        }
    }

    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Bilderordner", "Pictures folder")
        Suchfeld {
            id: ordnerFeld
            width: parent.width
            symbol: "folder"
            hinweis: "~/Pictures"
            onAngenommen: ordnerJa.gedrueckt()
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: ordnerFrage.zu()
            }
            Knopf {
                id: ordnerJa
                aktiv: true
                text: Sprache.t("Übernehmen", "Apply")
                enabled: /^(~\/|\/)/.test(ordnerFeld.text.trim())
                onGedrueckt: {
                    Einstellungen.setze("fotos.ordner", ordnerFeld.text.trim());
                    ordnerFrage.zu();
                }
            }
        }
    }
}
